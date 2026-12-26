extends RefCounted
## Passives of bosses and Elites in the run (RunPassives). Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var db: Node
var saver: GDScript


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")


func run() -> void:
	print("Passives in the run")
	saver = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_passive_run.json"
	_test_counts()
	_test_seed()
	_test_saves()
	_test_swap()
	_test_sim()
	_test_tutorial()
	saver.clear()
	saver.file_path = file


func _start(p_seed: int = 5) -> void:
	state.start_run(db.library.classes[&"warrior"], p_seed)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()


func _all() -> Array:
	return state.map.map(func(node: MapNode) -> Dictionary: return node.passives.duplicate(true))


## Whether `node` has exactly `wanted` passives for the lead of `key`, none double or fixed.
func _fits(node: MapNode, key: String, encounter: EncounterData, wanted: int) -> bool:
	if wanted == 0:
		return not node.passives.has(key)
	var slots: Dictionary = node.passives.get(key, {})
	if slots.size() != 1 or not slots.has(0):
		return false
	var ids: Array = slots[0]
	var fixed: Array = encounter.enemies[0].unit.passives
	return ids.size() == wanted and ids.all(func(id: StringName) -> bool: return ids.count(id) == 1 and not fixed.has(id))


func _test_counts() -> void:
	var bad := []
	for p_seed in range(1, 16):
		_start(p_seed)
		for world in range(1, 3):
			for node: MapNode in state.map:
				for part: Array in [["main", node.encounter], ["opening", node.opening]]:
					var encounter: EncounterData = part[1]
					var wanted := 0
					if encounter != null and encounter.kind == EncounterData.Kind.ELITE:
						wanted = 1
					elif encounter != null and encounter.kind == EncounterData.Kind.BOSS:
						wanted = world
					if not _fits(node, part[0], encounter, wanted):
						bad.append([p_seed, world, node.index, part[0]])
			state.start_next_act()
		if state.map.any(func(node: MapNode) -> bool: return not node.passives.is_empty()):
			bad.append([p_seed, "eternal"])
	t.check(bad.is_empty(), "passives: counts per node: %s" % [bad])


func _test_seed() -> void:
	_start(9)
	var first := _all()
	var rolled: int = state.rng.state
	for node: MapNode in state.map:
		RunPassives.draw(state, node)
	t.check(_all() == first and state.rng.state == rolled, "passives: the same again, run.rng untouched")
	_start(9)
	t.check(_all() == first, "passives: the seed gives them")


func _test_saves() -> void:
	_start(11)
	var before := _all()
	state.enter_node(0)
	saver.checkpoint("battle")
	t.check(saver.resume() == "battle" and _all() == before, "passives: saved with the map")
	var ids: Array = state.map[2].passives["main"][0]
	t.check(ids.get_typed_builtin() == TYPE_STRING_NAME, "passives: ids stay StringNames")
	for node: MapNode in state.map:
		node.passives = {}
	saver.checkpoint("battle")
	t.check(saver.resume() == "battle" and _all() == before, "passives: an old save gets them")


func _test_swap() -> void:
	_start(3)
	state.enter_node(0)
	state.gold = 1000
	var boss: MapNode = state.map[2]
	t.check(state.swap_boss() and _fits(boss, "main", boss.encounter, 1), "passives: a swapped boss gets its own")


func _test_sim() -> void:
	_start(7)
	state.start_next_act()
	for index in 3:
		state.enter_node(index)
	var node: MapNode = state.map[2]
	var sim := BattleSim.new(state.rules, 100000, 100000, [], state.first_encounter(), state.floor_number(), [], 1, state.act)
	state.prepare_sim(sim)
	var first: Array = sim.living(BattleSim.Team.ENEMY)
	t.check(_has(first[0], node.passives["opening"][0]) and _company_clean(first), "passives: round 1 reaches the Elite")
	var next: Dictionary = sim.next_passives
	t.check(next == node.passives["main"], "passives: round 2 waits for the boss")
	sim.start()
	for unit in sim.living(BattleSim.Team.ENEMY):
		sim.lose_hp(unit, 10000000, "test")
	for i in 1000:
		if sim.round == 2 or sim.finished:
			break
		if sim.planning:
			sim.end_turn()
		sim.step()
	var second: Array = sim.living(BattleSim.Team.ENEMY)
	t.check(sim.round == 2 and _has(second[0], node.passives["main"][0]), "passives: round 2 reaches the boss")


func _has(unit: BattleUnit, ids: Array) -> bool:
	return ids.all(func(id: StringName) -> bool: return unit.passives.has(id))


func _company_clean(units: Array) -> bool:
	return units.slice(1).all(func(u: BattleUnit) -> bool: return u.passives == u.data.passives)


func _test_tutorial() -> void:
	var done: bool = t.root.get_node("SaveManager").tutorial_done
	state.start_tutorial(1)
	var wanted := [{}, {"main": {0: [&"sharp_eyes"]}}, {"main": {0: [&"clear_mind"]}}]
	t.check(_all() == wanted, "passives: the tutorial's are fixed: %s" % [_all()])
	t.root.get_node("SaveManager").tutorial_done = done
