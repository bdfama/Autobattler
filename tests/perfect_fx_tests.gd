extends RefCounted
## PERFECT (scripts/ui/fx/perfect_fx.gd): every look runs to its end and frees itself, look and line
## never repeat, every line fits, and the event starts exactly one. UI scripts need the autoloads,
## so they are loaded, not named by class.

var t ## The test run.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	var script: GDScript = load("res://scripts/ui/fx/perfect_fx.gd")
	var lines: Array = load("res://scripts/ui/perfect_lines.gd").ALL
	await _test_every_look(script)
	_test_no_repeats(script, lines)
	_test_lines_fit(script, lines)
	await _test_event()
	await _test_dead_target(script)


func _test_every_look(script: GDScript) -> void:
	for look in script.LOOKS.size():
		var fx: Control = script.new(look)
		t.root.add_child(fx)
		fx.set_process(false)
		var name: String = script.LOOKS[look]
		t.check(fx.look == look, "%s is the look asked for" % name)
		t.check(fx.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s lets the mouse through" % name)
		var steps := 0
		while not fx.is_queued_for_deletion() and steps < 200:
			fx.advance(0.05)
			steps += 1
			if steps % 10 == 0:
				await t.process_frame
		t.check(steps * 0.05 > 4.9 and steps * 0.05 < 6.0, "%s ends after about 5.5 s, took %.2f" % [name, steps * 0.05])
		await t.process_frame
		t.check(not is_instance_valid(fx), "%s frees itself" % name)


func _test_no_repeats(script: GDScript, lines: Array) -> void:
	var look := -1
	var line := ""
	var looks := {}
	for i in 200:
		var fx: Control = script.new()
		t.check(fx.look != look, "not the same look twice in a row")
		t.check(fx.line != line and fx.line in lines, "not the same line twice in a row")
		look = fx.look
		line = fx.line
		looks[look] = true
		fx.free()
	t.check(looks.size() == script.LOOKS.size(), "every look comes up")


func _test_lines_fit(script: GDScript, lines: Array) -> void:
	for look in script.LOOKS.size():
		for line: String in lines:
			var rows: PackedStringArray = script.rows_of(look, line)
			var rect: Rect2 = script.line_rect(look, line)
			t.check(rows.size() <= 2, "two rows with %s: %s" % [script.LOOKS[look], line])
			t.check(rect.position.x >= 0.0 and rect.end.x <= 1280.0 and rect.end.y <= 720.0,
				"on screen with %s: %s" % [script.LOOKS[look], line])


func _test_event() -> void:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen._start_fight()
	screen.set_process(false)
	var events: Array[Dictionary] = [{"type": "perfect", "target": "none"}]
	screen._play._apply_events(events, false)
	t.check(screen.find_children("PerfectFx*", "", false, false).is_empty(), "none in a skipped fight")
	var stage: Node = screen.find_child("WispStage", false, false)
	stage.set_process(false)
	screen._play._apply_events(events)
	screen._play._apply_events(events)
	stage.advance(0.05)
	screen._play._apply_events(events)
	stage.advance(0.05)
	t.check(screen.find_children("PerfectFx*", "", false, false).size() == 1, "one in a fight")
	screen.free()
	run.deck.clear()


## A dead target gets only lines that stay true, still never the same twice in a row.
func _test_dead_target(script: GDScript) -> void:
	var lines: GDScript = load("res://scripts/ui/perfect_lines.gd")
	for line: String in lines.STILL_STANDING:
		t.check(line in lines.ALL, "a kept text: %s" % line)
	var last := ""
	for i in 200:
		var fx: Control = script.new(-1, "", true)
		t.check(fx.line != last and fx.line in lines.ALL and fx.line not in lines.STILL_STANDING, "a true line for a dead target")
		last = fx.line
		fx.free()
	var screen: Control = await t._battle_screen(0, {})
	screen._start_fight()
	screen.set_process(false)
	var play: RefCounted = load("res://scripts/screens/battle_playback.gd").new(screen)
	var foe: BattleUnit = screen.sim.living(BattleSim.Team.ENEMY)[0]
	foe.hp = 0
	var stage: Node = screen.find_child("WispStage", false, false)
	stage.set_process(false)
	play.show_perfect(foe.id)
	stage.advance(0.05)
	var shown := screen.find_children("PerfectFx*", "", false, false)
	t.check(shown.size() == 1 and shown[0].line not in lines.STILL_STANDING, "the dead target of the event counts")
	screen.free()
	t._fresh_run().deck.clear()
