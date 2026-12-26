extends RefCounted
## Fights in two rounds in the run: openings on the map, saves, the sim, par turns and fast gold.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var db: Node
var saver: GDScript


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")


func run() -> void:
	print("Rounds in the run")
	saver = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_round_run.json"
	_test_plan()
	_test_saves()
	_test_sim()
	_test_pace()
	saver.clear()
	saver.file_path = file


func _start(p_seed: int = 5) -> void:
	state.start_run(db.library.classes[&"warrior"], p_seed)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()


func _openings() -> Array:
	return state.map.map(func(node: MapNode) -> StringName: return node.opening.id if node.opening != null else &"")


func _test_plan() -> void:
	var bad := {}
	for p_seed in range(1, 21):
		_start(p_seed)
		for world in range(1, 3): # Eternal has its own shape: eternal_run_tests.gd.
			var first: MapNode = state.map[0]
			var epic: MapNode = state.map[1]
			var boss: MapNode = state.map[2]
			if first.opening != null:
				bad["first"] = [p_seed, world]
			if epic.opening == null or epic.opening.kind != EncounterData.Kind.NORMAL:
				bad["epic"] = [p_seed, world]
			var wanted := EncounterData.Kind.NORMAL if world == 1 else EncounterData.Kind.ELITE
			if boss.opening == null or boss.opening.kind != wanted:
				bad["boss"] = [p_seed, world]
			elif world > 1 and (boss.opening.trick == null or boss.opening.trick.id == epic.encounter.trick.id):
				bad["trick"] = [p_seed, world]
			state.start_next_act()
	t.check(bad.is_empty(), "rounds: the plan of both worlds: %s" % bad)


func _test_saves() -> void:
	_start()
	var made := _openings()
	saver.checkpoint("map")
	state.map[1].opening = null
	saver.resume()
	t.check(_openings() == made, "rounds: openings survive a save")
	for node: MapNode in state.map:
		node.opening = null
	saver.checkpoint("map")
	saver.resume()
	var first := _openings()
	saver.resume()
	t.check(first == _openings() and first[1] != &"" and first[2] != &"", "rounds: an old save gets the same openings twice")
	for node: MapNode in state.map:
		node.opening = null
	state.current_node = 1
	saver.checkpoint("battle")
	saver.resume()
	t.check(state.map[0].opening == null and state.map[1].opening != null, "rounds: a fight still to play gets one")
	state.map[1].opening = null
	saver.checkpoint("map")
	saver.resume()
	t.check(state.map[1].opening == null and state.map[2].opening != null, "rounds: a fought node gets none")


func _sim() -> BattleSim:
	return BattleSim.new(state.rules, 100000, 100000, [], state.first_encounter(), state.floor_number(), [] as Array[RelicData], 3)


func _test_sim() -> void:
	_start()
	state.current_node = 0
	var sim := _sim()
	state.prepare_sim(sim)
	t.check(state.first_encounter() == state.current_encounter() and sim.rounds() == 1, "rounds: place 1 has one")
	state.current_node = 2
	sim = _sim()
	state.prepare_sim(sim)
	sim.start()
	t.check(state.first_encounter() == state.map[2].opening and sim.rounds() == 2
			and sim.next_encounter() == state.current_encounter(), "rounds: the boss comes in round 2")
	t.check(sim.ban_rules == null and not state.bans.is_empty(), "rounds: no bans in round 1")
	for unit in sim.living(BattleSim.Team.ENEMY):
		sim.lose_hp(unit, 1000000, "Test")
	for i in 1000:
		if sim.round == 2 or sim.finished:
			break
		if sim.planning:
			sim.end_turn()
		sim.step()
	t.check(sim.round == 2 and sim.ban_rules != null, "rounds: the bans come with the boss")


func _test_pace() -> void:
	_start()
	var rules: GameRules = state.rules
	state.current_node = 2
	var par: int = rules.chest_par_turns[state.first_encounter().kind]
	var limit: int = rules.fast_win_turns[EncounterData.Kind.BOSS] + par
	t.check(state.fast_turns() == limit and state.fast_gold(limit - 1) == rules.fast_win_gold and state.fast_gold(limit) == 0,
			"rounds: the fast win limit grows")
	state.note_pace(limit, 60.0)
	t.check(state.chest_progress()["par_turns"] == rules.chest_par_turns[EncounterData.Kind.BOSS] + par, "rounds: par of both rounds")
