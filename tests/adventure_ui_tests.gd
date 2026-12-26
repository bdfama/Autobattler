extends RefCounted
## The adventure screen: the menu card, the chapter list and walking a whole chapter.
## UI scripts need the autoloads, so they are not named by class here.

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	var save: Node = t.root.get_node("SaveManager")
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	save.adventure = {}
	save.save_game()
	save.load_game()
	await _test_menu()
	await _test_chapter(false)
	await _test_chapter(true)
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(player_file):
		DirAccess.remove_absolute(player_file)
	save.load_game()


func _open(scene: String) -> Control:
	var screen: Control = load("res://scenes/screens/%s.tscn" % scene).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _test_menu() -> void:
	var menu: Control = await _open("main_menu")
	t.check(menu.find_child("Adventure", true, false) is Button, "adventure ui: the main menu has the button")
	menu.free()


func _test_chapter(side: bool) -> void:
	var screen: Control = await _open("adventure")
	var first: Button = screen.find_child("Chapter_fall", true, false)
	var locked: Button = screen.find_child("Chapter_doorstep", true, false)
	t.check(screen.view() == "list" and first != null and not first.disabled and locked.disabled,
		"adventure ui: the list opens with the first chapter")
	first.pressed.emit()
	var seen: Array[String] = []
	var steps := 0
	while screen.view() not in ["complete", "list"] and steps < 500:
		steps += 1
		var step: Dictionary = screen.shown()
		seen.append(screen.view())
		match screen.view():
			"choice_hero", "choice_build":
				t.check(screen.choose(step["options"][0]["id"]), "adventure ui: a choice goes on")
			"side_offer":
				screen.take_side(side)
			_:
				screen.advance()
	t.check(screen.view() == "complete" and "lines" in seen and "choice_hero" in seen and "fight" in seen,
		"adventure ui: a chapter walks to its end (%s, %d steps)" % [screen.view(), steps])
	screen.advance()
	t.check(screen.view() == "list" and screen.find_child("Chapter_fall", true, false) != null,
		"adventure ui: and back to the chapter list")
	screen.open_chapter("fall", true)
	screen.show_list()
	t.check(screen.find_child("Restart_fall", true, false) != null, "adventure ui: a halfway chapter offers Restart")
	screen.free()
