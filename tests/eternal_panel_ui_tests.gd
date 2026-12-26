extends RefCounted
## The panels at the right of an Eternal fight (RoundPeek, BossRulePanel, FightThreats): they end above
## the bench places and never lie over Start battle, and one panel holds every Elite's passives.
## Part of tests/run_tests.gd. UI scripts need the autoloads, so they are not named by class here.

const BLOCKS := [1, 2, 3, 8]
const SETTLE_FRAMES := 70

var t ## The test run: check(), lib, _fresh_run().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Eternal panel UI")
	for block: int in BLOCKS:
		var run := _run_in(block)
		var fights: Array = range(run.map.size()).filter(func(i: int) -> bool: return run.map[i].encounter != null)
		for id: int in fights:
			await _test_node(run, block, id)


func _run_in(block: int) -> Node:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 9)
	run.act = run.rules.worlds_per_run + block
	run.floor_offset = (run.act - 1) * run.rules.map_floors
	run._generate_map()
	return run


func _test_node(run: Node, block: int, id: int) -> void:
	run.current_node = id
	if block > 3:
		run.last_off = PackedStringArray(["Dawn Prism"])
	var at := "eternal panels, block %d node %d" % [block, id]
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	for i in SETTLE_FRAMES:
		await t.process_frame
	var bench: Control = screen.find_child("BenchPlaces", true, false)
	var start: Control = screen.find_child("Main", true, false)
	for panel: Control in _panels(screen):
		var rect := panel.get_global_rect()
		t.check(not rect.intersects(start.get_global_rect()), "%s: %s leaves Start battle free" % [at, panel.name])
		t.check(rect.end.y <= bench.global_position.y, "%s: %s ends above the bench (%d, bench %d)"
			% [at, panel.name, rect.end.y, bench.global_position.y])
	var threats: Node = screen.find_child("Threats", true, false)
	t.check(threats.get_children().filter(func(c: Node) -> bool: return str(c.name).begins_with("Threat_passives")).size() <= 1,
		"%s: one panel of Elite passives" % at)
	var opening: EncounterData = run.first_encounter()
	var last: EncounterData = run.current_encounter()
	if opening != last and last.enemies.any(func(s: EncounterSlot) -> bool: return s != null and s.elite) \
			and not run.map[id].passives.get("main", {}).is_empty():
		var panel: Node = threats.get_node_or_null("Threat_passives")
		t.check(panel != null and (panel as Control).tooltip_text.contains("(Round 2)"),
			"%s: the passives of round 2 are there" % at)
	start.pressed.emit()
	for i in SETTLE_FRAMES:
		await t.process_frame
	for panel: Control in _panels(screen):
		t.check(panel.get_global_rect().end.y <= 416.0, "%s, fight: %s stays above the cards (%d)"
			% [at, panel.name, panel.get_global_rect().end.y])
	screen.queue_free()
	await t.process_frame


func _panels(screen: Control) -> Array[Control]:
	var found: Array[Control] = []
	for node_name: String in ["RoundPeek", "BossRule", "Threats"]:
		var panel: Control = screen.find_child(node_name, true, false)
		if panel != null and panel.is_visible_in_tree() and (node_name != "Threats" or panel.get_child_count() > 0):
			found.append(panel)
	return found
