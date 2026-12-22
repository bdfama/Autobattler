extends Node
## Looping music per screen, world and kind of fight, crossfaded on every screen change.

signal enabled_changed(on: bool)
signal volume_changed(value: float)

const MUSIC_DIR := "res://audio/music/"
const MENU_TRACK := "menu"
const MENU_PATH := "res://audio/menu_theme.ogg"
## Level of a track at DEFAULT_VOLUME.
const VOLUME_DB := -9.0
const DEFAULT_VOLUME := 0.5
## Carries the player's volume, so the fades on the players never overwrite it.
const BUS := &"Music"
const FADE_SECONDS := 0.8
## Tracks that come in slower than the normal crossfade.
const SLOW_FADE_IN := {"boss_1": 3.0}

var _players: Array[AudioStreamPlayer] = []
var _active: int = 0
## The track the current screen asks for, also while music is off.
var _track: String = ""
## Track loaded in each player.
var _loaded: Array[String] = ["", ""]
## Where each map track stopped, so it resumes after a shop or fight.
var _positions: Dictionary = {}
var _tween: Tween


## "1", "2", "3" or "eternal".
static func world_key(act: int, eternal: bool) -> String:
	return "eternal" if eternal else str(act)


## `node_type` is a MapNode.Type (-1 = no node); `victory` only matters on the result screen.
static func track_for(screen: String, world: String, node_type: int = -1, victory: bool = false) -> String:
	match screen:
		"shop", "well", "reward":
			return screen
		"rest":
			return "campfire"
		"map":
			return "map_" + world
		"battle":
			match node_type:
				MapNode.Type.ELITE:
					return "elite_" + world
				MapNode.Type.BOSS:
					return "boss_" + world
			return "fight_" + world
		"result":
			return "victory" if victory else "defeat"
	return MENU_TRACK


static func path_for(track: String) -> String:
	return MENU_PATH if track == MENU_TRACK else MUSIC_DIR + track + ".ogg"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	_apply_volume()
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = BUS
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
	var eternal := RunState.rules != null and RunState.is_eternal() # No rules before the first run.
	var track := track_for(screen, world_key(RunState.act, eternal), node_type,
		RunState.last_victory and not eternal) # Same test as the title of the result screen.
	# A new run starts its maps from the top.
	if screen == "main_menu" or screen == "class_select":
		_positions.clear()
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
	_tween.tween_property(new, "volume_linear", db_to_linear(VOLUME_DB), float(SLOW_FADE_IN.get(track, FADE_SECONDS)))
	_tween.tween_property(old, "volume_linear", 0.0, FADE_SECONDS)
	_tween.chain().tween_callback(old.stop)


func _start(index: int, track: String) -> void:
	var player := _players[index]
	_remember(index)
	player.stop()
	_loaded[index] = track
	var path := path_for(track)
	if not ResourceLoader.exists(path):
		push_warning("Missing music: %s" % path)
		player.stream = null
		return
	var stream := load(path) as AudioStreamOggVorbis
	stream.loop = true
	player.stream = stream
	player.volume_linear = 0.0
	player.play(float(_positions.get(track, 0.0)))


func _remember(index: int) -> void:
	if _loaded[index].begins_with("map_") and _players[index].playing:
		_positions[_loaded[index]] = _players[index].get_playback_position()


func _stop_all() -> void:
	if _tween != null:
		_tween.kill()
	# The fading-out player first, so the current one wins if both hold a map.
	for index: int in [1 - _active, _active]:
		_remember(index)
		_players[index].stop()
