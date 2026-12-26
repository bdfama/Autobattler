extends RefCounted
## The relics for builds that miss something (BuildRelics). Part of tests/run_tests.gd.

const HIGH := 100000
const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const DARK := CardData.Element.DARK
const LIGHT := CardData.Element.LIGHT
const NEW: Array[String] = ["smoke_screen", "static_cloak", "cooling_valve", "overflowing_cup", "deep_roots", "cold_iron",
	"thin_ice", "rain_gauge", "grave_dust", "red_ledger", "third_eye", "spirit_bell", "empty_chair", "blank_page", "restless_soil", "last_whisper"]

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_data()
	_test_smoke()
	_test_cloak()
	_test_valve()
	_test_cup()
	_test_roots()
	_test_iron()
	_test_ice_and_dust()
	_test_rain()
	_test_ledger()
	_test_eye()
	_test_bell()
	_test_soil()
	_test_whisper()
	_test_spirit_chain()
	_test_chair()
	_test_blank_page()
	await test_slot_on_screen()


func _fight(ids: Array, heroes: int = 1, world: int = 1) -> BattleSim:
	var relics: Array[RelicData] = []
	for id: String in ids:
		relics.append(t.lib.relics[StringName(id)])
	var team: Array = []
	var cells := [Vector2i(3, 7), Vector2i(2, 7), Vector2i(4, 7)]
	for i in heroes:
		team.append({"card": CardInstance.new(t.card("cryo_frame"), 2), "cell": cells[i]})
	var sim := BattleSim.new(t.lib.rules, HIGH, HIGH, team, t.lib.encounters[&"imp_legion"], 3, relics, 5, world)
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
	sim.take_events()
	return sim


func _foe(sim: BattleSim) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[0]


func _spell(effects: Array, element: int = FIRE, id: StringName = &"test_card") -> CardInstance:
	var data := CardData.new()
	data.id = id
	data.kind = CardData.Kind.SPELL
	data.element = element
	data.effects.assign(effects)
	return CardInstance.new(data)


func _test_data() -> void:
	for id in NEW:
		var relic: RelicData = t.lib.relics.get(StringName(id))
		t.check(relic != null and relic.art != null and not relic.build_description().contains("{")
			and relic.effects[0].rule == StringName(id), "%s: data" % id)


func _test_smoke() -> void:
	var shield := PlayerHp.to_points(8)
	var sim := _fight(["smoke_screen"])
	sim.add_status(_foe(sim), BattleUnit.Status.POISON, 1)
	t.check(sim.commander.shield == 0, "Smoke Screen: only Burn")
	sim.add_status(_foe(sim), BattleUnit.Status.BURN, 1)
	sim.add_status(_foe(sim), BattleUnit.Status.BURN, 1)
	t.check(sim.commander.shield == shield, "Smoke Screen: 8 HP of Shield, once per turn: %d" % sim.commander.shield)
	sim.run_turn()
	sim.add_status(_foe(sim), BattleUnit.Status.BURN, 1)
	t.check(sim.commander.shield == shield, "Smoke Screen: again next turn")
	sim = _fight([])
	sim.add_status(_foe(sim), BattleUnit.Status.BURN, 1)
	t.check(sim.commander.shield == 0, "no relic, no Shield")


func _test_cloak() -> void:
	var sim := _fight(["static_cloak"])
	var before := sim.commander.block
	for i in 4:
		sim.play_spell(_spell([], CardData.Element.NEUTRAL))
	t.check(sim.commander.block == before, "Static Cloak: nothing before the 5th card")
	sim.play_spell(_spell([], CardData.Element.NEUTRAL))
	t.check(sim.commander.block == before + 1, "Static Cloak: 1 Block on the 5th card")


func _test_valve() -> void:
	var sim := _fight(["cooling_valve"])
	var hero := sim.units[0]
	sim.add_status(hero, BattleUnit.Status.RAGE, 2)
	sim.run_turn()
	t.check(hero.block == 0, "Cooling Valve: not while Rage lasts")
	sim.run_turn()
	t.check(hero.block == 1, "Cooling Valve: Block when Rage runs out: %d" % hero.block)
	sim = _fight(["cooling_valve"])
	hero = sim.units[0]
	sim.add_status(hero, BattleUnit.Status.RAGE, 2)
	sim.cleanse(hero, 0, [BattleUnit.Status.RAGE] as Array[int])
	sim.run_turn()
	t.check(hero.block == 0, "Cooling Valve: not when stripped")


func _test_cup() -> void:
	var sim := _fight(["overflowing_cup"])
	var you := sim.commander
	var hero := sim.units[0]
	sim.heal(you, 30, you)
	sim.heal(hero, 7, hero)
	t.check(you.shield == 30 and hero.shield == 7, "Overflowing Cup: overheal is Shield: %d %d" % [you.shield, hero.shield])
	t.check(sim.wants_heal(hero), "Overflowing Cup: a full hero still takes leech")
	sim.add_status(hero, BattleUnit.Status.REGEN, 3)
	sim.run_turn()
	t.check(hero.shield == 3 * BattleUnit.REGEN_POWER and you.shield == 0,
		"Overflowing Cup: Regen at the turn end covers the next turn: %d" % hero.shield)
	sim = _fight([])
	sim.heal(sim.commander, 30, sim.commander)
	t.check(sim.commander.shield == 0 and not sim.wants_heal(sim.units[0]), "no relic, no Shield")


func _test_roots() -> void:
	var sim := _fight(["deep_roots"])
	var hero := sim.units[0]
	var strength := hero.strength
	sim.add_status(hero, BattleUnit.Status.REGEN, 3)
	t.check(hero.strength == strength + 6, "Deep Roots: +2 per Regen: %d" % (hero.strength - strength))
	sim.run_turn()
	t.check(hero.strength == strength + 4, "Deep Roots: follows the Regen it holds: %d" % (hero.strength - strength))
	sim.add_status(sim.commander, BattleUnit.Status.REGEN, 3)
	t.check(sim.commander.bonus_of("str") == 0.0, "Deep Roots: heroes only")


func _test_iron() -> void:
	for relic: Array in [["cold_iron"], []]:
		var sim := _fight(relic)
		var hero := sim.units[0]
		var foe := _foe(sim)
		sim.isolated_hit(foe, hero, 5, FIRE, false, {}, false, false)
		t.check(foe.get_status(BattleUnit.Status.SLOW) == 0, "Cold Iron: nothing without Block")
		hero.block = 1
		sim.isolated_hit(foe, hero, 5, FIRE, false, {}, false, false)
		var slow := 2 if not relic.is_empty() else 0
		t.check(hero.block == 0 and foe.get_status(BattleUnit.Status.SLOW) == slow, "Cold Iron: Slow %d" % slow)
		if slow > 0:
			sim.run_turn()
			t.check(foe.get_status(BattleUnit.Status.SLOW) == 1, "Cold Iron: still Slow in the next turn")


func _test_ice_and_dust() -> void:
	for world in [1, 2]:
		var sim := _fight(["thin_ice", "grave_dust"], 1, world)
		var hero := sim.units[0]
		var foe := _foe(sim)
		var plain := FlatHits.add(sim, 100.0, hero, foe, FIRE)
		t.check(plain == 100.0 + hero.strength_total(), "Thin Ice and Grave Dust: nothing on a healthy enemy")
		for status: BattleUnit.Status in [BattleUnit.Status.SLOW, BattleUnit.Status.BLIND]:
			foe.change_status(status, 1)
			t.check(FlatHits.add(sim, 100.0, hero, foe, FIRE) == plain + 6 * world, "Thin Ice world %d" % world)
			foe.change_status(status, -1)
		foe.change_status(BattleUnit.Status.POISON, 1)
		t.check(FlatHits.add(sim, 100.0, hero, foe, FIRE) == plain + 8 * world, "Grave Dust world %d" % world)
		var card := _spell([_damage(20)])
		var hp := foe.hp
		var seen: Dictionary = DamagePreview.card(sim, card, BattleSim.NO_AIM, foe).get(foe.id, {})
		t.check(foe.hp == hp and foe.get_status(BattleUnit.Status.POISON) == 1, "Grave Dust: the preview changes nothing")
		sim.play_spell(card, foe)
		t.check(seen.get("lost", -1) == hp - foe.hp, "Grave Dust: the preview counts it: %s %d" % [seen, hp - foe.hp])


func _damage(amount: int) -> DamageEffect:
	var effect := DamageEffect.new()
	effect.amount = amount
	return effect


func _test_rain() -> void:
	var sim := _fight(["rain_gauge"])
	var hero := sim.units[0]
	t.check(not hero.hero_skills.is_empty(), "the hero has a SKILL")
	t.check(sim.commander.shield == 0, "Rain Gauge: nothing without a SKILL")
	sim.cast_hero_skill(hero, hero.hero_skills[0])
	t.check(sim.commander.shield == PlayerHp.to_points(5), "Rain Gauge: 5 HP of Shield: %d" % sim.commander.shield)


func _test_ledger() -> void:
	var sim := _fight(["red_ledger"])
	var hero := sim.units[0]
	var strength := hero.strength
	var cost := HpCostEffect.new()
	cost.target = Effect.Target.YOU
	sim.play_spell(_spell([], CardData.Element.NEUTRAL))
	t.check(hero.strength == strength, "Red Ledger: nothing without a cost")
	sim.play_spell(_spell([cost]))
	sim.play_spell(_spell([cost]))
	t.check(hero.strength == strength + 4, "Red Ledger: +2 per paid card: %d" % (hero.strength - strength))
	sim.commander.hp = 1
	sim.play_spell(_spell([cost]))
	t.check(hero.strength == strength + 4, "Red Ledger: only when HP was taken")


func _draws(events: Array[Dictionary]) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == "draw_request").map(
		func(e: Dictionary) -> int: return e["count"])


func _test_eye() -> void:
	var sim := _fight(["third_eye"])
	var hero := sim.units[0]
	hero.crit_chance = 100
	for i in 2:
		sim.deal_damage(hero, _foe(sim), 1, true)
	t.check(_draws(sim.run_turn()).is_empty(), "Third Eye: 2 Crits are too few")
	hero.crit_chance = 100
	for i in 7:
		sim.deal_damage(hero, _foe(sim), 1, true)
	var events := sim.run_turn()
	var types := events.map(func(e: Dictionary) -> String: return e["type"])
	t.check(_draws(events) == [1] and types.find("draw_request") > types.find("turn_start"),
		"Third Eye: 1 card, once, after the turn start: %s" % [_draws(events)])
	t.check(_draws(sim.run_turn()).is_empty(), "Third Eye: not again without Crits")


func _spirits(sim: BattleSim) -> Array:
	return sim.units.filter(func(u: BattleUnit) -> bool: return u.summoned and u.is_alive())


func _test_bell() -> void:
	var sim := _fight(["spirit_bell"])
	t.check(_spirits(sim).size() == 2, "Spirit Bell: two Spirits at the start")
	sim.run_turn()
	sim.run_turn()
	t.check(_spirits(sim).size() == 2, "Spirit Bell: they stay 1 turn longer")
	sim.run_turn()
	t.check(_spirits(sim).is_empty(), "Spirit Bell: then it fades")
	t.check(_spirits(_fight(["spirit_bell"], 0)).is_empty(), "Spirit Bell: no hero, no Spirit")
	t.check(_spirits(_fight([])).is_empty(), "no relic, no Spirit")


## Kills `foe` with a card, so that the blow ends and what waits for the death happens.
func _kill(sim: BattleSim, foe: BattleUnit) -> void:
	foe.hp = 1
	var damage := DamageEffect.new()
	damage.amount = 50
	damage.target = Effect.Target.ENEMY
	sim.play_spell(_spell([damage], CardData.Element.NEUTRAL), foe)


func _foe_hp(sim: BattleSim) -> int:
	return sim.living(BattleSim.Team.ENEMY).reduce(func(sum: int, u: BattleUnit) -> int: return sum + u.hp, 0)


func _test_soil() -> void:
	for heroes in [0, 1]:
		var sim := _fight(["restless_soil"], heroes)
		_kill(sim, _foe(sim))
		t.check(_spirits(sim).size() == 1, "Restless Soil: a Spirit rises (%d heroes)" % heroes)
		sim.run_turn()
		sim.run_turn()
		t.check(_spirits(sim).is_empty(), "Restless Soil: it stays 2 turns")
	var plain := _fight([])
	_kill(plain, _foe(plain))
	t.check(_spirits(plain).is_empty(), "no Restless Soil, no Spirit")
	var called := _fight(["restless_soil"])
	_foe(called).flags[CallRules.CALLED] = "enemy_0"
	_kill(called, _foe(called))
	t.check(_spirits(called).is_empty(), "Restless Soil: not for a called enemy")
	var full := _fight(["restless_soil"])
	for i in 4:
		full.play_spell(CardInstance.new(t.card("ghost_light")))
	var oldest: BattleUnit = _spirits(full)[0]
	_kill(full, _foe(full))
	t.check(_spirits(full).size() == HeroMoves.MAX_SPIRITS and not oldest.is_alive(), "Restless Soil: at most 8 Spirits")


func _test_whisper() -> void:
	for world in [1, 2]:
		var sim := _fight(["last_whisper"], 1, world)
		sim.play_spell(CardInstance.new(t.card("ghost_light")))
		var before := _foe_hp(sim)
		var spirit: BattleUnit = _spirits(sim)[0]
		sim.lose_hp(spirit, spirit.hp, "Test")
		sim.lose_hp(spirit, 1, "Test")
		sim.play_spell(_spell([], CardData.Element.NEUTRAL))
		var lost := before - _foe_hp(sim)
		t.check(lost >= 10 * world and lost < 20 * world, "Last Whisper world %d: one hit of 10 per world, once: %d" % [world, lost])
	var plain := _fight([])
	plain.play_spell(CardInstance.new(t.card("ghost_light")))
	var hp := _foe_hp(plain)
	var gone: BattleUnit = _spirits(plain)[0]
	plain.lose_hp(gone, gone.hp, "Test")
	plain.play_spell(_spell([], CardData.Element.NEUTRAL))
	t.check(_foe_hp(plain) == hp, "no Last Whisper, no hit")
	# Faded after its turns: the same fight with and without the relic.
	var losses: Array[int] = []
	for ids: Array in [[], ["last_whisper"]]:
		var sim := _fight(ids)
		sim.play_spell(CardInstance.new(t.card("ghost_light")))
		var before := _foe_hp(sim)
		sim.run_turn()
		sim.run_turn()
		losses.append(before - _foe_hp(sim))
	t.check(losses[1] >= losses[0] + 20, "Last Whisper: both Spirits speak when they fade: %s" % [losses])
	var over := _fight(["last_whisper"])
	over.play_spell(CardInstance.new(t.card("ghost_light")))
	var last: BattleUnit = _spirits(over)[0]
	over.finished = true
	over.lose_hp(last, last.hp, "Test")
	t.check((over.relic_rules.build_state.get("whispers", []) as Array).is_empty(), "Last Whisper: nothing when the fight is over")


## Whispers kill, the dead raise Spirits and a full side lets old ones fade: it ends.
func _test_spirit_chain() -> void:
	var sim := _fight(["restless_soil", "last_whisper"])
	for i in 4:
		sim.play_spell(CardInstance.new(t.card("ghost_light")))
	var foes := sim.living(BattleSim.Team.ENEMY)
	for foe in foes.slice(1):
		foe.hp = 1
	_kill(sim, foes[0])
	t.check(sim.living(BattleSim.Team.ENEMY).is_empty(), "the chain clears the field: %d left" % sim.living(BattleSim.Team.ENEMY).size())
	t.check(_spirits(sim).size() <= HeroMoves.MAX_SPIRITS and not sim.relic_rules.build_state.has("sliding"), "the chain ends")


func _test_chair() -> void:
	for world in [1, 2]:
		# One hero fewer than the places of this world.
		var heroes: int = t.lib.rules.slots_after(world - 1) - 1
		var plain := _fight([], heroes, world)
		var sim := _fight(["empty_chair"], heroes, world)
		t.check(sim.commander.block == plain.commander.block + 1, "Empty Chair: 1 Block for one empty place: %d" % sim.commander.block)
		for i in heroes:
			t.check(sim.units[i].strength == plain.units[i].strength + 6 * world,
				"Empty Chair world %d: %d" % [world, sim.units[i].strength - plain.units[i].strength])
	var full: int = t.lib.rules.slots_after(0)
	t.check(_fight(["empty_chair"], full).commander.block == _fight([], full).commander.block, "Empty Chair: nothing with a full team")


func _recipe(id: StringName, order: Array) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = id
	recipe.order.assign(order)
	return recipe


func _fill(sim: BattleSim, cards: Array) -> void:
	var entries := sim.recipes.carried()
	for card: CardInstance in cards:
		entries.append({"name": "c", "element": int(card.data.element), "worth": 0, "art": null, "card": card})
	sim.recipes.load_slot(entries)


func _test_blank_page() -> void:
	var neutral := CardData.Element.NEUTRAL
	var strike := _spell([], neutral, &"strike")
	var book: Array[RecipeData] = [_recipe(&"late", [WATER, DARK, LIGHT, FIRE]), _recipe(&"early", [FIRE, DARK, LIGHT, WATER])]
	var cards := [strike, _spell([], DARK), _spell([], LIGHT), _spell([], WATER)]
	for relic: Array in [["blank_page"], []]:
		var sim := _fight(relic)
		sim.use_recipes(book)
		_fill(sim, cards)
		t.check(sim.recipes.elements()[0] == (RecipeData.ANY if not relic.is_empty() else neutral), "Blank Page: Strike in the slot")
		sim.recipes.seal()
		var plan := sim.recipes.pending()
		if relic.is_empty():
			t.check(plan["recipe"] == null and plan["elements"] == [neutral, DARK, LIGHT, WATER], "no relic: a miss")
		else:
			t.check(plan["recipe"].id == &"early" and plan["right"] == 4 and plan["elements"] == [FIRE, DARK, LIGHT, WATER],
				"Blank Page: the best fitting recipe, with real elements: %s" % [plan["elements"]])
	# The other one has more cards in the right place, but this is the one you know.
	var known := _fight(["blank_page"])
	known.use_recipes(book)
	known.recipes.known.append(&"late")
	_fill(known, cards)
	t.check(known.recipes.recipe_of(known.recipes.elements()).id == &"late", "Blank Page: a recipe you know goes first")
	var miss := _fight(["blank_page"])
	miss.use_recipes(book)
	_fill(miss, [strike, _spell([], DARK), _spell([], DARK), _spell([], DARK)])
	miss.recipes.seal()
	t.check(miss.recipes.pending()["recipe"] == null and miss.recipes.pending()["elements"][0] == neutral, "Blank Page: nothing fits")
	var recipe := book[1]
	t.check(recipe.missing([RecipeData.ANY, DARK]) == RecipeData.key_of([LIGHT, WATER])
		and recipe.matches([DARK, RecipeData.ANY]) == [1, 1] and recipe.right_count([FIRE, RecipeData.ANY]) == 2,
		"Blank Page: a part of a slot")
	var bot := _fight(["blank_page"])
	bot.use_recipes(book)
	_fill(bot, [_spell([], WATER), _spell([], LIGHT), strike, _spell([], DARK)])
	bot.mult.add(5.0, &"cards")
	BattleBot.brew_slot(bot)
	var brewed := bot.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "recipe")
	t.check(brewed.size() == 1 and brewed[0]["right"] == 4, "Blank Page: the bot puts it in order: %s" % [brewed])


## The slot on screen: a mark for "any", and no name of a recipe that is not in your book.
func test_slot_on_screen() -> void:
	var book: Array[RecipeData] = [_recipe(&"early", [FIRE, DARK, LIGHT, WATER])]
	var sim := _fight(["blank_page"])
	sim.use_recipes(book)
	_fill(sim, [_spell([], CardData.Element.NEUTRAL, &"strike"), _spell([], DARK), _spell([], LIGHT), _spell([], WATER)])
	var slot: Control = load("res://scripts/ui/recipe_slot.gd").new().setup(sim.recipes, RecipeBook.new())
	t.root.add_child(slot)
	await t.process_frame
	slot.refresh(true)
	t.check(slot.find_child("AnyElement", true, false) != null, "Blank Page: the Strike shows as any element")
	t.check(slot.find_children("Note", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("No recipe you know")),
		"Blank Page: the slot gives no secret recipe away")
	slot.queue_free()
