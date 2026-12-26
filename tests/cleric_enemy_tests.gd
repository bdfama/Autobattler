extends RefCounted
## Enemies that heal and cleanse their own side (HealEffect.grows, EnemyPlans.ability_text).
## Part of tests/run_tests.gd. The units are made here.

var t ## The test run: check(), lib, _hero().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Cleric enemies")
	_test_grown_heal()
	_test_grown_shield()
	_test_unchanged()
	_test_texts()
	_test_cleanse()


func _test_grown_heal() -> void:
	var heal := _heal(14, Effect.Target.WEAKEST_ALLY, true)
	heal.low_bonus = 3
	var sim := _sim([heal])
	var caster := _foe(sim, 0)
	var hurt := _foe(sim, 1)
	var growth := float(caster.max_hp) / caster.data.max_hp
	t.check(growth > 1.5, "the enemy has grown: %.2f" % growth)
	hurt.hp = 1
	sim.cast_all(caster)
	var expected := roundi(14 * growth) + roundi(3 * growth)
	t.check(hurt.hp - 1 == expected, "a grown heal lands as %d: %d" % [expected, hurt.hp - 1])
	var text := EnemyPlans.ability_text(caster)
	t.check(text.contains("Heal %d " % roundi(14 * growth)) and text.contains("+%d below" % roundi(3 * growth)),
		"the plan shows what lands: " + text)
	t.check(heal.amount == 14.0 and heal.low_bonus == 3, "showing the text leaves the content alone")


func _test_grown_shield() -> void:
	var shield := ShieldEffect.new()
	shield.amount = 8
	shield.per_level = 0
	shield.grows = true
	shield.target = Effect.Target.ALL_ALLIES
	var sim := _sim([shield])
	var caster := _foe(sim, 0)
	sim.cast_all(caster)
	var expected := roundi(8.0 * caster.max_hp / caster.data.max_hp)
	t.check(expected > 8 and _foe(sim, 1).shield == expected, "a grown Shield is %d: %d" % [expected, _foe(sim, 1).shield])
	t.check(EnemyPlans.ability_text(caster).contains("%d Shield" % expected), "the plan shows it")


func _test_unchanged() -> void:
	var sim := _sim([_heal(14, Effect.Target.WEAKEST_ALLY, false)])
	var hurt := _foe(sim, 1)
	hurt.hp = 1
	sim.cast_all(_foe(sim, 0))
	t.check(hurt.hp == 15, "a heal that does not grow stays 14: %d" % (hurt.hp - 1))
	t.check(EnemyPlans.ability_text(_foe(sim, 0)).contains("Heal 14 "), "its text stays 14")
	var hero := sim.units[0]
	hero.max_hp = hero.data.max_hp * 3
	hero.hp = 1
	_heal(14, Effect.Target.SELF, true).apply(sim, hero, 0)
	t.check(hero.hp == 15, "a hero's heal never grows: %d" % (hero.hp - 1))


func _test_texts() -> void:
	var shield := ShieldEffect.new()
	shield.target = Effect.Target.ALL_ALLIES
	var cleanse := CleanseEffect.new()
	cleanse.count = 1
	cleanse.target = Effect.Target.WEAKEST_ALLY
	var strongest := DamageEffect.new()
	strongest.target = Effect.Target.STRONGEST_ENEMY
	var buff := _heal(5, Effect.Target.STRONGEST_ALLY, false)
	var sim := _sim([_heal(6, Effect.Target.ALL_ALLIES, true), _heal(9, Effect.Target.WEAKEST_ALLY, false),
		shield, cleanse, strongest, buff])
	var text := EnemyPlans.ability_text(_foe(sim, 0))
	t.check(text.contains("to all monsters") and not text.contains(HealRules.and_you()), "heal for all is for monsters only: " + text)
	t.check(text.contains("to the weakest monster") and text.contains("from the weakest monster"), "its weakest is a monster: " + text)
	t.check(text.contains("to the strongest monster") and text.contains("to your strongest hero"), "strongest, each side once: " + text)


func _test_cleanse() -> void:
	var cleanse := CleanseEffect.new()
	cleanse.only = [BattleUnit.Status.BURN, BattleUnit.Status.POISON] as Array[int]
	cleanse.target = Effect.Target.ALL_ALLIES
	var sim := _sim([cleanse])
	for i in [1, 2]:
		for status: BattleUnit.Status in [BattleUnit.Status.BURN, BattleUnit.Status.POISON, BattleUnit.Status.WEAK]:
			_foe(sim, i).change_status(status, 2)
	sim.cast_all(_foe(sim, 0))
	for i in [1, 2]:
		var foe := _foe(sim, i)
		t.check(foe.get_status(BattleUnit.Status.BURN) == 0 and foe.get_status(BattleUnit.Status.POISON) == 0,
			"Burn and Poison are gone")
		t.check(foe.get_status(BattleUnit.Status.WEAK) == 2, "Weak stays")
	var text := EnemyPlans.ability_text(_foe(sim, 0))
	t.check(text == "Remove Burn and Poison from all monsters.", "cleanse text: " + text)


func _heal(amount: float, target: Effect.Target, grows: bool) -> HealEffect:
	var heal := HealEffect.new()
	heal.amount = amount
	heal.per_level = 0.0
	heal.target = target
	heal.grows = grows
	return heal


## A started fight with one hero against a caster with `effects` and two others, with grown HP.
func _sim(effects: Array) -> BattleSim:
	var encounter := EncounterData.new()
	for i in 3:
		var data := UnitData.new()
		data.id = StringName("test_foe_%d" % i)
		data.max_hp = 100
		if i == 0:
			data.ability_mana = 90
			data.ability_effects.assign(effects)
		var slot := EncounterSlot.new()
		slot.unit = data
		slot.cell = Vector2i(2 + i, 1)
		encounter.enemies.append(slot)
	var sim := BattleSim.new(t.lib.rules, 100, 100, [t._hero("mosswarden", Vector2i(3, 5))], encounter, 10, [], 1, 1, null, {}, null, 2.0)
	sim.start()
	return sim


func _foe(sim: BattleSim, index: int) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[index]
