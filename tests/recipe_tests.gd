extends RefCounted
## The recipe slot (RecipeRules): worth, plan, brew, the extra fields and the bot.
## Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const DARK := CardData.Element.DARK
const LIGHT := CardData.Element.LIGHT

var t ## The test run: check(), card(), lib and its sim helpers.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_worth_and_plan()
	_test_one_per_turn()
	_test_carried()
	_test_perfect()
	_test_brew()
	_test_miss()
	_test_move()
	_test_wrong_order()
	_test_strength()
	_test_worth_and_acts()
	_test_curses()
	_test_matches_and_hints()
	_test_extras()
	_test_skill()
	_test_your_skill()
	_test_end_and_bot()
	_test_every_recipe()


func _recipe(power: float = 0.5) -> RecipeData:
	var recipe := RecipeData.new()
	recipe.id = &"test"
	recipe.order.assign([DARK, DARK, LIGHT, LIGHT])
	recipe.power = power
	return recipe


func _fight(recipe: RecipeData, seed_value: int = 1) -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("ember_knight", Vector2i(2, 5)), t._hero("thorn_archer", Vector2i(4, 9))], "slimes", seed_value)
	for unit in sim.units:
		t._clear_defenses(unit)
		unit.crit_chance = 0
		unit.max_hp = 1000000
		unit.hp = 1000000
	sim.use_recipes([recipe] as Array[RecipeData])
	return sim


func _card(element: int, amount: int = 100, hits: int = 1) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_card"
	data.kind = CardData.Kind.SPELL
	data.element = element
	var effect := DamageEffect.new()
	effect.amount = amount
	effect.hits = hits
	effect.per_level = 10
	data.effects.assign([effect] if amount > 0 else [])
	return CardInstance.new(data)


## Fills places as if they were carried over: only one card per turn goes in by hand.
func _fill(sim: BattleSim, elements: Array) -> void:
	var entries := sim.recipes.carried()
	for element: int in elements:
		entries.append(_entry(_card(element)))
	sim.recipes.load_slot(entries)


func _entry(card: CardInstance) -> Dictionary:
	return {"name": card.get_display_name(), "element": int(card.data.element), "worth": 0, "art": null, "card": card}


func _next_turn(sim: BattleSim) -> void:
	sim.end_turn()
	while not sim.planning and not sim.finished:
		sim.step()


func _lost(foes: Array[BattleUnit]) -> Array:
	return foes.map(func(u: BattleUnit) -> int: return u.max_hp - u.hp)


func _test_worth_and_plan() -> void:
	var sim := _fight(_recipe())
	t.check(sim.recipes.card_worth(_card(FIRE, 100, 2)) == 200, "worth is amount x hits")
	t.check(sim.recipes.card_worth(_card(FIRE, 0)) == t.lib.rules.recipe_card_worth, "a card without damage has the flat worth")
	t.check(not _fight(_recipe()).recipes.brew(), "nothing to brew in an empty slot")
	_fill(sim, [DARK, DARK, LIGHT])
	t.check(sim.recipes.pending().is_empty() and sim.recipes.can_slot(), "three cards are no plan")
	sim.mult.add(1.0, &"cards")
	t.check(not sim.recipes.seal(), "three cards can't be sealed")
	_fill(sim, [LIGHT])
	t.check(sim.recipes.is_full() and sim.recipes.can_change() and sim.recipes.pending().is_empty(), "four cards are no plan yet")
	t.check(not sim.recipes.can_slot() and not sim.recipes.slot_card(_card(FIRE)), "a full slot takes nothing")
	t.check(not sim.nothing_left_to_do([] as Array[CardInstance]), "a full slot is something to do")
	t.check(sim.recipes.seal() and sim.command_log[-1]["seal"] and not sim.recipes.seal(), "sealed once")
	var plan := sim.recipes.pending()
	t.check(not sim.recipes.is_full() and not sim.recipes.can_change() and sim.recipes.take_back(0) == null
		and not sim.recipes.move(0, 1), "a sealed slot can't change")
	t.check(plan["right"] == 4 and plan["mult"] == 6.0 and plan["worth"] == 400, "Mult and order bonus")
	t.check(plan["wheel"] == t.lib.rules.recipe_wheels[1] and plan["factor"] == plan["wheel"][plan["part"]], "wheel of Mult 2")
	t.check(plan["damage"] == roundi(roundi(400 * 2.0 * plan["factor"] * 0.5 * RecipeRules.STRENGTH) * 6.0), "damage of the plan")
	var state := sim.rng.state
	t.check(sim.recipes.pending() == plan and sim.rng.state == state, "the plan is fixed once")
	var again := _fight(_recipe())
	again.mult.add(1.0, &"cards")
	_fill(again, [DARK, DARK, LIGHT, LIGHT])
	again.recipes.seal()
	t.check(again.recipes.pending()["part"] == plan["part"], "same seed, same wheel")
	var off := _fight(_recipe())
	var plain: BattleSim = t._spell_sim()
	t.check(off.recipes.can_slot() and not plain.recipes.can_slot(), "off without use_recipes")


func _test_one_per_turn() -> void:
	var sim := _fight(_recipe())
	var first := _card(DARK)
	t.check(sim.recipes.slot_card(first) and sim.recipes.slot_wait() and not sim.recipes.can_slot()
		and not sim.recipes.slot_card(_card(DARK)) and sim.recipes.slot.size() == 1, "one card per turn")
	t.check(sim.recipes.can_take_back(0) and sim.recipes.take_back(0) == first and not sim.recipes.slot_wait()
		and sim.recipes.slot_card(first), "taking it back frees the turn")
	_next_turn(sim)
	t.check(not sim.recipes.slot_wait() and not sim.recipes.can_take_back(0) and sim.recipes.take_back(0) == null
		and sim.recipes.slot.size() == 1, "an older entry is locked in")
	t.check(sim.recipes.slot_card(_card(LIGHT)) and sim.recipes.move(1, 0) and not sim.recipes.can_take_back(1)
		and sim.recipes.can_take_back(0), "the next turn takes one more; reordering works, only the new one comes out")
	sim = _fight(_recipe())
	_fill(sim, [DARK, DARK, LIGHT])
	sim.recipes.slot_card(_card(LIGHT))
	t.check(sim.recipes.brew() and sim.recipes.slot_wait() and not sim.recipes.slot_card(_card(FIRE)), "a brew gives no second one")


func _test_carried() -> void:
	var sim := _fight(_recipe())
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	_next_turn(sim)
	t.check(sim.recipes.is_full() and sim.recipes.can_brew() and sim.recipes.pending().is_empty(), "End turn does not brew a full slot")
	sim.recipes.seal()
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.hp = 0
	t.step(sim)
	var kept := sim.recipes.carried()
	t.check(sim.finished and kept.size() == 4 and not sim.recipes.can_brew() and not sim.recipes.brew()
		and sim.recipes.slot.size() == 4, "the slot survives the end of the fight")
	kept[0]["worth"] = 1
	var card: CardInstance = kept[0]["card"]
	var lost := {"name": "Gone", "element": WATER, "worth": 77, "art": null, "card": null, "turn": 3}
	var next := _fight(_recipe())
	next.recipes.load_slot([kept[0], lost] as Array[Dictionary])
	var loaded := next.recipes.carried()
	t.check(loaded[0]["card"] == card and loaded[0]["worth"] == next.recipes.card_worth(card) and loaded[0]["turn"] == 0
		and loaded[1]["worth"] == 77 and loaded[1]["turn"] == 0, "load_slot: carried over, worth of a card worked out again")
	t.check(kept[0]["worth"] == 1 and sim.recipes.slot[0]["worth"] != 1 and lost["turn"] == 3, "copies, not the same entries")
	t.check(not next.recipes.can_take_back(0) and next.recipes.can_slot(), "locked, and the turn is free")


## PERFECT: the right order and a Mult of `recipe_perfect_mult` (with the recipe's own).
func _test_perfect() -> void:
	var rules: GameRules = t.lib.rules
	var right := [DARK, DARK, LIGHT, LIGHT]
	var needed := rules.recipe_perfect_mult - rules.recipe_mult
	for row: Array in [[right, needed, true], [right, needed - 0.5, false], [[LIGHT, LIGHT, DARK, DARK], needed, false]]:
		var sim := _fight(_recipe(0.001))
		sim.mult.add(row[1] - sim.mult.value(), &"cards")
		_fill(sim, row[0])
		sim.recipes.seal()
		var plan := sim.recipes.pending()
		sim.take_events()
		sim.recipes.brew()
		var events := sim.take_events()
		t.check(plan["perfect"] == row[2] and events[0]["perfect"] == row[2]
			and t._events_of(events, "perfect").size() == int(row[2]), "perfect %s at Mult %s: %s" % [row[0], plan["mult"], row[2]])


func _test_brew() -> void:
	var sim := _fight(_recipe())
	sim.mult.count_card(DARK, 1)
	var mult := sim.mult.value()
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.recipes.seal()
	var plan := sim.recipes.pending()
	var foes := sim.living(BattleSim.Team.ENEMY)
	for foe in foes:
		foe.element = CardData.Element.NEUTRAL
		foe.mark = FIRE
	sim.take_events()
	t.check(sim.recipes.brew() and sim.recipes.slot.is_empty() and sim.recipes.pending().is_empty(), "brewed")
	var lost := _lost(foes)
	t.check(plan["mult"] == mult + 4 and lost.all(func(n: int) -> bool: return n == plan["damage"]),
		"every enemy takes the planned damage, the Mult once: %s vs %d" % [lost, plan["damage"]])
	var events := sim.take_events()
	t.check(events[0]["type"] == "recipe" and events[0]["id"] == &"test" and events[0]["right"] == 4, "recipe event")
	t.check(t._events_of(events, "reaction").is_empty() and foes[0].mark == FIRE, "no reactions")
	t.check(sim.mult.value() == 1.0 and sim.mult.streak == 0 and sim.mult.last_element == CardData.Element.NEUTRAL, "Mult starts over")
	t.check(sim.source_stats().any(func(r: Dictionary) -> bool: return r["kind"] == &"recipe" and r["damage"] > 0), "credited as recipe")
	var one := _recipe()
	one.hits_all = false
	one.next_mult = 2.0
	sim = _fight(one)
	foes = sim.living(BattleSim.Team.ENEMY)
	foes[1].hp += 5
	foes[1].max_hp += 5
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.recipes.brew()
	lost = _lost(foes)
	t.check(lost[1] > 0 and lost.count(0) == foes.size() - 1 and sim.mult.value() == 2.0, "only the strongest; next Mult")


func _test_miss() -> void:
	var sim := _fight(_recipe())
	sim.mult.count_card(FIRE, 1)
	var mult := sim.mult.value()
	var state := sim.rng.state
	_fill(sim, [FIRE, FIRE, WATER, WATER])
	sim.recipes.seal()
	var plan := sim.recipes.pending()
	t.check(plan["recipe"] == null and plan["part"] == -1 and plan["damage"] == roundi(200 * mult) and sim.rng.state == state,
		"miss: half x Mult, no wheel")
	var foes := sim.living(BattleSim.Team.ENEMY)
	for foe in foes:
		foe.element = CardData.Element.NEUTRAL
	sim.recipes.brew()
	var lost := _lost(foes)
	t.check(lost.count(0) == foes.size() - 1 and lost.max() == plan["damage"], "miss hits one enemy")
	t.check(sim.mult.value() == mult and sim.mult.last_element == FIRE and sim.mult.streak == 1, "miss keeps the combo")


func _test_extras() -> void:
	var recipe := _recipe(0.1)
	recipe.burn = 3
	recipe.poison = 2
	recipe.stun_turns = 0.5
	recipe.push_back = true
	recipe.heal = 0.1
	recipe.haste_turns = 1.0
	recipe.charge_heroes = true
	recipe.charge_own_skills = true
	recipe.dummy = true
	recipe.combo = BattleSim.combos[0]
	var sim := _fight(recipe)
	sim.hold_skills = true
	var mine: Array[CardData] = [t.lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.PLAYER)[0]]
	sim.use_player_skills(mine)
	sim._player_charge[0] = 0
	sim.commander.hp = 10
	var foes := sim.living(BattleSim.Team.ENEMY)
	var rows := foes.map(func(u: BattleUnit) -> int: return u.cell.y)
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.take_events()
	sim.recipes.brew()
	var events := sim.take_events()
	for foe in foes:
		t.check(foe.get_status(BattleUnit.Status.BURN) >= 3 and foe.get_status(BattleUnit.Status.POISON) >= 2
			and foe.stun_ticks > 0, "burn, poison, stun")
	var farther := 0
	for i in foes.size():
		t.check(foes[i].cell.y <= rows[i], "never pushed forward")
		farther += rows[i] - foes[i].cell.y
	t.check(farther > 0, "pushed back")
	t.check(sim.commander.hp > 10 and sim.units[0].mod_of("speed") > 0.0, "heal and haste")
	t.check(sim.player_skill_cards()[0]["ready"], "own skills charged")
	t.check(sim.ready_skills().size() > 0, "heroes charged")
	t.check(t._events_of(events, "skill").any(func(e: Dictionary) -> bool: return e["kind"] == &"recipe"), "a dummy casts its combo")
	recipe.push_back = false
	recipe.pull_together = true
	sim = _fight(recipe)
	foes = sim.living(BattleSim.Team.ENEMY)
	var spread := _spread(foes)
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.recipes.brew()
	t.check(_spread(foes) <= spread, "pulled together")


func _spread(foes: Array[BattleUnit]) -> float:
	var total := 0.0
	for foe in foes:
		total += RecipeRules.MIDDLE.distance_to(Vector2(foe.cell))
	return total


func _test_skill() -> void:
	var sim := _fight(_recipe())
	sim.hold_skills = true
	var hero := sim.units[0]
	sim.gain_mana(hero, hero.max_mana)
	t.check(sim.is_holding(hero), "skill card waits")
	var mult := sim.mult.value()
	var next := hero.next_skill
	var foes := sim.living(BattleSim.Team.ENEMY)
	t.check(sim.recipes.slot_skill(hero) and not sim.is_holding(hero) and hero.mana == 0, "the skill goes in, the bar starts over")
	t.check(sim.mult.value() == mult and _lost(foes).max() == 0 and sim.recipes.slot.size() == 1, "no cast, no Mult")
	t.check(hero.hero_skills.is_empty() or hero.next_skill == next + 1, "the next skill is up")
	t.check(sim.recipes.slot[0]["worth"] > 0 and not sim.recipes.slot_skill(hero), "worth; not without a ready skill")


## The skill of gear on You: You have no UnitData (this crashed in a real run).
func _test_your_skill() -> void:
	var you: CardInstance = t._you(["fire_nova"])
	var gear: CardInstance = you.items[0]
	var sim: BattleSim = t._solo(you)
	sim.use_recipes([_recipe()] as Array[RecipeData])
	sim.hold_skills = true
	sim.start()
	sim.gain_mana(sim.commander, sim.commander.max_mana)
	t.check(sim.commander.data == null and sim.is_holding(sim.commander), "your gear skill waits")
	t.check(sim.recipes.slot_skill(sim.commander) and sim.recipes.slot.size() == 1 and not sim.is_holding(sim.commander), "it goes in the slot")
	t.check(sim.recipes.slot[0]["art"] == gear.data.art and sim.recipes.slot[0]["worth"] > 0, "with the picture and worth of the gear")


func _test_end_and_bot() -> void:
	var sim := _fight(_recipe())
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.recipes.seal()
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.hp = 0
	t.step(sim)
	t.check(sim.finished and sim.recipes.pending().is_empty() and not sim.recipes.brew() and not sim.recipes.can_slot(),
		"a waiting brew is dropped when the fight ends")
	sim = _fight(_recipe(100.0))
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.hp = 1
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.mult.add(BattleBot.DETONATE_FROM, &"cards")
	BattleBot.play_skills(sim)
	t.check(sim.finished and sim.winner == "player", "the bot brews and a brew can end the fight")
	sim = _fight(_recipe())
	_fill(sim, [LIGHT, DARK, LIGHT, DARK])
	BattleBot.play_skills(sim)
	t.check(sim.recipes.slot.size() == 4, "the bot waits for a high Mult")
	sim.mult.add(BattleBot.DETONATE_FROM, &"cards")
	sim.take_events()
	BattleBot.play_skills(sim)
	var brewed := t._events_of(sim.take_events(), "recipe") as Array
	t.check(brewed.size() == 1 and brewed[0]["elements"] == [DARK, DARK, LIGHT, LIGHT] and brewed[0]["right"] == 4,
		"the bot puts a full slot in order")
	sim = _fight(_recipe())
	var fire := _card(FIRE, 900)
	var light := _card(LIGHT)
	var dark := _card(DARK)
	var hand: Array[CardInstance] = [fire, light, dark]
	t.check(BattleBot.pick_slot(sim, hand) == dark, "the bot starts with the best order")
	sim.recipes.load_slot([_entry(dark), _entry(dark)] as Array[Dictionary])
	t.check(BattleBot.pick_slot(sim, hand) == light, "the bot keeps the recipe possible")
	t.check(BattleBot.pick_slot(sim, [fire] as Array[CardInstance]) == fire, "else any card")


func _test_move() -> void:
	var sim := _fight(_recipe())
	_fill(sim, [FIRE, WATER, DARK])
	t.check(sim.recipes.move(0, 2) and sim.recipes.elements() == [WATER, DARK, FIRE], "moved back, others shift")
	t.check(sim.command_log[-1]["move"] == [0, 2] and sim.command_log[-1].has("turn"), "the move is logged")
	t.check(sim.recipes.move(2, 0) and sim.recipes.elements() == [FIRE, WATER, DARK], "moved forward")
	t.check(not sim.recipes.move(1, 1) and not sim.recipes.move(-1, 0) and not sim.recipes.move(0, 3), "bad moves")


## Davy: the right elements in the wrong order do half the damage, anything else is wrong.
func _test_wrong_order() -> void:
	var rules: GameRules = t.lib.rules
	for order: Array in [[DARK, DARK, LIGHT, LIGHT], [LIGHT, LIGHT, DARK, DARK], [DARK, LIGHT, DARK, LIGHT]]:
		var recipe := _recipe(1.0)
		recipe.burn = 3
		var sim := _fight(recipe)
		var mult := sim.mult.value()
		_fill(sim, order)
		sim.recipes.seal()
		var plan := sim.recipes.pending()
		var share := 1.0 if order == Array(recipe.order) else rules.recipe_wrong_order
		t.check(plan["recipe"] == recipe and plan["order"] == share and plan["mult"] == mult + rules.recipe_mult, "order %s" % [order])
		t.check(plan["base"] == roundi(400 * 2.0 * plan["factor"] * share * RecipeRules.STRENGTH), "half damage in the wrong order")
		var foes := sim.living(BattleSim.Team.ENEMY)
		sim.recipes.brew()
		t.check(foes[0].get_status(BattleUnit.Status.BURN) > 0, "the effects stay")
	for wrong: Array in [[DARK, DARK, WATER, WATER], [DARK, DARK, LIGHT, WATER]]:
		var sim := _fight(_recipe(1.0))
		_fill(sim, wrong)
		sim.recipes.seal()
		var plan := sim.recipes.pending()
		t.check(plan["recipe"] == null and plan["base"] == roundi(400 * rules.recipe_miss_share) and plan["right"] == 0, "wrong is wrong: %s" % [wrong])


func _test_strength() -> void:
	var sim := _fight(_recipe())
	_fill(sim, [DARK, DARK, LIGHT, LIGHT])
	sim.recipes.seal()
	var plan := sim.recipes.pending()
	t.check(RecipeRules.STRENGTH == 2.0 and plan["base"] == roundi(400 * 2.0 * plan["factor"] * 0.5 * 2.0), "one fixed strength")
	sim.commander.max_hp = 1000
	sim.commander.hp = 100
	sim.recipes.brew()
	t.check(sim.commander.hp >= 100 + roundi(sim.commander.max_hp * RecipeRules.YOU_HEAL), "every recipe heals the Player (%d)" % sim.commander.hp)


func _curse() -> CardInstance:
	var card := _card(DARK, 500)
	card.data.kind = CardData.Kind.CURSE
	return card


func _test_worth_and_acts() -> void:
	var rules: GameRules = t.lib.rules
	var sim := _fight(_recipe())
	var plain := _card(FIRE, 0)
	plain.level = 3
	t.check(sim.recipes.card_worth(plain) == rules.recipe_card_worth + 2 * rules.recipe_card_worth_per_level, "flat worth grows per level")
	t.check(sim.recipes.card_worth(_curse()) == rules.recipe_card_worth, "a curse has the flat worth")
	var powers := rules.recipe_act_power
	for act: int in [1, 2, 3, 5]:
		var power: float = powers[mini(act, powers.size()) - 1]
		sim = _fight(_recipe())
		sim.world = act
		_fill(sim, [DARK, DARK, LIGHT, LIGHT])
		sim.recipes.seal()
		var plan := sim.recipes.pending()
		t.check(plan["base"] == roundi(400 * 2.0 * plan["factor"] * 0.5 * RecipeRules.STRENGTH * power), "recipe power of world %d" % act)
		sim = _fight(_recipe())
		sim.world = act
		_fill(sim, [FIRE, FIRE, WATER, WATER])
		sim.recipes.seal()
		t.check(sim.recipes.pending()["base"] == roundi(400 * rules.recipe_miss_share), "a miss ignores the world")


func _test_curses() -> void:
	var sim := _fight(_recipe())
	var curse := _curse()
	t.check(not sim.recipes.can_burn(curse) and not sim.recipes.slot_card(curse), "no curse at a low Mult")
	var hand: Array[CardInstance] = [curse]
	t.check(BattleBot.pick_slot(sim, hand) == null, "the bot leaves it")
	sim.mult.add(t.lib.rules.recipe_burn_mult - 1.0, &"cards")
	t.check(sim.recipes.can_burn(curse) and not sim.recipes.can_burn(_card(DARK)), "only curses burn")
	t.check(BattleBot.pick_slot(sim, [_card(DARK), curse] as Array[CardInstance]) == curse, "the bot prefers a curse")
	t.check(sim.recipes.slot_card(curse) and sim.recipes.take_back(0) == curse, "it comes back out")
	sim.recipes.slot_card(curse)
	_fill(sim, [DARK, LIGHT, LIGHT])
	sim.recipes.seal()
	t.check(sim.recipes.pending()["burned"] == 1, "the plan counts curses")
	sim.take_events()
	sim.recipes.brew()
	t.check(sim.take_events()[0]["burned"] == 1, "the event too")
	sim = _fight(_recipe())
	sim.mult.add(5.0, &"cards")
	_fill(sim, [DARK, LIGHT, LIGHT])
	var kept: Array = sim.recipes.carried().map(func(e: Dictionary) -> CardInstance: return e["card"])
	var cards: Array[CardInstance] = [_curse()]
	var deck := FightDeck.new(t.lib.rules, cards, 4, 0, sim.rng)
	deck.new_hand()
	BattleBot.play_turn(sim, deck)
	t.check(sim.recipes.slot.is_empty() and not deck.all_cards().has(cards[0]), "a burned curse leaves the deck")
	t.check(kept.all(func(c: CardInstance) -> bool: return deck.discard.has(c) or deck.hand.has(c) or deck.draw_pile.has(c)),
		"the brewed cards are put away")
	sim = _fight(_recipe())
	cards = [_card(DARK), _card(LIGHT)]
	deck = FightDeck.new(t.lib.rules, cards, 4, 0, sim.rng)
	deck.new_hand()
	BattleBot.play_turn(sim, deck)
	t.check(sim.recipes.slot.size() == 1 and deck.all_cards().size() == 1, "a slotted card is out of the deck until the brew")


func _test_matches_and_hints() -> void:
	var recipe := _recipe()
	recipe.order.assign([WATER, WATER, DARK, DARK])
	t.check(recipe.matches([WATER, WATER, WATER, WATER]) == [2, 2, 0, 0], "matches: the rest is not needed")
	recipe.order.assign([DARK, WATER, WATER, WATER])
	t.check(recipe.matches([WATER, WATER, WATER, WATER]) == [1, 1, 1, 0], "matches: not in place")
	t.check(recipe.matches([DARK, FIRE, WATER]) == [2, 0, 1], "matches: a part of a slot")
	var first := _recipe()
	first.id = &"first"
	first.order.assign([FIRE, FIRE, FIRE, DARK])
	var second := _recipe()
	second.id = &"second"
	second.order.assign([FIRE, FIRE, FIRE, LIGHT])
	var list: Array[RecipeData] = [first, second]
	var book := RecipeBook.new(list)
	var found := book.note_brew([FIRE, FIRE, FIRE, FIRE])
	t.check(found["near"] == first and found["new_hint"] and book.hint(&"first") == [FIRE, FIRE, FIRE], "only the last is wrong: a hint")
	found = book.note_brew([FIRE, FIRE, FIRE, FIRE])
	t.check(found["near"] == second and found["new_hint"], "the one without a hint goes first")
	found = book.note_brew([FIRE, FIRE, FIRE, FIRE])
	t.check(found["near"] == first and not found["new_hint"], "the same hint again is not new")
	found = book.note_brew([WATER, FIRE, FIRE, FIRE])
	t.check(found["near"] == null, "three right elements that are not the first three: no hint")


## Every recipe of the data brews without trouble.
func _test_every_recipe() -> void:
	var count := 0
	for file in DirAccess.get_files_at("res://data/recipes"):
		var recipe := load("res://data/recipes/" + file.trim_suffix(".remap")) as RecipeData
		if recipe == null:
			continue
		var sim := _fight(recipe)
		_fill(sim, recipe.order)
		if sim.recipes.seal() and sim.recipes.pending().get("recipe") == recipe and sim.recipes.brew() and sim.recipes.slot.is_empty():
			count += 1
	t.check(count == 50, "all 50 recipes brew: %d" % count)
