extends RefCounted
## Enemies that call more enemies (CallEffect, CallRules). Part of tests/run_tests.gd. The units are made here.

var t ## The test run: check(), lib, _hero().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Called enemies")
	_test_call()
	_test_cap_and_room()
	_test_beaten_and_unpaid()
	_test_mid_turn()
	_test_rounds()


func _test_call() -> void:
	var sim := _sim()
	var caller := _caller(sim)
	var leader := sim.leader
	caller.mana = caller.max_mana
	var plan: Dictionary = EnemyPlans.of(sim, caller)
	t.check(plan["skills"].size() == 1 and plan["skills"][0]["targets"].is_empty(), "the plan names no target")
	t.check(EnemyPlans.ability_text(caller) == "Call a Test Bone, at most 3 at a time.", "text: " + EnemyPlans.ability_text(caller))
	sim._events.clear()
	sim.cast_all(caller)
	var events := sim._events.filter(func(e: Dictionary) -> bool: return e["type"] == "called")
	var fresh := _called(sim)
	t.check(fresh.size() == 1 and events.size() == 1, "one is called: %d" % fresh.size())
	if fresh.size() != 1 or events.size() != 1:
		return
	var bone := fresh[0]
	t.check(events[0]["unit"] == caller.id and events[0]["units"] == [bone.id] and events[0]["cells"] == [bone.cell], "the event")
	t.check(bone.level == caller.level and bone.team == BattleSim.Team.ENEMY and bone.hp == bone.max_hp and bone.hp > 0, "its stats")
	t.check(BattleSim.cells_apart(bone.cell, caller.cell) == 1 and not BattleSim.is_player_cell(bone.cell), "next to the caller")
	t.check(sim.find_unit(bone.id) == bone and sim.leader == leader, "own id, same leader")
	t.check(sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.id == bone.id).size() == 1, "unique id")


func _test_cap_and_room() -> void:
	var sim := _sim(2)
	var caller := _caller(sim)
	for i in 3:
		sim.cast_all(caller)
	t.check(_called(sim).size() == 3, "never more than 3 alive: %d" % _called(sim).size())
	_called(sim)[0].hp = 0
	sim.cast_all(caller)
	var ids := {}
	for unit in sim.units:
		ids[unit.id] = true
	t.check(_called(sim).size() == 3 and ids.size() == sim.units.size(), "a dead one is replaced, ids stay unique")
	var full := _sim()
	for y in BattleSim.PLAYER_FIRST_ROW:
		for x in BattleSim.BOARD_WIDTH:
			if full.layout.has_cell(Vector2i(x, y)) and full.unit_at(Vector2i(x, y)) == null:
				full.units.append(full._make_unit(_caller(full).data, 1, BattleSim.Team.ENEMY, Vector2i(x, y)))
	var before := full.units.size()
	full._events.clear()
	full.cast_all(_caller(full))
	t.check(full.units.size() == before and not full._events.any(func(e: Dictionary) -> bool: return e["type"] == "called"),
		"no free cell: nothing happens")


func _test_beaten_and_unpaid() -> void:
	var sim := _sim()
	var caller := _caller(sim)
	sim.cast_all(caller)
	var bone := _called(sim)[0]
	sim.use_marks(9)
	sim.marks.draw()
	t.check(not bone in sim.marks.marked and not sim.marks.marked.is_empty(), "never marked")
	for foe in sim.living(BattleSim.Team.ENEMY):
		if foe != bone:
			sim.lose_hp(foe, 100000, "test", sim.units[0], false)
	sim._check_end()
	t.check(not sim.finished and bone.is_alive(), "it stays and keeps the fight going")
	var dead := sim.gold_rules.dead_enemies()
	sim.lose_hp(bone, 100000, "test", sim.units[0], false)
	sim._check_end()
	t.check(sim.gold_rules.dead_enemies() == dead, "it does not count for gold")
	t.check(sim.finished and sim.winner == "player", "beating it wins")


func _test_mid_turn() -> void:
	var sim := _sim()
	var caller := _caller(sim)
	sim.units[0].max_hp = 100000
	sim.units[0].hp = 100000
	caller.mana = caller.max_mana
	sim.run_turn()
	var fresh := _called(sim)
	t.check(fresh.size() == 1, "called while the turn runs: %d" % fresh.size())
	if fresh.is_empty():
		return
	var cell := fresh[0].cell
	sim.run_turn()
	t.check(fresh[0].cell != cell or fresh[0].stats.get("damage", 0) > 0, "it walks or attacks")
	t.check(EnemyPlans.all(sim).get(fresh[0].id, {}).get("target") != null, "it has a plan")


func _test_rounds() -> void:
	var sim := _sim()
	sim.use_next_round(_encounter(1), 0)
	var caller := _caller(sim)
	sim.cast_all(caller)
	var bone := _called(sim)[0]
	var full := sim._make_unit(bone.data, bone.level, BattleSim.Team.ENEMY, bone.cell)
	t.check(bone.max_hp == maxi(roundi(full.max_hp * sim.rules.first_round_hp), 1), "weakened like round 1")
	for foe in sim.living(BattleSim.Team.ENEMY):
		sim.lose_hp(foe, 100000, "test", sim.units[0], false)
	sim.round_rules.settle(sim)
	var ids := {}
	for unit in sim.units:
		ids[unit.id] = true
	t.check(sim.round == 2 and ids.size() == sim.units.size(), "ids stay unique in round 2")


func _called(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.flags.has(CallRules.CALLED))


func _caller(sim: BattleSim) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[0]


## A caller and one other enemy.
func _encounter(count: int) -> EncounterData:
	var bone := UnitData.new()
	bone.id = &"test_bone"
	bone.display_name = "Test Bone"
	bone.max_hp = 30
	var call := CallEffect.new()
	call.unit = bone
	call.count = count
	var encounter := EncounterData.new()
	for i in 2:
		var data := UnitData.new()
		data.id = StringName("test_caller_%d" % i)
		data.max_hp = 200
		data.attack_range = 4
		if i == 0:
			data.ability_mana = 90
			data.ability_name = "Rise"
			data.ability_effects.assign([call])
		var slot := EncounterSlot.new()
		slot.unit = data
		slot.level = 2
		slot.cell = Vector2i(2 + i * 2, 0)
		encounter.enemies.append(slot)
	return encounter


func _sim(count: int = 1) -> BattleSim:
	var sim := BattleSim.new(t.lib.rules, 100, 100, [t._hero("mosswarden", Vector2i(3, 5))], _encounter(count), 10, [], 1, 1, null, {}, null, 2.0)
	sim.start()
	return sim
