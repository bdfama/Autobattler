extends Node
## Music, faded on every change. Outside fights the menu songs play one after the other and carry
## on through every screen; a fight has its own looping track per world and kind.

signal enabled_changed(on: bool)
signal volume_changed(value: float)

const MUSIC_DIR := "res://audio/music/"
const MENU_TRACK := "menu"
## Fights and elites whose enemies are mostly of this element have their own track in every world.
const ELEMENT_TRACKS := {
	CardData.Element.DARK: "fight_shadow",
	CardData.Element.LIGHTNING: "fight_lightning",
	CardData.Element.LIGHT: "fight_light",
}
## The files behind MENU_TRACK, in playing order.
const MENU_SONGS: Array[String] = ["menu_1", "menu_2"]
## Level of a track at DEFAULT_VOLUME.
const VOLUME_DB := -9.0
const DEFAULT_VOLUME := 0.5
## Carries the player's volume, so the fades on the players never overwrite it.
const BUS := &"Music"
## Plays once over the victory screen of a won fight, when every world is conquered and at the end
## of such a run. Then the menu songs come back.
const WIN_TRACK := "battle_won"
const FADE_OUT_SECONDS := 1.5
const FADE_IN_SECONDS := 2.0
## The new track waits this long, so two melodies are never loud together.
const FADE_IN_DELAY := 0.75
## A song that stopped this close to its end does not resume there: the next time it starts over
## (the menu goes on with its next song).
const RESTART_SECONDS := 20.0
## Tracks with their own fade-in. The win track starts at once, so its opening is heard.
const FADE_IN_OF := {"boss_1": 3.0, "final_boss": 3.0, WIN_TRACK: 0.05}

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
## The track the current screen asks for, also while music is off.
var _track: String = ""
## Track loaded in each player.
var _loaded: Array[String] = ["", ""]
## Index in MENU_SONGS of the menu song in each player.
var _loaded_song: Array[int] = [0, 0]
## Song of MENU_SONGS that is on, and where it stopped, so it resumes after a fight.
var _menu_song: int = 0
var _menu_position: float = 0.0
## Battle track -> where it stopped. Fights are short, so the next one of its kind in the same world goes on there.
var _battle_positions: Dictionary = {}
var _tween: Tween


## "1", "2", "3" or "eternal"; world 4 has no music of its own yet and plays that of world 3.
static func world_key(act: int, eternal: bool) -> String:
	return "eternal" if eternal else str(mini(act, 3))


## `node_type` is a MapNode.Type (-1 = no node); `final_boss` is the last boss of the last world.
## `element` is what most enemies of the fight have. `victory` (every world conquered in this run) only matters on the result screen.
static func track_for(screen: String, world: String, node_type: int = -1, victory: bool = false,
		final_boss: bool = false, element: CardData.Element = CardData.Element.NEUTRAL) -> String:
	match screen:
		"battle":
			if node_type != MapNode.Type.BOSS and ELEMENT_TRACKS.has(element):
				return ELEMENT_TRACKS[element]
			match node_type:
				MapNode.Type.ELITE:
					return "elite_" + world
				MapNode.Type.BOSS:
					# Davy's own songs: "bossfights" in world 1, his old intro for every later boss.
					return "boss_1" if world == "1" and not final_boss else "final_boss"
			return "fight_" + world
		"result":
			return WIN_TRACK if victory else "defeat"
		"reward", "rewards", "shop":
			if final_boss:
				return WIN_TRACK # "Every world conquered!": goes on from the victory screen.
	return MENU_TRACK


static func path_for(file: String) -> String:
	return MUSIC_DIR + file + ".ogg"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	_apply_volume()
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = BUS
		player.finished.connect(_on_finished.bind(i))
		add_child(player)
		_players.append(player)
	EventBus.screen_changed.connect(_on_screen_changed)


func set_enabled(on: bool) -> void:
	if on == SaveManager.music_on:
		return
	SaveManager.music_on = on
	SaveManager.save_game()
	if on:
		_play(_track)
	else:
		_stop_all()
	enabled_changed.emit(on)


## 0..1 for all music. Does not write the save file; the caller does that when the change is done.
func set_volume(value: float) -> void:
	SaveManager.music_volume = clampf(value, 0.0, 1.0)
	_apply_volume()
	volume_changed.emit(SaveManager.music_volume)


func _apply_volume() -> void:
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(BUS), SaveManager.music_volume / DEFAULT_VOLUME)


## Unhandled, so typing an M in a text field never gets here.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_M:
		return
	if key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	set_enabled(not SaveManager.music_on)
	get_viewport().set_input_as_handled()


func _on_screen_changed(screen: String) -> void:
	var node := RunState.current_node
	var node_type: int = RunState.map[node].type if node >= 0 and node < RunState.map.size() else -1
	var encounter: EncounterData = RunState.map[node].encounter if node_type >= 0 else null
	if screen == "map" and node < 0:
		_battle_positions.clear() # A new run or world.
	var eternal := RunState.rules != null and RunState.is_eternal() # No rules before the first run.
	var track := track_for(screen, world_key(RunState.act, eternal), node_type,
		RunState.last_victory,
		RunState.rules != null and RunState.is_final_boss(),
		encounter.main_element() if encounter != null else CardData.Element.NEUTRAL)
	if track == _track:
		return
	_track = track
	if SaveManager.music_on:
		_play(track)


func _play(track: String) -> void:
	if track == "":
		return
	if _tween != null:
		_tween.kill()
	_remember(_active)
	var next := 1 - _active
	# Going straight back: the old track is still fading out, so just fade it in again.
	if _loaded[next] != track or not _players[next].playing:
		_start(next, track)
	var old := _players[_active]
	var new := _players[next]
	_active = next
	if not old.playing and not new.playing:
		return
	_tween = create_tween().set_parallel()
	_tween.tween_property(new, "volume_linear", db_to_linear(VOLUME_DB), float(FADE_IN_OF.get(track, FADE_IN_SECONDS))) \
		.set_delay(FADE_IN_DELAY if old.playing and track != WIN_TRACK else 0.0)
	_tween.tween_property(old, "volume_linear", 0.0, FADE_OUT_SECONDS)
	_tween.chain().tween_callback(old.stop)


func _start(index: int, track: String) -> void:
	var player := _players[index]
	_remember(index)
	player.stop()
	_loaded[index] = track
	var menu := track == MENU_TRACK
	if menu:
		_loaded_song[index] = _menu_song
	var path := path_for(MENU_SONGS[_menu_song] if menu else track)
	if not ResourceLoader.exists(path):
		push_warning("Missing music: %s" % path)
		player.stream = null
		return
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = not menu and track != WIN_TRACK # These end, so the next song can follow.
	player.stream = stream
	player.volume_linear = 0.0
	player.play(_menu_position if menu else float(_battle_positions.get(track, 0.0)))


## For the victory screen, which is part of the battle screen. False when the music can't be heard.
func play_win() -> bool:
	_track = WIN_TRACK
	if not SaveManager.music_on or SaveManager.music_volume <= 0.0:
		return false
	_play(WIN_TRACK)
	return true


## After the win track the menu songs return. A menu song goes on with the next one at the same volume.
func _on_finished(index: int) -> void:
	if _loaded[index] == WIN_TRACK and index == _active:
		_track = MENU_TRACK
		_play(MENU_TRACK)
		return
	if _loaded[index] != MENU_TRACK:
		return
	_players[index].stop() # So _start does not remember the end of this song.
	_next_menu_song(index)
	if index != _active:
		return # It ended while fading out; the next song waits for the menu music to return.
	var volume := _players[index].volume_linear
	_start(index, MENU_TRACK)
	_players[index].volume_linear = volume


## The song after the one in this player, from its beginning.
func _next_menu_song(index: int) -> void:
	_menu_song = (_loaded_song[index] + 1) % MENU_SONGS.size()
	_menu_position = 0.0


## Where a song that stopped at `position` starts the next time.
static func resume_position(position: float, length: float) -> float:
	return 0.0 if position >= length - RESTART_SECONDS else position


func _remember(index: int) -> void:
	if not _players[index].playing:
		return
	var track := _loaded[index]
	var stopped := _players[index].get_playback_position()
	var resume := resume_position(stopped, _players[index].stream.get_length())
	if track == MENU_TRACK:
		_menu_song = _loaded_song[index]
		_menu_position = resume
		if resume < stopped:
			_next_menu_song(index)
	elif track not in [WIN_TRACK, "defeat"]:
		_battle_positions[track] = resume


func _stop_all() -> void:
	if _tween != null:
		_tween.kill()
	for index in _players.size():
		_remember(index)
		_players[index].stop()
