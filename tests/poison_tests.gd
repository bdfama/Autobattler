extends RefCounted
## Poison = no HP from anything, for some turns; doubling Burn stops at 50 (Davy, 26 Dec).
## Part of tests/run_tests.gd.

var t ## The test run: check(), _sim(), _hero(), _spell_of().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Poison")
	_test_no_heal()
	_test_turns()
	_test_cleanse()
	_test_enemy_healers()
	_test_burn_cap()
	_test_texts()
	_test_relics_and_deaths()


func _fight() -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5)), t._hero("aegis_01", Vector2i(2, 6))], "slimes")
	sim.start()
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 500
		unit.block = 0
		unit.hp_regen = 0.0
		unit.stun_ticks = 100000
		unit.crit_chance = 0
	sim.commander.max_hp = 500
	sim.commander.hp = 300
	sim.take_events()
	return sim


func _status(status: BattleUnit.Status, target: Effect.Target, stacks: int) -> ApplyStatusEffect:
	var effect := ApplyStatusEffect.new()
	effect.status = status
	effect.target = target
	effect.stacks = stacks
	effect.per_level = 0
	return effect


func _test_no_heal() -> void:
	var sim := _fight()
	for unit: BattleUnit in [sim.units[0], sim.commander, sim.living(BattleSim.Team.ENEMY)[0]]:
		unit.hp = 100
		sim.add_status(unit, BattleUnit.Status.POISON, 1)
		sim.heal(unit, 50)
		sim.add_status(unit, BattleUnit.Status.REGEN, 3)
		t.check(unit.hp == 100 and not sim.wants_heal(unit), "no heal on a Poisoned unit: %d" % unit.hp)
	var hero := sim.units[0]
	sim.run_turn()
	t.check(hero.hp == 100, "no Regen at the end of the Poisoned turn: %d" % hero.hp)
	t.check(hero.get_status(BattleUnit.Status.POISON) == 0, "it ran out")
	sim.heal(hero, 50)
	t.check(hero.hp == 150, "then heals work again: %d" % hero.hp)


func _test_turns() -> void:
	var sim := _fight()
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	sim.add_status(foe, BattleUnit.Status.POISON, 3)
	sim.add_status(foe, BattleUnit.Status.POISON, 4)
	t.check(foe.get_status(BattleUnit.Status.POISON) == sim.rules.max_poison, "turns add up to the most")
	var hp := foe.hp
	sim.deal_damage(sim.units[0], foe, 100, false)
	t.check(hp - foe.hp == 100, "no extra damage taken: %d" % (hp - foe.hp))
	hp = foe.hp
	sim.run_turn()
	t.check(foe.hp == hp and foe.get_status(BattleUnit.Status.POISON) == sim.rules.max_poison - 1, "no damage, one turn less")


func _test_cleanse() -> void:
	var sim := _fight()
	for unit: BattleUnit in [sim.units[0], sim.living(BattleSim.Team.ENEMY)[0]]:
		sim.add_status(unit, BattleUnit.Status.POISON, 2)
		sim.cleanse(unit, 0, [BattleUnit.Status.POISON] as Array[int])
		t.check(unit.get_status(BattleUnit.Status.POISON) == 0, "Poison can be cleansed by name")
		sim.add_status(unit, BattleUnit.Status.POISON, 2)
		sim.cleanse(unit)
		t.check(unit.get_status(BattleUnit.Status.POISON) == 0, "and with all debuffs")


func _test_enemy_healers() -> void:
	var sim := _fight()
	var foes := sim.living(BattleSim.Team.ENEMY)
	var heal := HealEffect.new()
	heal.target = Effect.Target.WEAKEST_ALLY
	foes[0].hp = 10
	foes[1].hp = 20
	sim.add_status(foes[0], BattleUnit.Status.POISON, 2)
	var picked := sim.effect_targets(foes[1], heal)
	t.check(picked.size() == 1 and picked[0] != foes[0], "a healer picks another ally")
	heal.target = Effect.Target.ALL_ALLIES
	t.check(not sim.effect_targets(foes[1], heal).has(foes[0]), "a heal for all leaves the Poisoned out")


func _test_burn_cap() -> void:
	var sim := _fight()
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	var twice := MultiplyStatusEffect.new()
	twice.target = Effect.Target.ENEMY
	twice.percent_per_level = 0
	sim.add_status(foe, BattleUnit.Status.BURN, 40)
	twice.apply(sim, sim.commander, 0, foe)
	t.check(foe.get_status(BattleUnit.Status.BURN) == BattleUnit.BURN_DOUBLE_CAP, "doubling stops at the cap")
	sim.add_status(foe, BattleUnit.Status.BURN, 20)
	twice.apply(sim, sim.commander, 0, foe)
	t.check(foe.get_status(BattleUnit.Status.BURN) == BattleUnit.BURN_DOUBLE_CAP + 20, "other Burn has no cap, nothing is lowered")
	t.check(twice.describe(0) == "Double the Burn on the enemy (at most 50)", "text: " + twice.describe(0))


func _test_texts() -> void:
	t.check(_status(BattleUnit.Status.POISON, Effect.Target.ENEMY, 3).describe(0) == "Poison an enemy for 3 turns", "one enemy")
	var cloud := _status(BattleUnit.Status.POISON, Effect.Target.ALL_ENEMIES, 2)
	t.check(cloud.describe(0) == "Poison all enemies for 2 turns", "all: " + cloud.describe(0))
	t.check(cloud.describe_in(0, true) == "Poison enemies in the circle for 2 turns", "circle: " + cloud.describe_in(0, true))


func _test_relics_and_deaths() -> void:
	var sim := _fight()
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	sim.add_status(foe, BattleUnit.Status.POISON, 1)
	sim.lose_hp(foe, 100000, "Test")
	t.check(sim.counts.dark_kills == 1, "dying Poisoned counts for Soul Rush")
