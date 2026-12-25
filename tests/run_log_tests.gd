extends RefCounted
## The fight stats kept during a run (RunLog, RunState.fight_log). Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var state: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	_test_pack()
	_test_entry()
	_test_run_state()
	_test_ember_row()


func _fight() -> BattleSim:
	var sim: BattleSim = t._source_fight("slimes", 3)
	return sim


func _test_pack() -> void:
	var fixture: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/run_log.json"))
	for raw: Dictionary in fixture:
		var fight := RunLog.unpack(JSON.stringify(raw))
		t.check(not fight.is_empty() and RunLog.unpack(RunLog.pack(fight)) == fight, "run log: pack and unpack keep the entry")
		t.check(typeof(fight["act"]) == TYPE_INT and typeof(fight["seconds"]) == TYPE_FLOAT
			and typeof(fight["mult"]) == TYPE_FLOAT and typeof(fight["units"][0]["damage"]) == TYPE_INT
			and typeof(fight["sources"][0][7]) == TYPE_INT, "run log: whole numbers are int again")
	var sample := RunLog.unpack(JSON.stringify(fixture[0]))
	for i in 1000:
		sample["seconds"] = snappedf(i * 0.1, 0.1)
		sample["mult"] = snappedf(1.0 + i * 0.01, 0.01)
		if RunLog.unpack(RunLog.pack(sample)) != sample:
			t.check(false, "run log: %s s and x%s survive packing" % [sample["seconds"], sample["mult"]])
	for broken: String in ["", "{", "[]", "{\"act\":1}"]:
		t.check(RunLog.unpack(broken) == {}, "run log: broken text gives {} (%s)" % broken)


func _test_entry() -> void:
	var sim := _fight()
	var fight := RunLog.entry(sim, t.lib.encounters[&"slimes"], 2, 5, 17, sim.winner == "player")
	t.check(RunLog.unpack(RunLog.pack(fight)) == fight, "run log: a real fight survives packing")
	t.check(fight["act"] == 2 and fight["floor"] == 5 and fight["gold"] == 17 and fight["cards"] == sim.cards_played and sim.cards_played > 0
		and fight["biggest"] > 0 and fight["seconds"] > 0.0, "run log: fight numbers")
	var by_unit := {}
	for source: Array in fight["sources"]:
		for type: String in source[4]:
			t.check(source[4][type] != 0, "run log: no zero damage types")
			by_unit[source[0]] = by_unit.get(source[0], 0) + source[4][type]
	var you := 0
	for unit: Dictionary in fight["units"]:
		you += int(unit["id"] == "you")
		t.check(by_unit.get(unit["id"], 0) == unit["damage"], "run log: source damage of %s adds up" % unit["id"])
	t.check(you == 1, "run log: You is in the units")


func _test_run_state() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var real_path: String = saver.file_path
	saver.file_path = "user://test_run_log.json"
	state.start_run(t.lib.classes[&"warrior"], 5)
	state.current_node = state.available_nodes()[0]
	var sim := _fight()
	state.log_fight(sim, true, 12)
	state.log_fight(sim, false, 0)
	var before: Array[Dictionary] = state.fights()
	t.check(before.size() == 2 and before[0]["gold"] == 12 and not before[1]["won"], "run log: fights are kept")
	saver.checkpoint("map")
	state.fight_log.clear()
	t.check(saver.resume() == "map" and state.fights() == before, "run log: survives a save and resume")
	state.end_run(false)
	t.check(state.fights() == before, "run log: kept after the run ends")
	state.start_run(t.lib.classes[&"warrior"], 6)
	t.check(state.fight_log.is_empty(), "run log: a new run starts empty")
	state.active = false
	saver.clear()
	saver.file_path = real_path


func _test_ember_row() -> void:
	var layout := BoardLayout.plain()
	layout.spots = {Vector2i(4, 2): BoardLayout.Spot.EMBER}
	var sim: BattleSim = t._layout_sim(layout, [], "slimes")
	sim.start()
	var enemy: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	enemy.cell = Vector2i(4, 2)
	var hp_before := enemy.hp
	sim._tick_spot(enemy)
	var rows := sim.source_stats().filter(func(r: Dictionary) -> bool: return r["id"] == &"ember")
	t.check(rows.size() == 1 and rows[0]["name"] == "Ember floor" and rows[0]["kind"] == &"other"
		and rows[0]["unit"] == sim.commander and rows[0]["damage"] == hp_before - enemy.hp and rows[0]["damage"] > 0,
		"Ember floor damage has its own row")
