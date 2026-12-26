extends RefCounted
## The Legendary cards of LegendEffect (LegendCards). Part of tests/run_tests.gd.

const BURN := BattleUnit.Status.BURN
const REGEN := BattleUnit.Status.REGEN
const WEAK := BattleUnit.Status.WEAK
const STRENGTH := BattleUnit.Status.STRENGTH
const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_stolen_hour()
	_test_stolen_growth()
	_test_deja_vu()
	_test_prism_night()
	_test_army()
	_test_texts()
	_test_reckoning()
	_test_shared_fate()
	_test_shared_bot()
	_test_bot()


func _sim(id: StringName = &"goblins", act: int = 1) -> BattleSim:
	var none: Array[RelicData] = []
	var heroes := [{"card": CardInstance.new(t.lib.cards[&"thorn_archer"]), "cell": Vector2i(3, 5)}]
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, heroes, t.lib.encounters[id], 10, none, 5, act)
	sim.start()
	return sim


func _card(kind: int = -1, element: int = FIRE, type: int = CardData.ComboType.BRIDGE, cost: int = 1) -> CardInstance:
	var data := CardData.new()
	data.id = &"legend" if kind >= 0 else &"plain"
	data.kind = CardData.Kind.SPELL
	data.combo_type = type as CardData.ComboType
	data.element = element as CardData.Element
	data.cost = cost
	var effects: Array[Effect] = []
	if kind >= 0:
		var effect := LegendEffect.new()
		effect.kind = kind as LegendEffect.Kind
		effects.append(effect)
		data.once_per_battle = kind != LegendEffect.Kind.PRISM_NIGHT
	data.effects = effects
	return CardInstance.new(data)


func _run_turn(sim: BattleSim) -> Array[Dictionary]:
	sim.end_turn()
	var events: Array[Dictionary] = []
	while not sim.finished and not sim.planning:
		events.append_array(sim.step())
	return events


func _test_stolen_hour() -> void:
	var sim := _sim()
	for unit in sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	foe.change_status(BURN, 5)
	foe.change_status(WEAK, 2)
	hero.change_status(REGEN, 3)
	foe.mana = foe.max_mana
	var cells := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> Vector2i: return u.cell)
	var mana := foe.mana
	sim._take_events()
	var card := _card(LegendEffect.Kind.STOLEN_HOUR)
	t.check(card.data.effects[0].describe(0).ends_with("The enemies miss their turn"), "Stolen Hour text")
	t.check(sim.play_spell(card), "Stolen Hour is played")
	var events := sim.take_events()
	t.check(events.filter(func(e: Dictionary) -> bool: return e["type"] == "end_turn_request").size() == 1, "it asks to end the turn")
	t.check(sim.card_refusal(_card()) == StolenHour.OVER, "nothing else is played")
	var plans := EnemyPlans.all(sim)
	t.check(plans.values().all(func(p: Dictionary) -> bool: return p["hits"] == 0 and p["skills"].is_empty()),
		"the plans show nothing")
	var turn := sim.turn
	events = _run_turn(sim)
	t.check(sim.turn == turn + 1 and not sim.legends.stolen.running, "the next turn is normal")
	t.check(not events.any(func(e: Dictionary) -> bool:
		return e["type"] in ["attack", "move", "jump", "skill"] and str(e.get("unit", e.get("source", ""))).begins_with("enemy")),
		"no enemy moves, attacks or casts")
	t.check(sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> Vector2i: return u.cell) == cells and foe.mana == mana,
		"no steps and no charge")
	t.check(hero.attacks_made > 0, "your heroes fight")
	t.check(foe.hp < foe.max_hp and foe.get_status(BURN) == 0 and foe.get_status(WEAK) == 1, "Burn ticks, Weak counts down")
	t.check(hero.get_status(REGEN) == 2, "Regen ticks")
	t.check(sim.card_refusal(_card()) == "", "cards again")
	# The deck gives up its hand once.
	var cards: Array[CardInstance] = [_card(), _card(), _card()]
	var deck := FightDeck.new(t.lib.rules, cards, 3, 3, RandomNumberGenerator.new())
	var request := {"type": "end_turn_request"}
	t.check(deck.wisp_event(request) and deck.hand.is_empty() and deck.discard.size() == 3, "the hand is given up")


func _test_stolen_growth() -> void:
	var sim := _sim(&"moth_empress")
	_run_turn(sim) # Turn 2: she has grown once.
	var boss := sim.boss_rules.boss
	var strength := boss.get_status(STRENGTH)
	sim.play_spell(_card(LegendEffect.Kind.STOLEN_HOUR))
	_run_turn(sim)
	t.check(strength > 0 and boss.get_status(STRENGTH) == strength, "the Moth Empress does not grow")
	_run_turn(sim)
	t.check(boss.get_status(STRENGTH) > strength, "and grows after that")


func _test_deja_vu() -> void:
	var sim := _sim()
	var deja := _card(LegendEffect.Kind.DEJA_VU)
	var first := _card()
	var second := _card(-1, WATER)
	var once := _card()
	once.data.once_per_battle = true
	var others: Array[CardInstance] = [_card(), _card(), _card()]
	var cards: Array[CardInstance] = [first, second, once, deja]
	cards.append_array(others)
	var deck := FightDeck.new(t.lib.rules, cards, 7, 9, RandomNumberGenerator.new(), 0, 10)
	deck.bind(sim)
	t.check(sim.card_refusal(deja) == DejaVu.NOTHING, "nothing played last turn")
	for card: CardInstance in [first, once, second]:
		t.check(deck.pay(card) and sim.play_spell(card), "play")
		deck.put_away(card)
	t.check(sim.card_refusal(deja) == DejaVu.NOTHING, "this turn does not count")
	_run_turn(sim)
	deck.end_turn()
	deck.new_hand()
	t.check(sim.card_refusal(deja) == "" and deck.pay(deja), "Déjà Vu can be played")
	sim._take_events()
	sim.play_spell(deja)
	for event in sim.take_events():
		deck.wisp_event(event)
	deck.put_away(deja)
	t.check(deck.hand == ([first, second] as Array[CardInstance]), "the cards of last turn, first played first: %d" % deck.hand.size())
	var all := deck.all_cards()
	t.check(all.size() == 5 and others.all(func(c: CardInstance) -> bool: return deck.pile.has(c) or deck.discard.has(c))
		and not all.has(once) and not all.has(deja), "nothing doubled, used cards stay gone")
	deck.hand_limit = 1
	deck.recall([first.uid, second.uid])
	t.check(deck.hand == ([first] as Array[CardInstance]) and deck.all_cards().size() == 5, "at most the hand limit")


func _test_prism_night() -> void:
	var sim := _sim()
	var mult := sim.mult
	sim.play_spell(_card(-1, FIRE, CardData.ComboType.CHAIN))
	t.check(mult.breaks(CardData.Element.EARTH), "normally Earth breaks Fire")
	var card := _card(LegendEffect.Kind.PRISM_NIGHT, CardData.Element.DARK)
	sim.play_spell(card)
	t.check(sim.legends.prism.active(sim), "active")
	var before := mult.value()
	var expected := mult.preview(CardData.Element.EARTH, 1)
	t.check(expected > before and not sim.outlook(_card(-1, CardData.Element.EARTH, CardData.ComboType.CHAIN))["breaks"], "preview")
	sim.play_spell(_card(-1, CardData.Element.EARTH, CardData.ComboType.CHAIN))
	t.check(is_equal_approx(mult.value(), expected) and mult.broken_combos == 0, "no break")
	mult.shatter()
	t.check(is_equal_approx(mult.value(), expected), "nothing breaks the Mult")
	sim.counts.on_died(sim.living(BattleSim.Team.ENEMY)[0], false, mult.prism)
	t.check(sim.counts.dark_kills == 1, "any death counts for Soul Rush")
	_run_turn(sim)
	t.check(sim.legends.prism.active(sim) and mult.prism, "and the next turn")
	_run_turn(sim)
	t.check(not sim.legends.prism.active(sim) and not mult.prism, "then over")


func _test_texts() -> void:
	for id: StringName in [&"stolen_hour", &"deja_vu", &"prism_night", &"army_of_the_fallen", &"reckoning", &"shared_fate"]:
		var text: String = t.lib.cards[id].build_description(1)
		t.check(not text.contains("..") and text.ends_with("."), "%s ends with one period: %s" % [id, text])


func _test_army() -> void:
	var sim := _sim()
	var card := _card(LegendEffect.Kind.ARMY, CardData.Element.EARTH, CardData.ComboType.CHAIN, 2)
	t.check(sim.card_refusal(card) == "Nobody has fallen yet" and sim.legends.army.count(sim) == 0, "nobody fell")
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	sim.lose_hp(foe, 100000, "Test")
	sim.lose_hp(hero, 100000, "Test")
	t.check(sim.legends.army.count(sim) == 2 and sim.card_refusal(card) == "", "both sides count")
	sim.play_spell(card)
	var spirits := sim.units.filter(func(u: BattleUnit) -> bool: return u.summoned and u.is_alive())
	t.check(spirits.size() == 2 and not hero.is_alive() and sim._fallen.has(hero), "two Spirits, the hero stays fallen")
	sim.lose_hp(spirits[0], 100000, "Test")
	t.check(sim.legends.army.count(sim) == 2, "Spirits do not count")
	for i in 10:
		var unit := BattleUnit.new()
		unit.data = foe.data
		sim.legends.army.note(unit)
	t.check(sim.legends.army.count(sim) == 8, "at most 8")
	sim.legends.army.play(sim, 0)
	t.check(sim.wisp_cards.summons(sim).moves.spirit_count() == 8, "the Spirit cap holds")


func _test_bot() -> void:
	var sim := _sim()
	var hour := _card(LegendEffect.Kind.STOLEN_HOUR, CardData.Element.LIGHT, CardData.ComboType.BRIDGE, 2)
	var hand: Array[CardInstance] = [hour]
	t.check(BattleBot.pick_card(sim, hand, 6) == null, "Stolen Hour waits while energy is left")
	t.check(BattleBot.pick_card(sim, hand, 2) == hour, "and goes when it is spent")
	var cards: Array[CardInstance] = [hour]
	var deck := FightDeck.new(t.lib.rules, cards, 1, 2, RandomNumberGenerator.new())
	var turn := sim.turn
	BattleBot.play_turn(sim, deck)
	while not sim.finished and not sim.planning:
		sim.step()
	t.check(sim.turn == turn + 1 and deck.hand.is_empty(), "the bot ends the turn")


func _test_reckoning() -> void:
	var sim := _sim()
	var foes := sim.living(BattleSim.Team.ENEMY)
	for foe in foes:
		foe.max_hp = 100000
		foe.hp = 100000
		foe.block = 0
		foe.statuses.clear()
	var card := _card(LegendEffect.Kind.RECKONING, CardData.Element.LIGHT, CardData.ComboType.DETONATE, 2)
	t.check(sim.card_refusal(card) == "No status on any enemy", "nothing to reckon")
	sim.add_status(foes[0], BURN, 4)
	sim.add_status(foes[0], BattleUnit.Status.POISON, 2)
	sim.add_status(foes[0], BattleUnit.Status.STUN, 2)
	sim.add_status(foes[1], WEAK, 3)
	foes[1].change_status(STRENGTH, 2)
	t.check(sim.card_refusal(card) == "", "playable")
	var hits := sim.legends.reckoning.hits(sim)
	t.check(hits.size() == 2 and hits[0]["amount"] == 60.0 and hits[1]["amount"] == 20.0, "20 per different status")
	var preview := DamagePreview.card(sim, card)
	t.check(preview.size() == 2 and foes[0].get_status(BURN) == 4 and foes[0].hp == 100000, "the preview changes nothing")
	var other := foes[2] if foes.size() > 2 else null
	sim.play_spell(card)
	for i in 2:
		var lost: int = 100000 - foes[i].hp
		t.check(lost > 0 and lost == preview[foes[i].id]["lost"], "hit as previewed: %d / %d" % [lost, preview[foes[i].id]["lost"]])
	t.check(foes[0].get_status(BURN) == 0 and foes[0].get_status(BattleUnit.Status.POISON) == 0 and foes[0].stun_ticks == 0
		and foes[1].get_status(WEAK) == 0 and foes[1].get_status(STRENGTH) == 2, "only those statuses go")
	t.check(other == null or other.hp == 100000, "an enemy without a status is not hit")


func _test_shared_fate() -> void:
	var sim := _sim()
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var david := sim.commander
	var shared := sim.legends.shared
	hero.max_hp = 1000
	hero.hp = 100
	david.max_hp = 1000
	david.hp = 100
	hero.block = 0
	david.block = 0
	var card := _card(LegendEffect.Kind.SHARED_FATE, WATER, CardData.ComboType.BRIDGE, 2)
	t.check(sim.card_picks(card) == ([hero] as Array[BattleUnit]) and not DavidTarget.takes(card.data), "a hero is clicked")
	sim.gain_block(david)
	t.check(hero.block == 0, "nothing before the card")
	sim.play_spell(card, hero)
	t.check(shared.hero(sim) == hero, "linked")
	sim.gain_block(david)
	t.check(david.block == 2 and hero.block == 1, "Block goes over")
	for i in 4:
		sim.gain_block(hero)
	t.check(hero.block == sim.rules.max_block and david.block == sim.rules.max_block, "at most 3")
	ShieldRules.give(sim, david, 14)
	t.check(david.shield == 14 and hero.shield == 10, "the shown Shield: %d" % hero.shield)
	ShieldRules.give(sim, hero, 10)
	t.check(hero.shield == 20 and david.shield == 28, "and back once: %d / %d" % [hero.shield, david.shield])
	sim.heal(hero, 10)
	t.check(hero.hp == 110 and david.hp == 114, "a heal in the shown number: %d / %d" % [hero.hp, david.hp])
	sim.add_status(david, BattleUnit.Status.THORNS, 2)
	sim.add_status(hero, REGEN, 2)
	sim.add_status(hero, STRENGTH, 2)
	t.check(hero.get_status(BattleUnit.Status.THORNS) == 2 and david.get_status(REGEN) == 2 and david.get_status(STRENGTH) == 0,
		"Thorns and Regen go over, Strength does not")
	hero.hp = 100
	david.hp = 100
	hero.hp_regen = 0.0
	sim._turn_statuses(hero)
	sim._turn_statuses(david)
	var tick := 2 * BattleUnit.REGEN_POWER
	t.check(hero.hp == 100 + tick and david.hp == 100 + tick, "a Regen tick is not passed on: %d / %d" % [hero.hp, david.hp])
	sim.lose_hp(hero, 100000, "Test")
	var block := david.block
	david.block = 0
	sim.gain_block(david)
	t.check(shared.hero(sim) == null and hero.block <= block and david.block == 1, "the link ends with the hero")


func _test_shared_bot() -> void:
	var sim := _sim()
	var shared := _card(LegendEffect.Kind.SHARED_FATE, WATER, CardData.ComboType.BRIDGE, 2)
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var hand: Array[CardInstance] = [shared]
	t.check(BattleBot.pick_card(sim, hand, 3) == shared and BattleBot.pick_focus(sim, shared) == hero, "the bot links early")
	sim.play_spell(shared, hero)
	t.check(BattleBot.pick_card(sim, hand, 3) == null, "once is enough")
	var reckon := _card(LegendEffect.Kind.RECKONING, CardData.Element.LIGHT, CardData.ComboType.DETONATE, 2)
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.statuses.clear()
		foe.change_status(BURN, 1)
		foe.change_status(WEAK, 1)
		foe.change_status(BattleUnit.Status.SHOCK, 1)
	t.check(sim.legends.reckoning.bot_wants(sim, reckon), "a big Reckoning")
