extends RefCounted
## Elements, reactions, combo types and their icons. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


## Chain, Bridge and Detonate: what they do to the Mult and which pair skill they set off.
func test_combo_types() -> void:
	var fire := CardData.Element.FIRE
	var water := CardData.Element.WATER
	var earth := CardData.Element.EARTH
	var bridge := CardData.ComboType.BRIDGE
	var detonate := CardData.ComboType.DETONATE
	var ring := CardData.ELEMENTS
	for a: int in ring:
		for b: int in ring:
			var odd := a != b and not TeamMult.opposites(a, b)
			t.check(t.lib.bridges.values().filter(func(p: SkillComboData) -> bool: return p.matches(a, b)).size() == int(odd),
				"one Bridge effect for every pair that doesn't fit")
	for card: CardData in t.lib.active_cards():
		t.check(card.element != CardData.Element.NEUTRAL or card.is_totem() or card.id == &"strike", "%s has an element" % card.id)
	var mult := TeamMult.new(t.lib.rules, func(_type: String, _data: Dictionary) -> void: pass)
	mult.count_card(earth, 1, bridge)
	t.check(not mult.bridged and mult.last_element == CardData.Element.NEUTRAL, "a Bridge without a combo starts nothing")
	mult.count_card(fire, 1)
	mult.count_card(water, 1, bridge)
	t.check(mult.bridged and mult.last_element == fire and is_equal_approx(mult.value(), 1.2 + t.lib.rules.mult_bridge_card * 2.0), "a Bridge keeps the Mult and adds a little")
	t.check(mult.fits(earth) and mult.link_of(earth) == {"kind": &"bridge", "from": fire, "to": earth} and mult.link_of(water).is_empty(),
		"after a Bridge everything fits, opposites need no link")
	mult.count_card(earth, 1)
	t.check(is_equal_approx(mult.value(), 1.2 + t.lib.rules.mult_bridge_card * 2.0 + t.lib.rules.mult_bridge) and not mult.bridged and mult.streak == 2, "a new element over a Bridge")
	t.check(mult.link_of(fire)["kind"] == &"break" and mult.link_of(fire, detonate).is_empty(), "only a Chain card breaks")
	var before := mult.value()
	mult.count_card(water, 1, detonate)
	t.check(is_equal_approx(mult.hit_value(), before * t.lib.rules.detonate_factor), "a Detonate hits with double the Mult")
	mult.end_detonate()
	t.check(mult.value() == 1.0 and mult.hit_value() == 1.0 and mult.streak == 0
		and mult.last_element == CardData.Element.NEUTRAL, "after it the combo starts over")

	# In a fight: the card announces the pair skill, and it is cast.
	for types: Array in [[CardData.ComboType.CHAIN, &"break"], [bridge, &"bridge"], [detonate, &""]]:
		var sim := t._spell_sim()
		for unit in sim.units:
			unit.max_hp = 5000
			unit.hp = 4000
		var card := func(element: int, type: int) -> CardInstance:
			var made := t._spell_of([t.make_effect(DamageEffect.new(), {"amount": 10, "target": Effect.Target.ALL_ENEMIES})])
			made.data.element = element
			made.data.combo_type = type
			return made
		sim.play_spell(card.call(fire, CardData.ComboType.CHAIN))
		if types[0] == bridge:
			sim.play_spell(card.call(water, bridge))
		var last: CardInstance = card.call(earth, detonate if types[0] == detonate else CardData.ComboType.CHAIN)
		var outlook := sim.outlook(last)
		sim.take_events()
		var hp := sim.units[2].hp
		sim.play_spell(last)
		var cast := sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "skill" and e.has("kind"))
		t.check(outlook["kind"] == types[1] and cast.size() == int(types[1] != &"") and is_equal_approx(sim.mult.value(), outlook["after"]),
			"the outlook tells what happens: %s" % types[1])
		if not cast.is_empty():
			t.check(cast[0]["name"] == outlook["skill_name"] and cast[0]["name"] == ("Molten Rift" if types[1] == &"break" else "Molten Shell")
				and outlook["skill_text"] != "", "Fire and Earth cast %s" % cast[0]["name"])
		if types[1] == &"bridge":
			t.check(sim.units[0].block > 0, "a Bridge effect helps your heroes")
		else:
			t.check(sim.units[2].hp < hp and outlook["breaks"] == (types[1] == &"break"), "%s hurts" % types[1])
	t.check(HeroSkill.combo_type(4) == bridge and HeroSkill.combo_type(11) == detonate and HeroSkill.combo_type(0) == CardData.ComboType.CHAIN,
		"hero skills have a type by slot")


func test_element_wheel() -> void:
	var fire := CardData.Element.FIRE
	var earth := CardData.Element.EARTH
	var water := CardData.Element.WATER
	var dark := CardData.Element.DARK
	var neutral := CardData.Element.NEUTRAL
	var rules := t.lib.rules
	var bolt := CardData.Element.LIGHTNING
	var light := CardData.Element.LIGHT
	for pair: Array in [[water, fire], [fire, earth], [earth, bolt], [bolt, water]]:
		t.check(BattleSim.element_factor(rules, pair[0], pair[1]) == rules.element_strong, "strong %s" % [pair])
		t.check(BattleSim.element_factor(rules, pair[1], pair[0]) == rules.element_weak, "weak back %s" % [pair])
	t.check(BattleSim.element_factor(rules, dark, light) == rules.element_strong
		and BattleSim.element_factor(rules, light, dark) == rules.element_strong, "Light and Dark are strong both ways")
	t.check(BattleSim.element_factor(rules, dark, fire) == 1.0 and BattleSim.element_factor(rules, water, earth) == 1.0
		and BattleSim.element_factor(rules, dark, dark) == rules.element_same and BattleSim.element_factor(rules, neutral, neutral) == 1.0
		and BattleSim.element_factor(rules, neutral, fire) == 1.0 and BattleSim.element_factor(rules, fire, neutral) == 1.0,
			"everything else is even")
	var sim := t._sim([], "slimes")
	var foe := sim.units[0]
	t._clear_defenses(foe)
	foe.element = earth
	sim._current_element = fire
	sim.deal_damage(sim.commander, foe, 10)
	var hit: Dictionary = t._events_of(sim.take_events(), "damage")[0]
	t.check(hit["amount"] == 15 and hit["effect"] == 1, "a strong hit: %s" % hit)


func test_element_of_merged_heroes() -> void:
	var sim := t._sim([t._hero("ember_knight", Vector2i(3, 9))], "slimes")
	var hero := sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER)[0] as BattleUnit
	var own := int(hero.element)
	t.check(hero.defense_element() == own and hero.element_of_hit(-1, true) == own, "a hero has its element")
	hero.merged = true
	t.check(hero.defense_element() == CardData.Element.NEUTRAL and hero.element_of_hit(-1, true) == CardData.Element.NEUTRAL,
		"a merged hero is neutral as target and on basic attacks")
	t.check(hero.element_of_hit(-1, false) == own and hero.element == own, "its skills keep their element")
	var card := t._hero("ember_knight", Vector2i(3, 9))["card"] as CardInstance
	card.part = card.data
	t.check(card.defense_element() == CardData.Element.NEUTRAL and not RelicRules.fits(card, "element:%d" % own),
		"merged, also of two equal elements, is no hero of an element")


func test_neutral_hero_relics() -> void:
	var list: Array[RelicData] = []
	for entry: Array in [["grey_ward", {"every": 1.0}], ["twin_current", {"every": 1.0, "damage": 100.0}], ["two_hearts", {"heal": 10.0}]]:
		var effect := RuleRelicEffect.new()
		effect.rule = StringName(entry[0])
		effect.values = entry[1]
		var relic := RelicData.new()
		relic.id = effect.rule
		relic.effects.append(effect)
		list.append(relic)
	var sim := t._sim([t._hero("ember_knight", Vector2i(3, 9))], "slimes")
	var rules := RelicRules.create(list, {}, sim.rng)
	var hero := sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER)[0] as BattleUnit
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	t._clear_defenses(foe)
	foe.max_hp = 1000
	foe.hp = 1000
	hero.merged = true
	hero.part_element = CardData.Element.WATER
	hero.block = 0
	hero.hp = 1
	sim.turn = 1
	NeutralRelics.on_turn_end(sim, rules, [hero] as Array[BattleUnit])
	t.check(hero.block == 1, "Grey Ward gives Block")
	NeutralRelics.on_cast(sim, rules, hero)
	t.check(hero.hp == 11, "Two Hearts heals")
	hero.attacks_made = 1
	NeutralRelics.after_basic(sim, rules, hero, foe)
	var after := foe.hp
	NeutralRelics.after_basic(sim, rules, hero, foe)
	t.check(after < 1000 and foe.hp == after, "Twin Current hits once per attack: %d" % (1000 - after))


func test_reactions() -> void:
	var sim := t._sim([], "golem_pair")
	var foe := sim.units[0]
	for u in sim.units:
		t._clear_defenses(u)
		u.max_hp = 1000
		u.hp = 1000
	sim._current_element = CardData.Element.FIRE
	sim.deal_damage(sim.commander, foe, 10)
	t.check(foe.mark == CardData.Element.FIRE and t._events_of(sim.take_events(), "mark").size() == 1, "fire marks")
	sim.deal_damage(sim.commander, foe, 10)
	t.check(t._events_of(sim.take_events(), "mark").is_empty(), "the same element does nothing")
	sim._current_element = CardData.Element.EARTH
	var before := foe.hp
	sim.deal_damage(sim.commander, foe, 10)
	var events := sim.take_events()
	var reaction := t._events_of(events, "reaction")
	t.check(reaction.size() == 1 and reaction[0]["name"] == "Molten Rift" and reaction[0]["target"] == foe.id, "fire + nature reacts")
	# Magma: 7 damage and 4 burn to all, halved.
	t.check(before - foe.hp == 10 + 4 and foe.get_status(BattleUnit.Status.BURN) == 2,
		"reaction at half power: %d" % (before - foe.hp))
	t.check(foe.mark == 0 and sim.units[1].mark == 0, "reaction damage does not mark")
	sim.deal_damage(sim.commander, foe, 10)
	t.check(foe.mark == 0, "no new mark during the cooldown")
	sim.tick += sim.ticks(t.lib.rules.reaction_cooldown_turns)
	sim.deal_damage(sim.commander, foe, 10)
	t.check(foe.mark == CardData.Element.EARTH, "marks again after the cooldown")


func test_effect_icons() -> void:
	var icons: GDScript = load("res://scripts/ui/effect_icons.gd")
	# Every number of the sentence is in the short form too.
	for hero_card: CardData in t._class_heroes():
		for index in HeroSkill.TEMPLATES.size():
			var unit := hero_card.unit
			var short := " ".join(icons.of_hero_skill(unit, index, 2).map(func(p: Dictionary) -> String: return p["text"]))
			var full := HeroSkill.describe(unit, index, 2, unit.skill_power_at(2)).replace(" for %s" % GameRules.duration_text(HeroSkill.BUFF_TURNS), "")
			for found in RegEx.create_from_string("\\d+").search_all(full):
				t.check(short.contains(found.get_string()), "%s skill %d: %s | %s" % [unit.id, index, short, full])
	for combo: SkillComboData in t.lib.combos.values() if t.lib.combos is Dictionary else t.lib.combos:
		t.check(icons.of_effects(combo.effects, 1, combo.element_a).size() == combo.effects.size(), "%s in icons" % combo.id)
	for skill: CardData in t.lib.cards.values():
		if skill.kind == CardData.Kind.SKILL:
			t.check(not icons.of_skill_card(skill, 1).is_empty(), "%s in icons" % skill.id)


## Every term is explained from Terms, with an icon that exists.
func test_term_list() -> void:
	var terms: GDScript = load("res://scripts/ui/term_list.gd")
	t.check(terms.found("Gain 20 Strength, then Weak and stunned.") == ["Strength", "Weak", "Stun"], "terms in a text")
	t.check(terms.found("More power and multiple hits").is_empty(), "plain words are no terms")
	var box: VBoxContainer = terms.box(Terms.TEXT.keys(), 500.0)
	t.check(box.get_child_count() == Terms.TEXT.size() and box.get_children().all(func(r: Node) -> bool: return r.get_child(0).texture != null),
		"a row with an icon per term")
	box.free()


## The Elements popup shows what a reaction really gives in a fight.
func test_reaction_numbers() -> void:
	var help: GDScript = load("res://scripts/ui/elements_help.gd")
	t._fresh_run()
	for combo: SkillComboData in BattleSim.combos:
		var shown: Array[Effect] = help.in_fight(combo).effects
		var sim := t._sim([t._hero("ember_knight", Vector2i(3, 5))], "slimes")
		var hero := sim.units[0]
		hero.strength = 0
		for unit in sim.units:
			unit.max_hp = 1000
			unit.hp = 500 # Room for healing.
			unit.block = 0
			unit.element = CardData.Element.NEUTRAL as CardData.Element
		var foe: BattleUnit = sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY)[0]
		sim.set_mark(foe, combo.element_a)
		sim._take_events()
		sim._mark_or_react(hero, foe, combo.element_b)
		for effect in shown:
			if effect is DamageEffect:
				t.check(500 - foe.hp == effect.amount * effect.hits, "%s: %d damage shown, %d done" % [combo.id, effect.amount, 500 - foe.hp])
			elif effect is HealEffect:
				t.check(hero.hp - 500 == effect.amount, "%s: %d heal shown, %d done" % [combo.id, effect.amount, hero.hp - 500])
			elif effect is ApplyStatusEffect:
				var target := hero if effect.target == Effect.Target.ALL_ALLIES else foe
				if effect.status == BattleUnit.Status.STUN:
					t.check(target.stun_ticks == sim.ticks(effect.turns), "%s: stun" % combo.id)
				else:
					t.check(target.get_status(effect.status) == effect.stacks, "%s: %d stacks shown, %d done" % [combo.id, effect.stacks, target.get_status(effect.status)])
