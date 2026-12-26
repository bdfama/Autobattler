extends RefCounted
## Gold earned in fights (GoldRules): bounty, plunder, recipes, cards. Part of tests/run_tests.gd.

var t ## The test run: check(), card(), lib and its sim helpers.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_bounty()
	_test_plunder()
	_test_merged_and_summoned()
	_test_cards()
	_test_recipes()
	_test_same_fight()


func _fight(heroes: Array, encounter_id: String = "slimes", seed_value: int = 1) -> BattleSim:
	var sim: BattleSim = t._sim(heroes, encounter_id, seed_value)
	for unit in sim.units:
		t._clear_defenses(unit)
		unit.crit_chance = 0
	return sim


func _units(sim: BattleSim, team: BattleSim.Team) -> Array[BattleUnit]:
	return sim.units.filter(func(u: BattleUnit) -> bool: return u.team == team)


func _id_of_class(unit_class: UnitData.UnitClass) -> String:
	for id: StringName in t.lib.cards:
		var data: CardData = t.lib.cards[id]
		if data.unit != null and data.unit.unit_class == unit_class and data.unit.hero_class != null and not data.shelved:
			return String(id)
	return ""


func _kill(sim: BattleSim, source: BattleUnit, foe: BattleUnit) -> void:
	sim.lose_hp(foe, 10000000, "Burn", source)


func _test_bounty() -> void:
	var assassin := _id_of_class(UnitData.UnitClass.ASSASSIN)
	var sim := _fight([t._hero(assassin, Vector2i(2, 8), 3)])
	var hero := _units(sim, BattleSim.Team.PLAYER)[0]
	var foes := _units(sim, BattleSim.Team.ENEMY)
	_kill(sim, hero, foes[0])
	t.check(sim.gold_earned() == 9, "bounty of a level 3 assassin is 9 (%d)" % sim.gold_earned())
	foes[1].is_boss = true
	_kill(sim, hero, foes[1])
	t.check(sim.gold_earned() == 36, "a boss pays three times (%d)" % sim.gold_earned())
	_kill(sim, sim.commander, foes[2])
	t.check(sim.gold_earned() == 36, "a kill by You pays no bounty")
	for i in range(3, foes.size()):
		_kill(sim, hero, foes[i])
	t.check(sim.finished and sim.gold_earned() == 36 + 9 * (foes.size() - 3), "the last kill of a fight pays")
	var rows := sim.gold_rows()
	t.check(rows.size() == 1 and rows[0]["kind"] == &"kill" and rows[0]["unit"] == hero.id
			and rows[0]["amount"] == sim.gold_earned(), "bounty is one summed row")
	t.check(sim.unlock_facts()["gold"] == sim.gold_earned(), "the facts of a fight hold its gold")
	var data: HeroClassData = t.lib.hero_classes[&"assassin"]
	t.check(data.gold_text(1) == "Bounty: each kill pays 5 gold.", "bounty text")


func _test_plunder() -> void:
	var ranger := _id_of_class(UnitData.UnitClass.RANGER)
	var sim := _fight([t._hero(ranger, Vector2i(2, 9), 2)])
	var hero := _units(sim, BattleSim.Team.PLAYER)[0]
	var foe := _units(sim, BattleSim.Team.ENEMY)[0]
	foe.max_hp = 100000000
	foe.hp = foe.max_hp
	for i in 4:
		sim._attack(hero, foe)
	t.check(sim.gold_earned() == 0, "nothing before the 5th attack")
	sim._attack(hero, foe)
	t.check(sim.gold_earned() == 4, "the 5th attack of a level 2 ranger pays 4 (%d)" % sim.gold_earned())
	for i in 60:
		sim._attack(hero, foe)
	t.check(sim.gold_earned() == 20, "at most 5 payouts per fight (%d)" % sim.gold_earned())
	var data: HeroClassData = t.lib.hero_classes[&"ranger"]
	t.check(data.gold_text(1) == "Plunder: every 5th attack pays 3 gold, at most 5 times per fight.", "plunder text")


func _test_merged_and_summoned() -> void:
	var assassin := _id_of_class(UnitData.UnitClass.ASSASSIN)
	var ranger := _id_of_class(UnitData.UnitClass.RANGER)
	var merged := CardInstance.new(t.card(assassin))
	merged.part = t.card(ranger)
	var sim := _fight([{"card": merged, "cell": Vector2i(2, 8)}])
	var hero := _units(sim, BattleSim.Team.PLAYER)[0]
	var foes := _units(sim, BattleSim.Team.ENEMY)
	foes[0].max_hp = 100000000
	foes[0].hp = foes[0].max_hp
	for i in 5:
		sim._attack(hero, foes[0])
	_kill(sim, hero, foes[1])
	t.check(sim.gold_earned() == 3 + 5, "a merged hero has plunder and bounty (%d)" % sim.gold_earned())
	foes[2].summoned = true
	_kill(sim, hero, foes[2])
	sim.gold_rules.on_died(foes[2], hero)
	hero.summoned = true
	_kill(sim, hero, foes[0])
	t.check(sim.gold_earned() == 8, "summoned units neither pay nor earn (%d)" % sim.gold_earned())


func _spell(amount: int) -> CardInstance:
	var data := CardData.new()
	data.id = &"gold_card"
	data.kind = CardData.Kind.SPELL
	data.element = CardData.Element.FIRE
	var effect := DamageEffect.new()
	effect.amount = amount
	effect.target = Effect.Target.ENEMY
	data.effects.assign([effect])
	data.gold_on_kill = 8
	data.gold_on_kill_per_level = 2
	data.gold_in_recipe = 11
	data.gold_in_recipe_per_level = 3
	return CardInstance.new(data)


func _test_cards() -> void:
	var sim := _fight([t._hero("ember_knight", Vector2i(2, 5))])
	var card := _spell(10000000)
	card.level = 2
	t.check(sim.play_spell(card), "the gold card is played")
	t.check(sim.gold_earned() == 10, "a kill by a level 2 card pays 10 (%d)" % sim.gold_earned())
	_kill(sim, sim.commander, _units(sim, BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.is_alive())[0])
	t.check(sim.gold_earned() == 10, "a damage over time kill after the card pays nothing")
	var data := card.data
	t.check(data.gold_text(2) == "Kill: +10 gold. In a recipe: +14 gold.", "card gold text")
	t.check(data.build_description(2).contains(data.gold_text(2)), "the card shows its gold")
	var merged := CardData.merge_of(data, t.card("fireball"))
	t.check(merged.gold_on_kill == 8 and merged.gold_in_recipe == 11, "a merged spell keeps the higher gold")


func _brew(elements: Array) -> BattleSim:
	var sim := _fight([t._hero("ember_knight", Vector2i(2, 5))])
	for unit in _units(sim, BattleSim.Team.ENEMY):
		unit.max_hp = 100000000
		unit.hp = unit.max_hp
	var recipe := RecipeData.new()
	recipe.id = &"test"
	recipe.order.assign([CardData.Element.DARK, CardData.Element.DARK, CardData.Element.LIGHT, CardData.Element.LIGHT])
	recipe.power = 0.5
	sim.use_recipes([recipe] as Array[RecipeData])
	sim.use_gold(6, 2)
	var entries: Array[Dictionary] = []
	for element: int in elements:
		var card := _spell(1)
		card.data.element = element as CardData.Element
		card.data.gold_in_recipe = 11 if entries.is_empty() else 0
		entries.append({"name": "", "element": element, "worth": 0, "art": null, "card": card})
	sim.recipes.load_slot(entries)
	sim.recipes.brew()
	return sim


func _test_recipes() -> void:
	var dark := CardData.Element.DARK
	var light := CardData.Element.LIGHT
	var whole := _brew([dark, dark, light, light])
	t.check(whole.gold_earned() == 6 + 2 * 4 + 11, "a whole recipe pays class and card (%d)" % whole.gold_earned())
	var mixed := _brew([light, light, dark, dark])
	t.check(mixed.gold_earned() == 6 + 11, "the wrong order still pays the card (%d)" % mixed.gold_earned())
	var half := _brew([dark, dark, dark, dark])
	t.check(half.gold_earned() == 0, "two right elements are no recipe (%d)" % half.gold_earned())
	var miss := _brew([light, light, light, light])
	t.check(miss.gold_earned() == 0, "a miss pays nothing (%d)" % miss.gold_earned())
	var mage: PlayerClassData = load("res://data/classes/mage.tres")
	t.check(mage.recipe_gold == 10 and mage.recipe_gold_per_right == 4, "the Mage's recipe gold")


func _test_same_fight() -> void:
	var results: Array = []
	for on: bool in [true, false]:
		var sim: BattleSim = t._sim([t._hero(_id_of_class(UnitData.UnitClass.ASSASSIN), Vector2i(2, 8), 4),
				t._hero(_id_of_class(UnitData.UnitClass.RANGER), Vector2i(4, 9), 4)], "slimes", 7)
		sim.gold_rules.enabled = on
		for unit in _units(sim, BattleSim.Team.ENEMY):
			unit.max_hp *= 20 # Long enough for plunder.
			unit.hp = unit.max_hp
		var winner := sim.run_to_end()
		results.append([winner, sim.tick, sim.units.map(func(u: BattleUnit) -> int: return u.hp), sim.gold_earned() > 0])
	t.check(results[0].slice(0, 3) == results[1].slice(0, 3), "gold changes nothing in a fight")
	t.check(results[0][3] and not results[1][3], "the fight with gold on earned some")
