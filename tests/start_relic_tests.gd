extends RefCounted
## The strong relics a run starts with (RelicData.start_choice). Part of tests/run_tests.gd.

const HIGH_HP := 100000
const START: Array[String] = ["phoenix_feather", "tidal_pearl", "verdant_crown", "storm_conductor", "eclipse_battery",
	"path_of_light", "endless_fuse", "wild_deck", "weightless_deck", "echoing_hourglass", "blood_mana_inverter",
	"lonely_wolf_chip", "zero_mana_juggernaut"]

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_data()
	_test_fights()
	_test_phoenix()
	_test_tide()
	_test_crown()
	_test_conductor()
	_test_storm()
	_test_endless_fuse()
	_test_wild()
	_test_weightless()
	_test_heroes()


func _relics(ids: Array) -> Array[RelicData]:
	var relics: Array[RelicData] = []
	for id: String in ids:
		relics.append(t.lib.relics[StringName(id)])
	return relics


## Enemies that survive everything, far from the heroes' first strike.
func _fight(relic: Array, heroes: Array = [], seed_value := 3) -> BattleSim:
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, heroes, t.lib.encounters[&"imp_legion"], 3, _relics(relic), seed_value)
	for foe in _foes(sim):
		t._clear_defenses(foe)
		foe.max_hp = HIGH_HP
		foe.hp = HIGH_HP
	sim.start()
	return sim


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _burning(sim: BattleSim) -> Array:
	return _foes(sim).filter(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.BURN) > 0)


## A card of the element, without a find that could change its numbers.
func _card(element: int, detonate := false) -> CardInstance:
	var ids := {CardData.Element.FIRE: "fireball", CardData.Element.WATER: "water_strike", CardData.Element.EARTH: "earth_strike",
		CardData.Element.DARK: "dark_strike", CardData.Element.LIGHT: "light_strike", CardData.Element.LIGHTNING: "thunder_strike"}
	var data: CardData = t.card(ids[element]).duplicate()
	if detonate:
		data.combo_type = CardData.ComboType.DETONATE
	return CardInstance.new(data)


func _play(sim: BattleSim, card: CardInstance) -> int:
	var before := _total(sim)
	t.check(sim.play_spell(card), "%s is played" % card.data.id)
	return before - _total(sim)


func _total(sim: BattleSim) -> int:
	var total := 0
	for foe in _foes(sim):
		total += foe.hp
	return total


func _test_data() -> void:
	var marked: Array = t.lib.relics.values().filter(func(r: RelicData) -> bool: return r.start_choice)
	t.check(marked.size() == START.size(), "13 start relics: %d" % marked.size())
	for id in START:
		var relic: RelicData = t.lib.relics[StringName(id)]
		t.check(relic.start_choice and relic.art != null and not relic.build_description().contains("{"), "%s: start relic with a text" % id)
	for id: Array in [["phoenix_feather", 3], ["tidal_pearl", 1], ["verdant_crown", 2], ["storm_conductor", 6], ["eclipse_battery", 4], ["path_of_light", 5]]:
		var relic: RelicData = t.lib.relics[StringName(id[0])]
		t.check(relic.element == id[1] and relic.rarity == CardData.Rarity.EPIC
			and relic.effects[0].needs == "element:%d|cards:%d" % [id[1], id[1]], "%s: element and needs" % id[0])


func _test_fights() -> void:
	for id in START:
		var hero := CardInstance.new(t.card("cryo_frame"), 3)
		var sim := BattleSim.new(t.lib.rules, 200, 200, [{"card": hero, "cell": Vector2i(3, 5)}],
			t.lib.encounters[&"slimes"], 1, _relics([id]), 11)
		sim.start()
		var deck: Array[CardInstance] = []
		for element in CardData.ELEMENTS:
			deck.append(_card(element))
		var turns := 0
		while not sim.finished and turns < 40:
			for card in deck:
				sim.play_spell(card)
			sim.run_turn()
			turns += 1
		t.check(sim.finished, "%s: a whole fight" % id)


func _test_phoenix() -> void:
	var sim := _fight(["phoenix_feather"])
	_play(sim, _card(CardData.Element.WATER))
	t.check(_burning(sim).is_empty(), "Phoenix Feather: only Fire")
	var card := _card(CardData.Element.FIRE)
	var before := _total(sim)
	var hit := sim.aim_targets(card, sim.best_aim(card))
	sim.play_spell(card)
	t.check(before > _total(sim) and _burning(sim).size() == hit.size()
		and _burning(sim).all(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.BURN) == 2),
		"Phoenix Feather: 2 Burn on who it hits: %d of %d" % [_burning(sim).size(), hit.size()])
	sim = _fight(["phoenix_feather"])
	var buff := CardData.new()
	buff.id = &"fire_nothing"
	buff.element = CardData.Element.FIRE
	sim.relic_rules.elements.before_card(sim.relic_rules)
	sim.relic_rules.elements.after_card(sim, sim.relic_rules, buff.element)
	t.check(_burning(sim).size() == 1, "Phoenix Feather: a card that hits nobody burns the nearest")


func _test_tide() -> void:
	var sim := _fight(["tidal_pearl"])
	var you := sim.commander
	you.hp = you.max_hp / 2
	var hp := you.hp
	var foe := _foes(sim)[0]
	_play(sim, _card(CardData.Element.WATER))
	t.check(you.hp == hp + roundi(you.max_hp * 0.03), "Tidal Pearl heals 3%%: %d" % (you.hp - hp))
	var factor := sim.relic_rules.damage_factor(sim, you, foe, CardData.Element.WATER, false)
	t.check(is_equal_approx(factor, 1.15), "Tidal Pearl: 15%% more: %s" % factor)
	for i in 20:
		sim.relic_rules.elements.after_card(sim, sim.relic_rules, CardData.Element.WATER)
	t.check(is_equal_approx(sim.relic_rules.damage_factor(sim, you, foe, CardData.Element.WATER, false), 2.5), "at most 150%")
	t.check(is_equal_approx(sim.relic_rules.damage_factor(sim, you, foe, CardData.Element.FIRE, false), 1.0), "only Water")


func _test_crown() -> void:
	var sim := _fight(["verdant_crown"], [{"card": CardInstance.new(t.card("cryo_frame")), "cell": Vector2i(3, 9)}])
	_play(sim, _card(CardData.Element.EARTH))
	t.check(sim.commander.get_status(BattleUnit.Status.THORNS) == 3 and sim.units[0].get_status(BattleUnit.Status.THORNS) == 3,
		"Verdant Crown: 3 Thorns for heroes and You")


func _test_conductor() -> void:
	var sim := _fight(["storm_conductor"])
	sim.mult.wild = true # Keeps the numbers apart from breaks.
	var casts: Array[int] = []
	var gains: Array[float] = []
	for i in 6:
		var card := _card(CardData.Element.LIGHTNING)
		sim.take_events()
		var value := sim.mult.value()
		sim.play_spell(card)
		gains.append(sim.mult.value() - value)
		casts.append(sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "spell").size())
	t.check(casts == ([1, 2, 1, 2, 1, 2] as Array[int]), "Storm Conductor: every 2nd goes off again: %s" % [casts])
	t.check(is_equal_approx(gains[3], gains[2]), "and counts once in the Mult")


func _test_storm() -> void:
	var sim := _fight(["eclipse_battery"])
	var foe := _foes(sim)[0]
	for i in 2:
		_play(sim, _card(CardData.Element.DARK))
	_play(sim, _card(CardData.Element.FIRE))
	var elements := sim.relic_rules.elements
	t.check(elements.dark_cards == 2 and elements.storm_damage(sim, sim.relic_rules) == 12, "the storm grows with Dark cards")
	sim.card_power = 3.0
	t.check(elements.storm_damage(sim, sim.relic_rules) == 36, "and with the world")
	var hp := _foes(sim).map(func(u: BattleUnit) -> int: return u.hp)
	sim.run_turn()
	var after := _foes(sim).map(func(u: BattleUnit) -> int: return u.hp)
	t.check(range(hp.size()).all(func(i: int) -> bool: return after[i] < hp[i]), "it hits every enemy: %s %s" % [hp, after])
	t.check(foe.hp < HIGH_HP, "with damage")


func _test_endless_fuse() -> void:
	var sim := _fight(["endless_fuse"])
	_play(sim, _card(CardData.Element.FIRE))
	_play(sim, _card(CardData.Element.FIRE))
	var value := sim.mult.value()
	var you := sim.commander
	var card := _card(CardData.Element.FIRE, true)
	t.check(is_equal_approx(sim.outlook(card)["after"], value) and sim.outlook(card)["gain"] == 0.0, "the preview keeps the Mult")
	var hp := you.hp
	_play(sim, card)
	t.check(value > 1.0 and is_equal_approx(sim.mult.value(), value), "Endless Fuse: the Mult stays")
	t.check(you.hp == hp - roundi(you.max_hp * 0.06), "for 6%% of max HP: %d" % (hp - you.hp))
	you.hp = 2
	_play(sim, _card(CardData.Element.FIRE, true))
	_play(sim, _card(CardData.Element.FIRE, true))
	t.check(you.hp == 1 and not sim.finished, "never the last HP")
	sim.mult.end_brew()
	t.check(sim.mult.value() == 1.0, "a recipe still ends the combo")


func _test_wild() -> void:
	var sim := _fight(["wild_deck"])
	_play(sim, _card(CardData.Element.FIRE))
	var card := _card(CardData.Element.EARTH)
	t.check(not sim.outlook(card)["breaks"] and sim.outlook(card)["gain"] > 0.0, "Wild Deck: the preview does not break")
	var value := sim.mult.value()
	_play(sim, card)
	t.check(sim.mult.value() > value and sim.mult.broken_combos == 0, "a wrong element fits")
	var plain := _fight([])
	var lost := _play(plain, _card(CardData.Element.FIRE))
	var less := _play(_fight(["wild_deck"]), _card(CardData.Element.FIRE))
	t.check(less < lost and less >= int(lost * 0.8), "15%% less damage: %d of %d" % [less, lost])


func _test_weightless() -> void:
	var sim := _fight(["weightless_deck"])
	var cards: Array[CardInstance] = []
	for element in CardData.ELEMENTS:
		cards.append(_card(element))
	var deck := FightDeck.new(t.lib.rules, cards, -1, 1, sim.rng)
	deck.bind(sim)
	t.check(deck.hand_size == 1 and deck.hand.size() >= 1, "the hand is never below 1")
	t.check(sim.extra_cost(deck.hand[0]) == -deck.hand[0].get_cost() and deck.cost_of(deck.hand[0]) == 0, "Weightless Deck: free")
	deck.energy = 0
	t.check(deck.pay(deck.hand[0]), "and it can be paid without energy")
	var draw := 0
	for effect in t.lib.relics[&"weightless_deck"].effects:
		draw += effect.draw_bonus()
	t.check(draw == -1, "1 card less")


## The relics that change heroes, with heroes that have CARDs and SKILLs of their own.
func _test_heroes() -> void:
	var make := func(relic: String) -> BattleSim:
		var hero := CardInstance.new(t.card("pyroclast"), 3)
		hero.perks.append(t.lib.perks[&"skill_comet"])
		return _fight([relic], [{"card": hero, "cell": Vector2i(3, 5)}])
	var sim: BattleSim = make.call("zero_mana_juggernaut")
	t.check(sim.units[0].kit and sim.units[0].hero_skills.is_empty() and sim.units[0].max_mana == 0, "Juggernaut: no SKILLs")
	t.check(not sim.units[0].card.hero_moves().is_empty(), "but CARDs")
	for relic: String in ["echoing_hourglass", "blood_mana_inverter"]:
		sim = make.call(relic)
		var casts := 0
		for i in 5:
			casts += sim.run_turn().filter(func(e: Dictionary) -> bool: return e["type"] == "fusion").size()
		t.check(casts >= 2, "%s works with SKILLs: %d casts" % [relic, casts])
	sim = make.call("blood_mana_inverter")
	var hero_unit: BattleUnit = sim.units[0]
	var max_hp := hero_unit.max_hp
	var events: Array[Dictionary] = []
	for i in 5:
		events.append_array(sim.run_turn())
	var fused := events.filter(func(e: Dictionary) -> bool: return e["type"] == "fusion").size()
	var paid := events.filter(func(e: Dictionary) -> bool: return e["type"] == "lose_hp" and e["cause"] == "Blood").size()
	t.check(hero_unit.max_mana > 0 and hero_unit.max_hp == max_hp and paid >= 1 and fused == paid * 2, "Inverter: every SKILL twice (%d, paid %d)" % [fused, paid])
	for relic: String in ["echoing_hourglass", "reaction_amplifier", "reactive_nanobloom", "war_drummer"]:
		var plain: BattleSim = make.call("lonely_wolf_chip")
		sim = make.call(relic)
		for i in 3:
			sim.run_turn()
			plain.run_turn()
		# War Drummer gives its penalty only after the opening turns.
		var lost: float = plain.units[0].hits_per_turn() - sim.units[0].hits_per_turn()
		t.check(is_equal_approx(lost, 1.0), "%s: one attack fewer, %.1f" % [relic, lost])
	sim = make.call("lonely_wolf_chip")
	t.check(sim.units[0].bonus_of("hp") > 0.0, "Lonely Wolf: a hero on its own")
