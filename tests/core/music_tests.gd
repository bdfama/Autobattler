extends RefCounted
## Music, sound and the main menu. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


## The menu songs follow each other, go on between screens and resume after a fight.
func test_menu_songs(player: Node) -> void:
	var save := t.root.get_node("SaveManager")
	var was_on: bool = save.music_on
	save.music_on = true
	player._stop_all()
	player._menu_song = 0
	player._menu_position = 0.0
	player._play("menu")
	var on: AudioStreamPlayer = player._players[player._active]
	t.check(on.playing and on.stream.resource_path.ends_with("menu_1.ogg") and not on.stream.loop, "the first menu song plays once")
	player._track = "menu"
	for screen: String in ["map", "rewards", "shop", "reward", "main_menu"]:
		player._on_screen_changed(screen)
		t.check(player._players[player._active] == on and on.playing, "the menu song goes on in %s" % screen)
	on.volume_linear = 0.25
	on.finished.emit()
	t.check(on.playing and on.stream.resource_path.ends_with("menu_2.ogg"), "the second song follows the first")
	t.check(is_equal_approx(on.volume_linear, 0.25), "at the same volume")
	player._play("fight_1")
	t.check(player._players[player._active].stream.loop, "fight music loops")
	on.stop() # Faded out.
	player._menu_position = 42.0
	player._play("menu")
	var back: AudioStreamPlayer = player._players[player._active]
	t.check(back.stream.resource_path.ends_with("menu_2.ogg") and player._menu_position == 42.0, "the same song resumes after a fight")
	back.finished.emit()
	t.check(back.stream.resource_path.ends_with("menu_1.ogg"), "after the last song the first one plays again")
	player._play("fight_1")
	t.check(player.play_win(), "a won fight has its own music")
	var win: AudioStreamPlayer = player._players[player._active]
	t.check(win.stream.resource_path.ends_with("battle_won.ogg") and not win.stream.loop, "the win music plays once")
	win.finished.emit()
	var after: AudioStreamPlayer = player._players[player._active]
	t.check(after != win and after.stream.resource_path.contains("/menu_") and player._track == "menu", "then the menu songs return")
	test_win_music_at_the_end(player)
	await test_battle_music_resumes(player)
	save.music_on = false
	t.check(not player.play_win(), "no win music while music is off")
	player._stop_all()
	save.music_on = was_on


## A battle track goes on where it stopped, until the next world or run starts.
func test_battle_music_resumes(player: Node) -> void:
	var run := t.root.get_node("RunState")
	var old_node: int = run.current_node
	player._stop_all()
	player._battle_positions.clear()
	player._play("fight_shadow")
	player._players[player._active].seek(30.0)
	await t.create_timer(0.2).timeout
	player.play_win()
	t.check(player._battle_positions.get("fight_shadow", 0.0) >= 30.0, "the fight music remembers where it stopped")
	player._players[1 - player._active].stop() # Faded out.
	player._play("menu")
	player._play("fight_shadow")
	await t.create_timer(0.2).timeout
	t.check(player._players[player._active].get_playback_position() >= 30.0, "the next fight of its kind goes on there")
	player._stop_all()
	t.check(not player._battle_positions.has("battle_won"), "the win music always starts at the beginning")
	await test_music_restarts_near_the_end(player)
	run.current_node = -1
	player._track = ""
	player._on_screen_changed("map")
	t.check(player._battle_positions.is_empty(), "a new world or run starts the battle music from the top")
	run.current_node = old_node


## A song that stops in its last 20 seconds starts over the next time; the menu goes on with its next song.
func test_music_restarts_near_the_end(player: Node) -> void:
	t.check(player.resume_position(79.0, 100.0) == 79.0 and player.resume_position(80.0, 100.0) == 0.0, "the last 20 seconds")
	for track: String in ["fight_lightning", "fight_light", "fight_shadow", "fight_1", "elite_2", "boss_1", "final_boss"]:
		player._play(track)
		var on: AudioStreamPlayer = player._players[player._active]
		on.seek(on.stream.get_length() - 15.0)
		await t.create_timer(0.1).timeout
		player.play_win()
		t.check(player._battle_positions.get(track, -1.0) == 0.0, "%s starts over after its last 20 seconds" % track)
		player._stop_all()
	player._menu_song = 0
	player._menu_position = 0.0
	player._play("menu")
	var menu: AudioStreamPlayer = player._players[player._active]
	menu.seek(menu.stream.get_length() - 15.0)
	await t.create_timer(0.1).timeout
	player._play("fight_1")
	t.check(player._menu_song == 1 and player._menu_position == 0.0, "the menu goes on with its next song")
	menu.finished.emit() # It also ends while fading out.
	t.check(player._menu_song == 1, "no song is skipped")
	player._stop_all()


## The win music is not cut off by the reward screen of the final boss, and ends a run that beat it.
func test_win_music_at_the_end(player: Node) -> void:
	var run := t.root.get_node("RunState")
	var old := [run.rules, run.act, run.map, run.current_node, run.last_victory]
	run.rules = t.root.get_node("CardDB").rules
	run.act = run.rules.worlds_per_run
	run._generate_map()
	for i: int in run.map.size():
		if run.map[i].floor_index == run.act_floors() - 1:
			run.current_node = i
	player.play_win()
	var win: AudioStreamPlayer = player._players[player._active]
	player._on_screen_changed("reward")
	t.check(player._players[player._active] == win and win.playing, "the win music goes on after the final boss")
	run.act = run.rules.worlds_per_run + 1
	run.current_node = -1
	player._on_screen_changed("map")
	t.check(player._track == "menu", "Eternal starts with the menu songs")
	for won: bool in [true, false]:
		run.last_victory = won
		player._on_screen_changed("result")
		t.check(player._track == ("battle_won" if won else "defeat"), "result music, every world conquered: %s" % won)
	run.rules = old[0]
	run.act = old[1]
	run.map = old[2]
	run.current_node = old[3]
	run.last_victory = old[4]


## Only the last boss of the last world counts as the final boss.
func test_final_boss() -> void:
	var state: Node = load("res://scripts/autoload/run_state.gd").new()
	state.rules = t.root.get_node("CardDB").rules
	for act: int in [1, 2, 3]:
		state.act = act
		state._generate_map()
		var finals := 0
		for i: int in state.map.size():
			state.current_node = i
			if state.is_final_boss():
				finals += 1
				t.check(state.map[i].floor_index == state.act_floors() - 1, "the final boss is on the last floor")
		t.check(finals == (1 if act == state.rules.worlds_per_run else 0), "act %d has the right number of final bosses" % act)
	state.free()


func test_music() -> void:
	var music: GDScript = load("res://scripts/autoload/music_player.gd")
	var screens: Dictionary = load("res://scripts/main.gd").get_script_constant_map()["SCREENS"]
	var tracks := {}
	for screen: String in screens:
		for world: String in ["1", "2", "3", "eternal"]:
			for type: int in [-1, MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
				for won: bool in [true, false]:
					var track: String = music.track_for(screen, world, type, won)
					var menu := screen not in ["battle", "result"]
					t.check(track != "" and (track == "menu") == menu, "%s plays the right kind of track" % screen)
					tracks[track] = true
	var fights := {}
	for world: String in ["1", "2", "3", "eternal"]:
		for type: int in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
			fights[music.track_for("battle", world, type)] = true
	t.check(fights.size() == 10, "every world and fight kind sounds different, later bosses share the old intro")
	t.check(music.track_for("battle", "2", MapNode.Type.BOSS) == "final_boss", "the boss of world 2 plays the old intro")
	t.check(music.track_for("battle", "1", -1) == "fight_1", "a fight without a node is a normal fight")
	t.check(music.track_for("battle", "3", MapNode.Type.BOSS, false, true) == "final_boss", "the final boss has its own track")
	tracks["final_boss"] = true
	var dark := CardData.Element.DARK
	for type: int in [MapNode.Type.FIGHT, MapNode.Type.ELITE]:
		t.check(music.track_for("battle", "2", type, false, false, dark) == "fight_shadow", "dark fights have their own track")
		t.check(music.track_for("battle", "3", type, false, false, CardData.Element.LIGHTNING) == "fight_lightning", "so do Lightning fights")
		t.check(music.track_for("battle", "2", type, false, false, CardData.Element.LIGHT) == "fight_light", "so do Light fights")
	t.check(music.track_for("battle", "1", MapNode.Type.BOSS, false, false, dark) == "boss_1", "a dark boss keeps its boss track")
	t.check(music.track_for("battle", "1", MapNode.Type.FIGHT, false, false, CardData.Element.WATER) == "fight_1", "other elements follow the world")
	for track: String in music.ELEMENT_TRACKS.values():
		tracks[track] = true
	t.check(music.track_for("shop", "3", MapNode.Type.BOSS, false, true) == "battle_won", "conquering every world plays the win music")
	t.check(music.track_for("result", "eternal", -1, true) == "battle_won" and music.track_for("result", "1") == "defeat", "the end of the run")
	tracks.erase("menu")
	for song: String in music.MENU_SONGS:
		tracks[song] = true
	t.check(music.world_key(3, false) == "3" and music.world_key(5, true) == "eternal", "world keys")
	var missing: Array = tracks.keys().filter(func(track: String) -> bool: return not ResourceLoader.exists(music.path_for(track)))
	t.check(missing.is_empty(), "music files missing: %s" % ", ".join(PackedStringArray(missing)))

	var save := t.root.get_node("SaveManager")
	var player := t.root.get_node("MusicPlayer")
	var path: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(path)
	var before := FileAccess.get_file_as_string(path) if had_save else ""
	var was_on: bool = save.music_on
	player.set_enabled(not was_on)
	t.check(save.music_on != was_on, "the toggle changes the setting")
	player.set_enabled(was_on)
	t.check(save.music_on == was_on, "and back")
	await test_menu_songs(player)
	test_final_boss()

	var was_volume: float = save.music_volume
	var bus := AudioServer.get_bus_index(music.BUS)
	player.set_volume(0.5)
	t.check(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 1.0), "half volume is the normal level")
	player.set_volume(3.0)
	t.check(save.music_volume == 1.0 and is_equal_approx(AudioServer.get_bus_volume_linear(bus), 2.0), "volume clamps at twice the level")
	player.set_volume(-1.0)
	t.check(save.music_volume == 0.0 and AudioServer.get_bus_volume_linear(bus) == 0.0, "zero is silent")
	player.set_volume(0.3)
	save.save_game()
	save.music_volume = 0.9
	save.load_game()
	t.check(is_equal_approx(save.music_volume, 0.3), "volume saves and loads")
	for case: Array in [['{"music_volume": 7}', 1.0], ['{}', 0.5]]:
		FileAccess.open(path, FileAccess.WRITE).store_string(case[0])
		save.load_game()
		t.check(save.music_volume == case[1], "loaded volume of %s" % case[0])
	if had_save:
		FileAccess.open(path, FileAccess.WRITE).store_string(before)
	else:
		DirAccess.remove_absolute(path)
	save.load_game() # The loads above replaced the settings and progress in memory.
	save.music_on = was_on
	player.set_volume(was_volume)


func test_sound_setting() -> void:
	var save := t.root.get_node("SaveManager")
	var sfx := t.root.get_node("Sfx")
	var was_on: bool = save.sfx_on
	var was_volume: float = save.sfx_volume
	var control: Control = load("res://scripts/ui/music_control.gd").new()
	t.root.add_child(control)
	var toggle: Button = control.find_child("SoundToggle", true, false)
	toggle.pressed.emit()
	t.check(save.sfx_on != was_on and toggle.text == ("Sound: on" if save.sfx_on else "Sound: off"), "the sound toggle")
	var slider: HSlider = control.find_child("SoundRow", true, false).find_children("*", "HSlider", true, false)[0]
	slider.value = 0.35
	control.free() # Saves what still waits.
	save.sfx_volume = 0.9
	save.load_game()
	t.check(is_equal_approx(save.sfx_volume, 0.35) and save.sfx_on, "the sound volume is saved")
	sfx.set_enabled(was_on)
	sfx.set_volume(was_volume)
	save.save_game()


func test_menu_buttons() -> void:
	t.check(ProjectSettings.get_setting("application/config/name") == "WispHalo"
			and OS.get_user_data_dir().ends_with("Godot/app_userdata/Autobattler"), "the new name keeps the old save folder")
	t.root.size = Vector2i(1280, 720)
	var saves: GDScript = load("res://scripts/autoload/run_save.gd")
	var path: String = saves.file_path
	saves.file_path = "user://test_menu_run.json"
	saves.clear()
	var open := func() -> Control:
		var menu: Control = load("res://scenes/screens/main_menu.tscn").instantiate()
		t.root.add_child(menu)
		return menu
	var menu: Control = open.call()
	await t.process_frame
	var hand: Control = menu.find_child("Hand", true, false)
	var new_game: Button = menu.find_child("NewGame", true, false)
	t.check(menu.find_child("Continue", true, false) == null and hand.main_button() == new_game and hand.selected_button() == new_game,
		"without a saved run New game is the main button")
	await _check_menu(menu, ["NewGame", "Adventure", "BuildDeck", "Unlocks", "Leaderboard", "Quit"])
	menu.free()
	# Looks like a save, but cannot be loaded.
	FileAccess.open(saves.file_path, FileAccess.WRITE).store_string(JSON.stringify({"version": 1, "screen": "map",
		"summary": {"class_name": "Warrior", "place": "Here", "floor": 3}, "state": {}, "objects": []}))
	menu = open.call()
	await t.process_frame
	hand = menu.find_child("Hand", true, false)
	var resume: Button = menu.find_child("Continue", true, false)
	new_game = menu.find_child("NewGame", true, false)
	t.check(resume != null and hand.main_button() == resume and hand.selected_button() == resume
			and resume.get_index() < new_game.get_index() and resume.tooltip_text == "Warrior · Here · fight 3"
			and new_game.tooltip_text != "", "Continue is the main button on a saved run")
	await _check_menu(menu, ["Continue", "NewGame", "Adventure", "BuildDeck", "Unlocks", "Leaderboard", "Quit"])
	resume = menu.find_child("Continue", true, false)
	resume.pressed.emit()
	await t.process_frame
	new_game = menu.find_child("NewGame", true, false)
	t.check(menu.find_child("Continue", true, false) == null and hand.main_button() == new_game
			and hand.selected_button() == new_game and hand.cards().size() == 6, "a broken save disappears from the menu")
	menu.free()
	saves.clear()
	saves.file_path = path
	var save := t.root.get_node("SaveManager")
	var was_played: String = save.last_played
	for pair: Array in [["warrior", "player_warrior"], ["mage", "player_mage"], ["", "player_warrior"]]:
		save.last_played = pair[0]
		menu = open.call()
		var scene: Control = menu.find_child("Scene", true, false)
		t.check(scene.art_of(&"Player").get_file() == pair[1] and scene.art_of(&"Boss") != "",
			"the last played class (%s) faces the final boss" % pair[0])
		menu.free()
	save.last_played = was_played
	var result: Control = load("res://scenes/screens/result.tscn").instantiate()
	t.root.add_child(result)
	t.check(result.find_child("NewRun", true, false).theme_type_variation == &"PrimaryButton"
			and result.find_child("MainMenu", true, false).theme_type_variation != &"PrimaryButton", "New run leads after a run")
	result.free()


## The hand of the main menu with the cards `names`, left to right: places, selection, hover,
## keys, sound, sizes and the islands behind it.
func _check_menu(menu: Control, names: Array) -> void:
	var hand: Control = menu.find_child("Hand", true, false)
	var cards: Array = hand.cards()
	var count := names.size()
	t.check(cards.map(func(c: Button) -> String: return String(c.name)) == names, "the hand holds %s" % [names])
	var ordered := true
	for i in range(1, count):
		ordered = ordered and cards[i].position.x > cards[i - 1].position.x and cards[i].get_index() > cards[i - 1].get_index()
	t.check(ordered, "the cards lie left to right")
	var start: Button = hand.selected_button()
	t.check(start == cards[0] and t.root.gui_get_focus_owner() == start, "the first card is selected and has focus at the start")
	var covered: Array[String] = []
	for i in count:
		var letters: PackedVector2Array = cards[i].get_global_transform() * cards[i].name_polygon()
		# Only cards to the right are drawn over this one.
		for j in range(i + 1, count):
			var other: PackedVector2Array = cards[j].get_global_transform() * cards[j].rest_polygon()
			if not Geometry2D.intersect_polygons(letters, other).is_empty():
				covered.append(String(cards[i].name))
	t.check(covered.is_empty(), "no neighbor covers a name at rest: %s" % [covered])

	var wash: Node = menu.find_child("Wash", true, false)
	var washes: GDScript = load("res://scripts/ui/menu_wash.gd")
	var scene: Control = menu.find_child("Scene", true, false)
	var deck: Button = menu.find_child("BuildDeck", true, false)
	deck.mouse_entered.emit()
	t.check(hand.selected_button() == deck and deck.z_index > 0
			and wash.get("_goal")[0] == Color(washes.MOODS[CardData.Element.WATER][0]), "hovering selects and changes the mood")
	t.check(scene.animation_of(&"Player") == &"cast", "the Player casts for Build deck")
	menu.find_child("NewGame", true, false).mouse_entered.emit()
	t.check(scene.animation_of(&"Player") == &"attack" and scene.animation_of(&"Boss") == &"cast",
		"the Player and the boss threaten each other for New game")
	t.check(menu.find_child("Stats", true, false) == null, "no stats in the corner")
	for card: Button in cards:
		# Points near the top, the middle and the left of the resting card.
		for point: Vector2 in [Vector2(96, 20), Vector2(96, 180), Vector2(40, 150)]:
			card.grab_focus()
			hand.advance(1.0)
			t.check(card._has_point(point), "%s keeps the hovered point after it rises" % card.name)
			for other: Button in cards:
				if other != card:
					var there: Vector2 = other.get_global_transform().affine_inverse() * (card.get_global_transform() * point)
					t.check(not other._has_point(there), "%s does not take the pointer from %s" % [other.name, card.name])
	for action: StringName in [&"ui_right", &"ui_left"]:
		cards[0].grab_focus()
		var seen := {}
		for i in count:
			var key := InputEventAction.new()
			key.action = action
			key.pressed = true
			t.root.push_input(key)
			seen[hand.selected] = true
		t.check(seen.size() == count and hand.selected == 0, "%s goes round all cards" % action)
	for action: StringName in [&"ui_up", &"ui_down"]:
		var key := InputEventAction.new()
		key.action = action
		key.pressed = true
		t.root.push_input(key)
		t.check(t.root.gui_get_focus_owner() == cards[0], "%s stays in the hand" % action)

	var before: Array[Vector2] = []
	var islands: Array[StringName] = [&"Island", &"Ember", &"Spire", &"Frost"]
	for island: StringName in islands:
		before.append(scene.island_offset(island))
	scene.advance(1.5)
	var moves: Array[Vector2] = []
	for i in islands.size():
		var move: Vector2 = scene.island_offset(islands[i]) - before[i]
		t.check(move.length() > 0.5 and moves.all(func(m: Vector2) -> bool: return not m.is_equal_approx(move)),
			"%s moves on its own" % islands[i])
		moves.append(move)

	var sound: Button = menu.find_child("Sound", true, false)
	var music: Control = menu.find_child("Music", true, false)
	t.check(not music.visible, "the volume controls start hidden")
	await t._click(sound.get_global_rect().get_center())
	t.check(music.visible, "Sound opens the volume controls")
	await t._click(music.get_global_rect().position + Vector2(4, 4))
	t.check(music.visible, "a click on the volume controls keeps them open")
	await t._click(Vector2(100, 100))
	t.check(not music.visible, "a click elsewhere closes them")
	await t._click(sound.get_global_rect().get_center())
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	t.root.push_input(escape)
	t.check(not music.visible, "Esc closes the volume controls")
	for window: Vector2 in [Vector2(1280, 720), Vector2(1024, 768), Vector2(1920, 1080)]:
		var frame := Control.new()
		frame.size = window
		t.root.add_child(frame)
		menu.reparent(frame, false)
		await t.process_frame
		var texts: Array[Rect2] = [sound.get_global_rect()]
		var clear := true
		for text: Rect2 in texts:
			clear = clear and Rect2(Vector2.ZERO, window).encloses(text)
		for card: Button in cards:
			card.grab_focus()
			hand.advance(1.0)
			for other: Button in cards:
				var shape: PackedVector2Array = other.raised_polygon() if other == card else other.rest_polygon()
				for point: Vector2 in other.get_global_transform() * shape:
					clear = clear and point.x >= 0.0 and point.x <= window.x
				for text: Rect2 in texts:
					var box := PackedVector2Array([text.position, Vector2(text.end.x, text.position.y), text.end,
						Vector2(text.position.x, text.end.y)])
					clear = clear and Geometry2D.intersect_polygons(box, other.get_global_transform() * shape).is_empty()
		t.check(clear, "cards and Sound stay apart and on the screen at %s" % window)
		menu.reparent(t.root, false)
		frame.free()
	cards[0].grab_focus()
