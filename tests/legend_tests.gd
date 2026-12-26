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
	t.check(card.data.effects[0].describe(0).ends_with("The enemies miss their turn."), "Stolen Hour text")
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
