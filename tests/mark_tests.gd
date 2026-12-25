extends RefCounted
## Enemies that go for You (MarkRules). Part of tests/run_tests.gd.

var t ## The test run: check(), lib, _sim(), _hero().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Marks")
	_test_off_without_use_marks()
	_test_order()
	_test_who_is_never_marked()
	_test_plan_comes_true()
	_test_redirect()
	_test_random_hits()
	_test_drawn_away()
	_test_on_you()


## A fight in which nobody falls and only the enemies do damage.
func _fight(count: int, encounter: String = "slimes") -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 4), t._hero("aegis_01", Vector2i(2, 6), 4)], encounter)
	for unit: BattleUnit in sim.units + ([sim.commander] as Array[BattleUnit]):
		unit.crit_chance = 0
		unit.start_block = 0.0
		# Hero skills scale with their own HP: enemies get far more, so none of them falls.
		unit.max_hp = 1000000000 if unit.team == BattleSim.Team.ENEMY else 1000000
		unit.hp = unit.max_hp
		if unit.team == BattleSim.Team.PLAYER:
			unit.attack = 0
	sim.use_marks(count)
	return sim


func _test_off_without_use_marks() -> void:
	t.check(_fight(0).marks == null, "no marks without a count")


func _test_order() -> void:
	var sim := _fight(1)
	sim.start()
	var foes := sim.living(BattleSim.Team.ENEMY)
	var seen: Array[BattleUnit] = []
	for turn in foes.size():
		t.check(sim.marks.marked.size() == 1, "one enemy marked in turn %d" % sim.turn)
		seen.append_array(sim.marks.marked)
		sim.run_turn()
	for foe in foes:
		t.check(seen.count(foe) == 1, "%s is marked once in the first round" % foe.id)

	sim = _fight(1)
	foes = sim.living(BattleSim.Team.ENEMY)
	var hunter := foes[foes.size() - 1]
	hunter.data = hunter.data.duplicate()
	hunter.data.hunt = UnitData.Hunt.PLAYER
	foes[0].is_boss = true
	sim.start()
	for turn in 4:
		var expected := foes[0] if sim.turn % 2 == 0 else hunter
		t.check(sim.marks.marked.size() == 1 and sim.marks.marked[0] == expected, "turn %d: boss on even turns, else the hunter" % sim.turn)
		sim.run_turn()


func _test_who_is_never_marked() -> void:
	var sim := _fight(10)
	var foes := sim.living(BattleSim.Team.ENEMY)
	foes[0].stun_ticks = sim.turn_ticks()
	foes[1].flags["wake"] = true
	sim.start()
	t.check(not foes[0] in sim.marks.marked and not foes[1] in sim.marks.marked, "stunned and waiting enemies are not marked")


## Damage on You is announced as it happens, with the factor of the world.
func _test_plan_comes_true() -> void:
	var before: Array[float] = t.lib.rules.mark_damage
	var totals: Array[int] = []
	for factor: float in [1.0, 2.0]:
		t.lib.rules.mark_damage = [factor] as Array[float]
		var sim := _fight(2)
		sim.start()
		var total := 0
		for turn in 3:
			var plan := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
			t.check(plan["attackers"] >= 1, "an enemy comes for You in turn %d" % sim.turn)
			var hp := sim.commander.hp
			for foe in sim.marks.marked:
				t.check(EnemyPlans.of(sim, foe)["target"] == sim.commander, "%s is announced to attack You" % foe.id)
			sim.run_turn()
			var lost := hp - sim.commander.hp
			t.check(absi(lost - plan["loss"]) <= maxi(roundi(plan["loss"] * 0.35), 3),
				"x%.0f turn %d: announced %d, lost %d" % [factor, turn + 1, plan["loss"], lost])
			total += lost
		totals.append(total)
	t.lib.rules.mark_damage = before
	t.check(totals[1] > totals[0] * 1.6, "mark_damage counts: %d -> %d" % [totals[0], totals[1]])


func _only_you(sim: BattleSim, targets: Array[BattleUnit]) -> bool:
	return targets.size() == 1 and targets[0] == sim.commander


func _test_redirect() -> void:
	var sim := _fight(1)
	sim.start()
	var foe: BattleUnit = sim.marks.marked[0]
	var heroes := sim.living(BattleSim.Team.PLAYER)
	for kind: Effect.Target in [Effect.Target.ENEMY, Effect.Target.WEAKEST_ENEMY]:
		t.check(_only_you(sim, sim.get_targets(foe, kind, null, 2)), "one or some targets become You")
	t.check(_only_you(sim, sim.get_targets(foe, Effect.Target.RANDOM_ENEMY)), "a single random hit becomes You")
	var two := sim.get_targets(foe, Effect.Target.RANDOM_ENEMY, null, 2)
	t.check(two.size() == 2 and two[0] == sim.commander and two[1] in heroes, "of two random targets the first is You")
	var all := sim.get_targets(foe, Effect.Target.ALL_ENEMIES)
	t.check(all.size() == heroes.size() + 1 and all.count(sim.commander) == 1, "all heroes and You once")


## Thousand Blades and Chain Lightning: the 1st and 4th random hit on You, the plan says the same.
func _test_random_hits() -> void:
	for id: String in ["first_champion", "storm_harpy"]:
		var on_you := 2 if id == "first_champion" else 1
		var on_heroes := 4 if id == "first_champion" else 1
		for block: int in [0, 1]:
			var sim := _fight(1)
			sim.start()
			var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
			foe.data = t.lib.units[StringName(id)]
			foe.ability_name = foe.data.ability_name
			foe.ability_effects.assign(foe.data.ability_effects)
			foe.max_mana = foe.data.ability_mana
			foe.mana = foe.max_mana
			sim.marks.marked.assign([foe])
			sim.commander.block = block
			EnemyPlans.draw_targets(sim)
			var planned := {}
			for entry: Dictionary in EnemyPlans.of(sim, foe)["skills"][0]["targets"]:
				planned[entry["unit"].id] = 0 if block > 0 and entry["unit"] == sim.commander else entry["damage"]
			var hp := {}
			for unit: BattleUnit in sim.living(BattleSim.Team.PLAYER) + ([sim.commander] as Array[BattleUnit]):
				hp[unit.id] = unit.hp
			sim.take_events()
			sim.cast_all(foe)
			var hits := {true: 0, false: 0}
			for event: Dictionary in sim.take_events():
				if event["type"] == "damage" and event["source"] == foe.id:
					hits[event["target"] == sim.commander.id] += 1
			t.check(hits[true] == on_you and hits[false] == on_heroes, "%s: %d on You, %d on heroes" % [id, hits[true], hits[false]])
			for unit: BattleUnit in sim.living(BattleSim.Team.PLAYER) + ([sim.commander] as Array[BattleUnit]):
				var lost: int = hp[unit.id] - unit.hp
				t.check(lost == planned.get(unit.id, 0), "%s block %d, %s: announced %d, lost %d" % [id, block, unit.id, planned.get(unit.id, 0), lost])
			t.check(sim.commander.block == 0, "%s: one Block for the whole skill" % id)


func _test_drawn_away() -> void:
	var sim := _fight(1)
	sim.start()
	var foe: BattleUnit = sim.marks.marked[0]
	t.check(sim.marks.goes_for_you(foe), "a marked enemy goes for You")
	sim.skill_rules.taunting = true
	t.check(sim.marks.goes_for_you(foe), "also under Come at Me")
	sim.skill_rules.taunting = false
	foe.data = foe.data.duplicate()
	foe.data.hunt = UnitData.Hunt.WEAKEST
	var totem := sim.living(BattleSim.Team.PLAYER)[0]
	totem.data = totem.data.duplicate()
	totem.data.totem = true
	t.check(totem.is_totem() and not sim.marks.goes_for_you(foe), "a totem draws a marked hunter away")
	t.check(EnemyPlans.of(sim, foe)["target"] == totem, "and the plan says so")


func _test_on_you() -> void:
	var sim := _fight(1)
	sim.start()
	var full := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
	sim.commander.shield = 1
	var shielded := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
	t.check(full["attacks"] > 0 and not full["deadly"], "an attack is coming, not deadly")
	t.check(shielded["loss"] == full["loss"] - 1, "Shield takes from the loss")
	sim.commander.hp = 1
	t.check(EnemyPlans.on_you(EnemyPlans.all(sim), sim)["deadly"], "deadly at 1 HP")
