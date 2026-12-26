extends RefCounted
## Shield, David under protecting area cards and the bench passives, in a fight.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_shield()
	_test_covers_you()
	_test_world_growth()
	_test_bench()
	_test_cleric()
	_test_feedback_loop()
	_test_bench_numbers()


func _sim(ids: Array) -> BattleSim:
	var heroes: Array = []
	for i in ids.size():
		heroes.append({"card": CardInstance.new(t.card(ids[i])), "cell": Vector2i(i + 1, 6)})
	return BattleSim.new(t.lib.rules, 200, 200, heroes, t.lib.encounters[&"slimes"], 1, [], 1)


func _foe(sim: BattleSim) -> BattleUnit:
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	foe.crit_chance = 0
	return foe


func _spell(effects: Array) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_ward"
	data.kind = CardData.Kind.SPELL
	data.cost = 0
	data.effects.assign(effects)
	return CardInstance.new(data)


func _test_shield() -> void:
	var sim := _sim(["tide_guardian"])
	sim.start()
	var foe := _foe(sim)
	var you := sim.commander
	ShieldRules.give(sim, you, 1000)
	you.change_status(BattleUnit.Status.THORNS, 3)
	var hp := you.hp
	var foe_hp := foe.hp
	sim.deal_damage(foe, you, 10.0, true)
	t.check(you.hp == hp and you.shield < 1000, "Shield takes a normal attack")
	t.check(foe.hp < foe_hp, "your Thorns fire when the Shield takes the hit")
	var left := you.shield
	sim.deal_damage(foe, you, 40.0, false)
	t.check(you.shield == left and you.hp < hp, "a skill goes past the Shield")
	you.shield = 1
	hp = you.hp
	sim.deal_damage(foe, you, 80.0, true)
	t.check(you.shield == 0 and you.hp < hp, "the rest of a hit goes through")
	ShieldRules.give(sim, you, 5)
	sim.run_turn()
	t.check(sim.finished or you.shield == 0, "Shield is gone at your next turn")


func _test_world_growth() -> void:
	var sim := _sim(["tide_guardian"])
	sim.card_power = 3.0
	sim.start()
	var foe := _foe(sim)
	var you := sim.commander
	t.check(WorldGrowth.dot(sim, foe, 4) == 12 and WorldGrowth.dot(sim, you, 4) == 4, "only damage on enemies grows")
	foe.max_hp = 1000
	foe.hp = 1000
	you.change_status(BattleUnit.Status.THORNS, 5)
	ShieldRules.give(sim, you, 1000)
	var plain := foe.hp
	sim.card_power = 1.0
	sim.deal_damage(foe, you, 10.0, true)
	plain -= foe.hp
	var grown := foe.hp
	sim.card_power = 3.0
	sim.deal_damage(foe, you, 10.0, true)
	grown -= foe.hp
	t.check(plain > 0 and grown == plain * 3, "Thorns grow with the world: %d, %d" % [plain, grown])
	you.shield = 0
	var shield := ShieldEffect.new()
	t.check(sim.play_spell(_spell([shield])) and you.shield == 24, "card Shield grows with the world: %d" % you.shield)


func _test_covers_you() -> void:
	var shield := ShieldEffect.new()
	shield.target = Effect.Target.ALL_ALLIES
	var block := BlockEffect.new()
	block.target = Effect.Target.ALL_ALLIES
	var strength := ApplyStatusEffect.new()
	strength.target = Effect.Target.ALL_ALLIES
	strength.status = BattleUnit.Status.STRENGTH
	var sim := _sim(["tide_guardian"])
	sim.start()
	t.check(sim.play_spell(_spell([shield, block, strength])), "the ward can be played")
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	t.check(sim.commander.shield == PlayerHp.to_points(8) and hero.shield == 8 and sim.commander.block == 1, "area Shield and Block cover David")
	t.check(sim.commander.get_status(BattleUnit.Status.STRENGTH) == 0, "other buffs for heroes do not")
	t.check(shield.describe(0) == "Give 8 Shield to all heroes", "Shield text: %s" % shield.describe(0))


func _test_bench() -> void:
	var sim := _sim(["tide_guardian"])
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	var base := [hero.max_hp, hero.hp, hero.skill_armor, hero.attack, hero.crit_chance, hero.skill_magic]
	var card := CardInstance.new(t.card("tide_guardian"), 2)
	var unit_class: int = card.data.unit.unit_class
	var bench: Array[CardInstance] = [card, CardInstance.new(t.card("tide_guardian"))]
	sim.set_bench(bench)
	sim.set_bench(bench)
	t.check(sim.bench_rules.totals == {unit_class: BenchRules.VALUES[unit_class] * 3.0}, "levels and same class stack: %s"
		% [sim.bench_rules.totals])
	t.check(BenchRules.describe(card) != "", "a passive has a text")
	var both := CardInstance.new(t.card("tide_guardian"))
	sim.set_bench([both] as Array[CardInstance])
	sim.set_bench([] as Array[CardInstance])
	t.check([hero.max_hp, hero.hp, hero.skill_armor, hero.attack, hero.crit_chance, hero.skill_magic] == base,
		"an empty bench gives everything back")
	sim.start()
	sim.run_turn()
	sim.set_bench(bench)
	t.check(sim.bench_rules.totals.is_empty(), "no swapping after the first End turn")


func _test_cleric() -> void:
	var cleric: CardInstance = null
	for data: CardData in t.lib.cards.values():
		if data.kind == CardData.Kind.HERO and data.unit != null and data.unit.unit_class == UnitData.UnitClass.CLERIC:
			cleric = CardInstance.new(data)
			break
	t.check(cleric != null, "there is a cleric")
	if cleric == null:
		return
	var sim := _sim(["tide_guardian"])
	sim.set_bench([cleric] as Array[CardInstance])
	sim.start()
	sim.commander.hp = 20
	sim.bench_rules.on_turn_end(sim)
	t.check(sim.commander.hp == 27, "the Cleric heals the weakest, David included: %d" % sim.commander.hp)


func _test_feedback_loop() -> void:
	var sim := _sim(["tide_guardian"])
	sim.start()
	var card := CardInstance.new(t.card("feedback_loop"))
	t.check(card.data.build_description(1).contains("goes off twice"), "Feedback Loop says what it does")
	t.check(sim.play_spell(card) and sim.skill_rules.is_echo_armed(), "Feedback Loop arms the next card")


## One benched hero of each class: the flat number times its level, taken back exactly.
func _test_bench_numbers() -> void:
	var sim := _sim(["tide_guardian"])
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	for data: CardData in t.lib.cards.values():
		if data.kind != CardData.Kind.HERO or data.unit == null or data.is_totem() \
				or data.unit.unit_class != UnitData.UnitClass.RANGER:
			continue
		var attack := hero.attack
		sim.set_bench([CardInstance.new(data, 2)] as Array[CardInstance])
		t.check(hero.attack == attack + 6, "a level 2 Ranger: +6 ATTACK, got %d" % (hero.attack - attack))
		t.check(BenchRules.describe(CardInstance.new(data, 2)) == "All heroes +6 ATTACK",
			"its text: %s" % BenchRules.describe(CardInstance.new(data, 2)))
		sim.set_bench([] as Array[CardInstance])
		t.check(hero.attack == attack, "and it is taken back")
		return
	t.check(false, "there is a ranger")
