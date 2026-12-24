extends RefCounted
## The Esc menu (PauseMenu) and the Player's own name and portrait.
## Part of tests/run_tests.gd. PauseMenu needs the autoloads, so it is loaded late.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_name_and_portrait()
	await _test_menu()


func _test_name_and_portrait() -> void:
	var run: Node = t.root.get_node("RunState")
	run.start_run(t.lib.classes[&"mage"], 1)
	t.check(run.you.get_display_name() == "Gwyn" and PortraitView.create_player(Vector2(64, 64)) != null,
		"mage: called Gwyn, with a portrait")
	run.start_run(t.lib.classes[&"warrior"], 1)
	t.check(run.you.get_display_name() == "David", "warrior: called David")
	t.check(run.preview_unit(run.you).display_name == "David", "the fight calls him David too")
	var picture := PieceIcon.make_you_picture(64)
	t.check(picture.find_child("PortraitView", true, false) != null, "his picture is the portrait")
	picture.free()
	var bar := YouBar.new().setup(Vector2(318, 52))
	bar.show_hp(100, 100, 0, "")
	t.check(bar.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("David")),
		"HP bar says David")
	bar.free()


func _escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	t.root.push_input(event)


func _test_menu() -> void:
	var run: Node = t.root.get_node("RunState")
	var bus: Node = t.root.get_node("EventBus")
	var before: String = bus.current_screen
	run.start_run(t.lib.classes[&"warrior"], 1)
	var menu: CanvasLayer = load("res://scripts/ui/pause_menu.gd").new()
	t.root.add_child(menu)
	await t.process_frame

	bus.current_screen = "main_menu"
	_escape()
	t.check(not menu.is_open(), "no pause menu outside a run")

	bus.current_screen = "shop"
	_escape()
	t.check(menu.is_open() and t.paused, "Esc opens the menu and pauses")
	t.check(menu.find_child("Volume", true, false) != null and menu.find_child("Quit", true, false) != null
		and menu.find_child("Note", true, false) != null, "sliders, quit and what is lost")
	_escape()
	t.check(not menu.is_open() and not t.paused, "Esc again continues")

	var picker := DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Deck")
	t.root.add_child(picker)
	_escape()
	t.check(not menu.is_open() and picker.is_queued_for_deletion(), "an open popup takes Esc first")
	await t.process_frame

	bus.current_screen = "map"
	_escape()
	t.check(menu.is_open() and menu.find_child("Note", true, false) == null, "on the map nothing is lost")
	menu.close()

	menu.free()
	bus.current_screen = before
	t.paused = false
