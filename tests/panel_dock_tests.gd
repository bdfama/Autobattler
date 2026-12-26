extends RefCounted
## Panels that move and close (PanelDock), on their own and on the fight screen. Places are kept
## in a dictionary of the test, never in the save. Part of tests/run_tests.gd.

var t
var _saved: Dictionary = {}


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	_test_dock()
	await _test_screen()


func _keep(id: String, place: Dictionary) -> void:
	_saved[id] = place.duplicate()


func _dock(places: Dictionary, panel: Control) -> Control:
	var dock: Control = load("res://scripts/ui/panel_dock.gd").new().setup(places, _keep)
	t.root.add_child(dock)
	dock.add(&"thing", panel, func() -> Vector2: return Vector2(900, 100), "recipe", "the thing")
	dock.sync()
	return dock


func _panel() -> Control:
	var panel := Control.new()
	panel.size = Vector2(200, 100)
	t.root.add_child(panel)
	return panel


func _press(dock: Control, at: Vector2, pressed: bool, double := false) -> void:
	var event: InputEventMouseButton = t._button(at, pressed)
	event.double_click = double
	dock._input(event)


func _test_dock() -> void:
	_saved.clear()
	var panel := _panel()
	var dock := _dock({}, panel)
	t.check(panel.position == Vector2(900, 100), "a panel starts in its own place")
	_press(dock, Vector2(950, 108), true)
	dock._input(t._motion(Vector2(450, 308)))
	_press(dock, Vector2(450, 308), false)
	t.check(panel.position == Vector2(400, 300) and _saved["thing"]["x"] == 400.0, "dragged by its top edge: %s" % panel.position)
	_press(dock, Vector2(450, 380), true)
	t.check(not dock.is_dragging(), "not by its middle")
	_press(dock, Vector2(450, 308), true)
	dock._input(t._motion(Vector2(-500, -500)))
	_press(dock, Vector2(-500, -500), false)
	t.check(panel.position.x == 0.0 and panel.position.y >= UiKit.HEADER_HEIGHT, "stays on screen, under the header")
	_press(dock, Vector2(50, panel.position.y + 8), true, true)
	t.check(panel.position == Vector2(900, 100) and not _saved["thing"].has("x"), "double click: its own place again")
	var cross: Button = dock.find_child("Cross_thing", false, false)
	var chip: Button = dock.find_child("Chip_thing", false, false)
	t.check(cross.visible and not chip.visible, "a cross on it")
	cross.pressed.emit()
	t.check(not panel.visible and chip.visible and _saved["thing"]["closed"], "closed: a button instead")
	t.check(chip.position.y < 100.0 and chip.get_global_rect().end.x <= 1280.0, "right under the header at the right")
	var kept := _saved.duplicate(true)
	dock.free()
	panel.free()
	panel = _panel()
	dock = _dock(kept, panel)
	t.check(not panel.visible, "it stays closed the next time")
	dock.find_child("Chip_thing", false, false).pressed.emit()
	t.check(panel.visible and panel.position == Vector2(900, 100), "the button brings it back")
	dock.free()
	panel.free()
	panel = _panel()
	dock = _dock({"thing": {"closed": true, "x": 10.0, "y": 200.0}}, panel)
	dock.locked = true
	panel.visible = true
	dock.sync()
	t.check(panel.visible and panel.position == Vector2(900, 100) and not dock.find_child("Cross_thing", false, false).visible,
		"locked (tutorial): open, in its own place, no cross")
	_press(dock, Vector2(950, 108), true)
	t.check(not dock.is_dragging(), "and it does not move")
	dock.free()
	panel.free()


func _test_screen() -> void:
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen.set_process(false)
	screen._start_fight()
	var dock: Control = screen._panels.dock
	dock._places = {}
	dock._save = _keep
	screen._process(0.05)
	var panels: Array[Control] = []
	for panel: Control in [screen._slot, screen._threats, screen._boss_rule, screen._foe_list, screen._panels.allies]:
		if panel != null and panel.is_visible_in_tree() and panel.size.y > 0.0:
			panels.append(panel)
	for i in panels.size():
		for k in range(i + 1, panels.size()):
			t.check(not panels[i].get_global_rect().intersects(panels[k].get_global_rect()), "%s and %s apart" % [panels[i].name, panels[k].name])
	screen._stats.visible = true
	screen._log.visible = true
	screen._process(0.05)
	t.check(not screen._stats.get_global_rect().intersects(screen._log.get_global_rect()), "monitor and log apart")
	dock.find_child("Cross_damage", false, false).pressed.emit()
	t.check(not screen._stats.visible and dock.find_child("Chip_damage", false, false) == null, "the monitor closes to its header button")
	dock.find_child("Cross_recipe", false, false).pressed.emit()
	screen._process(0.05)
	t.check(not screen._slot.visible and dock.find_child("Chip_recipe", false, false).visible, "the recipe slot closes")
	t.check(screen._ui_covers(dock.find_child("Chip_recipe", false, false).get_global_rect().get_center()), "its button is not the field")
	dock.find_child("Chip_recipe", false, false).pressed.emit()
	screen._process(0.05)
	t.check(screen._slot.visible and screen._slot.position == screen.SLOT_AT, "and comes back")
	screen.free()
	t.root.get_node("RunState").deck.clear()
