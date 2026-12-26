extends RefCounted
## Fights in two rounds on screen (BattleRounds, RoundPeek, RoundBanner).
## Part of tests/run_tests.gd. UI scripts need the autoloads, so they are not named by class here.

var t ## The test run: check(), lib, _fresh_run().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Round UI")
	await _test_map()
	await _test_fight(MapNode.Type.BOSS)
	await _test_fight(MapNode.Type.ELITE)
	await _test_trick_of_round_1()


func _run_at(type: MapNode.Type) -> Node:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	run.act = 2
	for id: int in run.map.size():
		if run.map[id].type == type:
			run.current_node = id
	return run


func _screen() -> Control:
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _test_map() -> void:
	var run := _run_at(MapNode.Type.BOSS)
	var node: MapNode = run.map[run.current_node]
	run.current_node = -1
	var map: Control = load("res://scenes/screens/map.tscn").instantiate()
	t.root.add_child(map)
	await t.process_frame
	var card: Control = map.find_child("Card_%d" % node.index, true, false)
	var said: String = (card.find_child("Enemies", true, false) as Label).text + card.tooltip_text
	t.check(said.contains("Round 1: ") and said.contains("Round 2: "), "round ui: the destination card names both rounds")
	map.queue_free()
	await t.process_frame


func _test_fight(type: MapNode.Type) -> void:
	var run := _run_at(type)
	var first: EncounterData = run.first_encounter()
	var last: EncounterData = run.current_encounter()
	var screen := await _screen()
	var peek: Control = screen.find_child("RoundPeek", true, false)
	t.check(peek != null and (peek.find_child("Next", true, false) as Label).text.contains(last.display_name),
		"round ui: the preparation names round 2")
	var faces: Node = peek.find_child("Faces", true, false)
	t.check(faces.get_child_count() > 0, "round ui: with their faces")
	var board: BoardView = screen.find_children("*", "BoardView", true, false)[0]
	t.check(first.enemies.all(func(s: EncounterSlot) -> bool: return board.token_on(s.cell) != null),
		"round ui: the board shows round 1")

	screen._start_fight()
	screen.set_process(false)
	screen._process(0.0)
	var sim: BattleSim = screen.sim
	var label: Label = screen.find_child("Round", true, false)
	t.check(label.visible and label.text == "Round 1/2" and label.tooltip_text.begins_with("Next: "),
		"round ui: the fight counts the rounds")
	t.check(peek.visible, "round ui: who comes next stays in sight in round 1")
	var rule: Control = screen.find_child("BossRule", true, false)
	t.check(rule == null or not rule.visible, "round ui: no boss rule yet")

	var old: Array = sim.living(BattleSim.Team.ENEMY)
	var hand: Array = screen.deck.hand.duplicate()
	var energy: int = screen.energy
	for unit: BattleUnit in old:
		sim.lose_hp(unit, 10000000, "Test")
	screen._process(0.0)
	screen._process(0.0)
	t.check(sim.round == 2, "round ui: round 2 has come")
	var banner: Control = screen.find_child("RoundBanner", true, false)
	t.check(banner != null and (banner.find_child("Who", true, false) as Label).text == last.display_name,
		"round ui: the banner names who comes")
	t.check(label.text == "Round 2/2" and not peek.visible, "round ui: the label moves on, the peek goes")
	t.check(sim.living(BattleSim.Team.ENEMY).all(func(u: BattleUnit) -> bool:
		return board.get_children().any(func(n: Node) -> bool: return n is UnitToken and n.unit_id == u.id)),
		"round ui: every new enemy has a token")
	t.check(not board.get_children().any(func(n: Node) -> bool:
		return n is UnitToken and old.any(func(u: BattleUnit) -> bool: return u.id == n.unit_id)),
		"round ui: the fallen leave")
	t.check(rule == null or rule.visible, "round ui: the boss rule shows with the boss")
	t.check(screen.deck.hand == hand and screen.energy == energy, "round ui: hand and energy stay")
	t.check(screen.phase != screen.Phase.DONE and screen.find_child("VictoryPanel", true, false) == null,
		"round ui: no victory yet")
	screen.queue_free()
	await t.process_frame


## An Elite that opens the boss fight dies while planning: round 2 is there before its last events are
## shown, so the show may not lean on the rules of a trick that is gone.
func _test_trick_of_round_1() -> void:
	for id: StringName in t.lib.tricks:
		var run := _run_at(MapNode.Type.BOSS)
		var node: MapNode = run.map[run.current_node]
		node.opening = t.lib.encounters[&"golem_pair"].duplicate()
		node.opening.trick = t.lib.tricks[id]
		var screen := await _screen()
		screen._start_fight()
		screen.set_process(false)
		screen._process(0.0)
		var sim: BattleSim = screen.sim
		var rules := sim.trick_rules
		if id == &"bomber":
			rules._lay_bomb(sim)
		for unit: BattleUnit in sim.living(BattleSim.Team.ENEMY):
			for blow in 20: # An Elite survives a single one (BlowLimit).
				if unit.is_alive():
					sim.lose_hp(unit, 10000000, "Test")
		sim.round_rules.settle(sim)
		t.check(sim.round == 2 and sim.trick_rules == null, "round ui, %s: round 2 without the trick" % id)
		var events: Array[Dictionary] = sim.take_events()
		t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "trick" and e["step"] == &"end"), "round ui, %s: the trick ends" % id)
		screen._play._apply_events(events)
		var log_text: String = screen._log.get_parsed_text()
		t.check(log_text.contains("The %s is stopped." % t.lib.tricks[id].display_name) and log_text.contains("Round 2:"),
			"round ui, %s: the end of the trick and round 2 are shown" % id)
		screen.queue_free()
		await t.process_frame
