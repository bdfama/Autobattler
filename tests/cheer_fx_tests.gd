extends RefCounted
## Cheer (scripts/ui/fx/cheer_fx.gd): ends by itself, takes no clicks, no line twice in a row, every
## line on screen, David's lines only for the warrior, never beside PERFECT, none in a skipped fight.
## UI scripts need the autoloads, so they are loaded, not named by class.

var t ## The test run.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	var script: GDScript = load("res://scripts/ui/fx/cheer_fx.gd")
	var lines: GDScript = load("res://scripts/ui/cheer_lines.gd")
	await _test_every_look(script)
	_test_lines(script, lines)
	await _test_event(&"warrior", lines)
	await _test_event(&"mage", lines)


func _test_every_look(script: GDScript) -> void:
	for look in script.LOOKS:
		var fx: Control = script.new(false, look, "That's my hero!")
		t.root.add_child(fx)
		fx.set_process(false)
		t.check(fx.look == look and fx.line == "That's my hero!", "look and line are those asked for")
		t.check(fx.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the mouse goes through")
		for child: Control in fx.get_children():
			t.check(child.mouse_filter == Control.MOUSE_FILTER_IGNORE, "also through HaloWisp")
		var steps := 0
		while not fx.is_queued_for_deletion() and steps < 200:
			fx.advance(0.05)
			steps += 1
			if steps % 10 == 0:
				await t.process_frame
		t.check(steps * 0.05 > 2.8 and steps * 0.05 < 3.6, "ends after about 3 s, took %.2f" % (steps * 0.05))
		await t.process_frame
		t.check(not is_instance_valid(fx), "frees itself")


func _test_lines(script: GDScript, lines: GDScript) -> void:
	var last := ""
	var look := -1
	for i in 200:
		var david := i % 2 == 0
		var fx: Control = script.new(david)
		t.check(fx.line != last and fx.look != look, "not the same line or look twice in a row")
		t.check(fx.line in lines.ANYONE or (david and fx.line in lines.DAVID), "a line for this player")
		last = fx.line
		look = fx.look
		fx.free()
	for line: String in script.lines_for(true):
		var rect: Rect2 = script.line_rect(line)
		t.check(script.rows_of(line).size() <= 2, "two rows: %s" % line)
		t.check(Rect2(0, 0, 1280, 360).encloses(rect), "in the upper half: %s" % line)


func _test_event(class_id: StringName, lines: GDScript) -> void:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[class_id], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen._start_fight()
	screen.set_process(false)
	var play: RefCounted = load("res://scripts/screens/battle_playback.gd").new(screen)
	var big: Array[Dictionary] = [{"type": "big_play", "kills": 3}]
	play._apply_events(big, false)
	t.check(_of(screen, "CheerFx").is_empty(), "none in a skipped fight")
	var finish: RefCounted = load("res://scripts/screens/battle_finish.gd").new(screen)
	t.check(not finish.wisp_speaks(), "nothing holds the Victory screen")
	var davids := 0
	for i in 60:
		play._apply_events(big)
		var shown := _of(screen, "CheerFx")
		t.check(shown.size() == 1, "one at a time")
		davids += int(shown[0].line in lines.DAVID)
	t.check((davids > 0) == (class_id == &"warrior"), "David's lines only for the warrior (%s)" % class_id)
	t.check(finish.wisp_speaks(), "the Victory screen waits for his line")
	play.show_perfect("none")
	t.check(_of(screen, "CheerFx").is_empty(), "PERFECT sends the cheer away")
	play._apply_events(big)
	t.check(_of(screen, "CheerFx").is_empty(), "and no cheer beside it")
	screen.free()
	run.deck.clear()


func _of(screen: Control, prefix: String) -> Array[Node]:
	return screen.find_children(prefix + "*", "", false, false)
