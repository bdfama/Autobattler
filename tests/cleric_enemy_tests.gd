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
	_test_two_skills()
	_test_strip()
	_test_corrupt_unchanged()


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
	cleanse.only = [BattleUnit.Status.BURN, BattleUnit.Status.POISON] as Array[int] # Poison stays anyway.
	cleanse.target = Effect.Target.ALL_ALLIES
	var sim := _sim([cleanse])
	for i in [1, 2]:
		for status: BattleUnit.Status in [BattleUnit.Status.BURN, BattleUnit.Status.POISON, BattleUnit.Status.WEAK]:
			_foe(sim, i).change_status(status, 2)
	sim.cast_all(_foe(sim, 0))
	for i in [1, 2]:
		var foe := _foe(sim, i)
		t.check(foe.get_status(BattleUnit.Status.BURN) == 0 and foe.get_status(BattleUnit.Status.POISON) > 0,
			"Burn is gone, Poison is never removed")
		t.check(foe.get_status(BattleUnit.Status.WEAK) == 2, "Weak stays")
	var text := EnemyPlans.ability_text(_foe(sim, 0))
	t.check(text == "Remove Burn from all monsters.", "cleanse text: " + text)


func _test_two_skills() -> void:
	var sim := _sim([_heal(6, Effect.Target.ALL_ALLIES, false)], [_strip()])
	var caster := _foe(sim, 0)
	var first := EnemyPlans.ability_text(caster)
	var second := EnemyPlans.other_ability_text(caster)
	t.check(first.begins_with("Heal 6") and second == "Remove all buffs, Block and Shield from all your heroes%s." % HealRules.and_you(),
		"both texts: %s / %s" % [first, second])
	t.check(EnemyPlans.other_ability_text(_foe(sim, 1)) == "", "no second skill, no text")
	for expected: Array in [["First", first], ["Second", second], ["First", first]]:
		caster.mana = caster.max_mana
		var skill: Dictionary = EnemyPlans.of(sim, caster)["skills"][0]
		t.check(skill["name"] == expected[0] and skill["text"] == expected[1], "the plan announces %s: %s" % [expected[0], skill["name"]])
		sim._events.clear()
		sim.cast_all(caster)
		var cast := sim._events.filter(func(e: Dictionary) -> bool: return e["type"] == "ability")
		t.check(cast.size() == 1 and cast[0]["name"] == expected[0], "it casts %s" % expected[0])
	# A stunned turn casts nothing, so the same skill stays next.
	var next := caster.ability_name
	caster.mana = caster.max_mana
	caster.stun_ticks = sim.turn_ticks() * 2
	sim.end_turn()
	while not sim.planning and not sim.finished:
		sim.step()
	t.check(caster.ability_name == next, "a skipped cast does not swap: " + caster.ability_name)


func _test_strip() -> void:
	var sim := _sim([_strip()])
	var caster := _foe(sim, 0)
	var hero := sim.units[0]
	var attack := hero.attack
	hero.own_statuses = {BattleUnit.Status.THORNS: 2}
	hero.change_status(BattleUnit.Status.THORNS, 2)
	hero.strength = 1
	SkillCasting.add_buff(sim, hero, HeroSkill.Buff.THORNS, 3)
	SkillCasting.add_buff(sim, hero, HeroSkill.Buff.STRENGTH, 4)
	sim.add_mod(hero, "gear:test", {"strength": 2.0}, 0.0)
	sim.add_mod(hero, "test:good", {"strength": 5.0}, 0.0)
	sim.add_mod(hero, "test:bad", {"strength": -1.0}, 0.0)
	for unit: BattleUnit in [hero, sim.commander]:
		unit.change_status(BattleUnit.Status.REGEN, 2)
		unit.change_status(BattleUnit.Status.STRENGTH, 2)
		unit.change_status(BattleUnit.Status.BURN, 2)
		unit.block = 2
		unit.shield = 9
	sim.commander.change_status(BattleUnit.Status.THORNS, 2)
	caster.mana = caster.max_mana
	var plans := EnemyPlans.all(sim)
	var rows: Array = plans[caster.id]["skills"][0]["targets"]
	t.check(rows.size() == 2 and rows.all(func(r: Dictionary) -> bool: return not r["stopped"] and r["unblockable"]),
		"the plan reaches hero and You, Block does not stop it")
	t.check(EnemyPlans.on_you(plans, sim)["shield"] == 0, "the plan counts your Shield as gone")
	t.check(hero.block == 2 and sim.commander.shield == 9, "planning changes nothing")
	sim.cast_all(caster)
	for unit: BattleUnit in [hero, sim.commander]:
		t.check(unit.block == 0 and unit.shield == 0 and unit.get_status(BattleUnit.Status.REGEN) == 0
			and unit.get_status(BattleUnit.Status.STRENGTH) == 0, "%s: buffs are gone" % unit.display_name)
		t.check(unit.get_status(BattleUnit.Status.BURN) == 2 and unit.get_status(BattleUnit.Status.WEAK) == 0,
			"%s: debuffs stay, no Weak" % unit.display_name)
	t.check(hero.get_status(BattleUnit.Status.THORNS) == 2 and sim.commander.get_status(BattleUnit.Status.THORNS) == 0,
		"only gear Thorns stay: %d" % hero.get_status(BattleUnit.Status.THORNS))
	# Own Strength 1, gear +2, debuff -1.
	t.check(hero.strength == 2 and hero.attack == attack and hero.buffs.is_empty(), "gear and hero stats stay: %d" % hero.strength)


func _test_corrupt_unchanged() -> void:
	var effect := CorruptEffect.new()
	effect.target = Effect.Target.ALL_ENEMIES
	t.check(effect.describe(0) == "Remove buffs and Block from all enemies, Weak for %s per kind" % GameRules.duration_text(1),
		"card text as before: " + effect.describe(0))
	var sim := _sim([effect])
	var hero := sim.units[0]
	hero.block = 1
	sim.commander.block = 1
	sim.cast_all(_foe(sim, 0))
	t.check(hero.block == 0 and hero.get_status(BattleUnit.Status.WEAK) == 1 and sim.commander.block == 1, "as before: Weak, You stay out")


func _strip() -> CorruptEffect:
	var strip := CorruptEffect.new()
	strip.target = Effect.Target.ALL_ENEMIES
	strip.weak_turns = 0
	strip.and_you = true
	return strip


func _heal(amount: float, target: Effect.Target, grows: bool) -> HealEffect:
	var heal := HealEffect.new()
	heal.amount = amount
	heal.per_level = 0.0
	heal.target = target
	heal.grows = grows
	return heal


## A started fight with one hero against a caster with `effects` and two others, with grown HP.
func _sim(effects: Array, second: Array = []) -> BattleSim:
	var encounter := EncounterData.new()
	for i in 3:
		var data := UnitData.new()
		data.id = StringName("test_foe_%d" % i)
		data.max_hp = 100
		if i == 0:
			data.ability_mana = 90
			data.ability_effects.assign(effects)
			data.ability_name = "First"
			data.second_ability_name = "Second"
			data.second_ability_effects.assign(second)
		var slot := EncounterSlot.new()
		slot.unit = data
		slot.cell = Vector2i(2 + i, 1)
		encounter.enemies.append(slot)
	var sim := BattleSim.new(t.lib.rules, 100, 100, [t._hero("mosswarden", Vector2i(3, 5))], encounter, 10, [], 1, 1, null, {}, null, 2.0)
	sim.start()
	return sim


func _foe(sim: BattleSim, index: int) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[index]
