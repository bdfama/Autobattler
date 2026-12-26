extends RefCounted
## The Slow and Blind build (2 cards, 4 relics) and 5 recipes with their healing. Part of
## tests/run_tests.gd.

const HIGH := 100000
const RELICS := ["avalanche", "frozen_assets", "sticky_fingers", "wellspring"]
const RECIPES := ["deep_grove", "midnight", "high_noon", "storm_king", "twilight"]
const SLOW := BattleUnit.Status.SLOW
const BLIND := BattleUnit.Status.BLIND
const REGEN := BattleUnit.Status.REGEN

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_data()
	_test_cards()
	_test_avalanche()
	_test_frozen_assets()
	_test_sticky_fingers()
	_test_wellspring()
	_test_recipes()
	_test_heal_share()


func _fight(ids: Array = [], heroes: int = 1) -> BattleSim:
	var relics: Array[RelicData] = []
	for id: String in ids:
		relics.append(t.lib.relics[StringName(id)])
	var team: Array = []
	var cells := [Vector2i(3, 7), Vector2i(2, 7)]
	for i in heroes:
		team.append({"card": CardInstance.new(t.card("cryo_frame"), 2), "cell": cells[i]})
	var sim := BattleSim.new(t.lib.rules, HIGH, HIGH, team, t.lib.encounters[&"imp_legion"], 3, relics, 5, 1)
	for unit in sim.units:
		unit.stun_ticks = HIGH
		unit.max_mana = 0
		unit.max_hp = HIGH
		unit.hp = HIGH
		unit.hp_regen = 0.0
		if unit.team == BattleSim.Team.ENEMY:
			t._clear_defenses(unit)
	sim.start()
	for unit in sim.units:
		unit.block = 0
		unit.shield = 0
	sim.take_events()
	return sim


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _hero(sim: BattleSim) -> BattleUnit:
	return sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER and not u.summoned)[0]


func _hit(sim: BattleSim, foe: BattleUnit, amount: float) -> void:
	sim.isolated_hit(sim.commander, foe, amount, CardData.Element.NEUTRAL, false,
		FightSources.source(&"spell", &"test", "Test", sim.commander), true, false)


func _test_data() -> void:
	for id in ["cold_snap", "glacier_spike"]:
		var data: CardData = t.card(id)
		t.check(data != null and data.rarity == CardData.Rarity.RARE and data.for_class == &"warrior"
			and data.element == CardData.Element.WATER and not data.build_description(1).contains("{"), "%s: data" % id)
	t.check(t.card("cold_snap").build_description(1).contains("Double on Slowed enemies"), "Cold Snap text")
	t.check(t.card("glacier_spike").build_description(1).contains("+10 for each Slowed enemy"),
		"Glacier Spike text: %s" % t.card("glacier_spike").build_description(1))
	for id in RELICS:
		var relic: RelicData = t.lib.relics.get(StringName(id))
		t.check(relic != null and relic.art != null and not relic.build_description().contains("{")
			and relic.effects[0].rule == StringName(id), "%s: data" % id)


func _test_cards() -> void:
	var sim := _fight()
	var foes := _foes(sim)
	var spike := t.card("glacier_spike").effects[0] as CountDamageEffect
	t.check(spike.live_amount(sim, 0) == roundi(20 * sim.card_power), "Glacier Spike without Slow")
	sim.add_status(foes[0], SLOW, 1)
	sim.add_status(foes[1], SLOW, 1)
	t.check(spike.live_amount(sim, 0) == roundi(40 * sim.card_power), "Glacier Spike, 2 Slowed")
	var snap := t.card("cold_snap").effects[0] as DamageEffect
	t.check(snap.amount_against(sim, foes[0], 0) == 60.0 and snap.amount_against(sim, foes[2], 0) == 30.0,
		"Cold Snap doubles on Slowed")


func _test_avalanche() -> void:
	var sim := _fight(["avalanche"])
	var foes := _foes(sim)
	for i in 3:
		sim.add_status(foes[i], SLOW, 2)
	foes[0].hp = 1
	foes[1].hp = 10
	var third := foes[2].hp
	var other := foes[3].hp
	_hit(sim, foes[0], 5.0)
	t.check(foes[2].hp == third, "Avalanche waits for the death handling to end")
	sim.run_turn()
	t.check(not foes[1].is_alive() and third - foes[2].hp == 30, "a death by Avalanche sets it off again: %d" % (third - foes[2].hp))
	t.check(foes[3].hp == other, "not Slowed, not hit")

	sim = _fight(["avalanche"])
	foes = _foes(sim)
	sim.add_status(foes[0], SLOW, 1)
	sim.add_status(foes[1], SLOW, 1)
	foes[0].hp = 1
	var before := foes[1].hp
	sim.play_spell(CardInstance.new(t.card("glacier_spike")), foes[0])
	t.check(before - foes[1].hp >= 15, "Avalanche after a card, with its Mult: %d" % (before - foes[1].hp))


func _test_frozen_assets() -> void:
	var sim := _fight(["frozen_assets"])
	var foes := _foes(sim)
	_hit_to_death(sim, foes[0])
	t.check(sim.gold_rules.earned() == 0, "no Slow, no gold")
	sim.add_status(foes[1], SLOW, 1)
	_hit_to_death(sim, foes[1])
	t.check(sim.gold_rules.earned() == 3, "3 gold for a Slowed death")
	foes[2].summoned = true
	sim.add_status(foes[2], SLOW, 1)
	_hit_to_death(sim, foes[2])
	t.check(sim.gold_rules.earned() == 3, "a summoned enemy pays nothing")
	for i in range(3, foes.size()):
		sim.add_status(foes[i], SLOW, 1)
		_hit_to_death(sim, foes[i])
	t.check(sim.gold_rules.earned() == mini(3 * (foes.size() - 2), 15), "up to 15: %d" % sim.gold_rules.earned())


func _hit_to_death(sim: BattleSim, foe: BattleUnit) -> void:
	foe.hp = 1
	_hit(sim, foe, 5.0)


func _test_sticky_fingers() -> void:
	var sim := _fight(["sticky_fingers"])
	var foe := _foes(sim)[0]
	_hit(sim, foe, 5.0)
	t.check(sim.gold_rules.earned() == 0, "not Blinded, nothing stolen")
	sim.add_status(foe, BLIND, 1)
	sim.lose_hp(foe, 5, "Burn")
	t.check(sim.gold_rules.earned() == 0, "Burn steals nothing")
	_hit(sim, foe, 5.0)
	t.check(sim.gold_rules.earned() == 1, "a hit steals 1 gold")
	for i in 30:
		_hit(sim, foe, 5.0)
	t.check(sim.gold_rules.earned() == 15, "up to 15 gold")
	var state := sim.rng.state
	_hit(sim, foe, 5.0)
	t.check(sim.rng.state == state, "after the cap nothing is rolled")
	var items := 0
	for i in 40:
		sim = _fight(["sticky_fingers"])
		sim.rng.seed = i
		foe = _foes(sim)[0]
		sim.add_status(foe, BLIND, 1)
		for hit in 15:
			_hit(sim, foe, 5.0)
		items += sim.counts.stolen_items
	t.check(items > 0 and items < 40, "a steal sometimes takes an item: %d in 600" % items)


func _test_wellspring() -> void:
	var sim := _fight(["wellspring"])
	var hero := _hero(sim)
	var heal := HealEffect.new()
	heal.target = Effect.Target.ALL_ALLIES
	var data := CardData.new()
	data.id = &"test_heal"
	data.kind = CardData.Kind.SPELL
	data.element = CardData.Element.EARTH
	data.effects.assign([heal, heal])
	hero.hp = 100
	sim.play_spell(CardInstance.new(data))
	t.check(hero.get_status(REGEN) == 0, "an Earth card gives no Regen")
	sim = _fight(["wellspring"]) # A fresh one: no pair skill of Earth and Water.
	hero = _hero(sim)
	hero.hp = 100
	data.element = CardData.Element.WATER
	sim.play_spell(CardInstance.new(data))
	t.check(hero.get_status(REGEN) == 3 and sim.commander.get_status(REGEN) == 0, "a Water card: 3 Regen once, heroes only: %d" % hero.get_status(REGEN))
	sim.heal(hero, 5, sim.commander)
	t.check(hero.get_status(REGEN) == 3, "a heal outside a card gives none")


func _brew(sim: BattleSim, id: String) -> RecipeData:
	var recipe: RecipeData = load("res://data/recipes/warrior_%s.tres" % id)
	sim.use_recipes([recipe] as Array[RecipeData])
	var entries: Array[Dictionary] = []
	for element in recipe.order:
		entries.append({"name": "Test", "element": element, "worth": 1, "art": null, "card": null})
	sim.recipes.load_slot(entries)
	t.check(sim.recipes.brew(), "%s brews" % id)
	return recipe


func _test_recipes() -> void:
	for id in RECIPES:
		var recipe: RecipeData = load("res://data/recipes/warrior_%s.tres" % id)
		t.check(recipe.for_class == &"warrior" and recipe.hits_all and recipe.order.size() == 4 and recipe.fx != &"", "%s: data" % id)
	var sim := _fight()
	_brew(sim, "deep_grove")
	t.check(_hero(sim).get_status(REGEN) == 5 and sim.commander.get_status(REGEN) == 5, "Deep Grove: 5 Regen")
	for pair: Array in [["midnight", BattleUnit.Status.SILENCE], ["high_noon", BLIND]]:
		sim = _fight()
		_brew(sim, pair[0])
		t.check(_foes(sim).all(func(u: BattleUnit) -> bool: return u.get_status(pair[1]) == 1), "%s: all enemies" % pair[0])
		sim.run_turn()
		t.check(_foes(sim).all(func(u: BattleUnit) -> bool: return u.get_status(pair[1]) == 0), "%s: 1 turn" % pair[0])
	sim = _fight()
	var speed := _hero(sim).mod_of("speed")
	_brew(sim, "storm_king")
	t.check(is_equal_approx(_hero(sim).mod_of("speed"), speed + 1.0), "Storm King: +1 APT")
	sim = _fight()
	_hero(sim).hp = 100
	_brew(sim, "twilight")
	t.check(_hero(sim).hp == 100 + roundi(10 * sim.card_power), "Twilight heals heroes 10: %d" % _hero(sim).hp)


func _test_heal_share() -> void:
	for pair: Array in [["twilight", 0.12], ["storm_king", 0.25]]:
		var sim := _fight([], 0)
		sim.commander.max_hp = 1000
		sim.commander.hp = 100
		var recipe := _brew(sim, pair[0])
		var flat := PlayerHp.to_points(recipe.heal_flat)
		t.check(sim.commander.hp == 100 + roundi(1000 * pair[1]) + flat, "%s heals David: %d" % [pair[0], sim.commander.hp])
	t.check(RecipeRules.heal_line(load("res://data/recipes/warrior_storm_king.tres"), 100) == "Heals {you} 25 HP.", "heal line")
