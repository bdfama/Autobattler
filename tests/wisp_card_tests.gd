extends RefCounted
## The HaloWisp Legendaries (WispCards, HaloWispEffect). Part of tests/run_tests.gd.

const HIGH_HP := 100000
const Kind := HaloWispEffect.Kind

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("HaloWisp cards")
	_test_drunk()
	_test_drunk_wins()
	_test_drunk_never()
	_test_adhd()
	_test_saint()
	_test_charm()
	_test_charm_refused()
	_test_charm_wins_and_rounds()
	_test_same_seed()
	_test_bot()
	_test_every_spell()


# ---------------------------------------------------------------- helpers

func _wisp(kind: HaloWispEffect.Kind) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_wisp"
	data.display_name = "Test Wisp"
	data.kind = CardData.Kind.SPELL
	data.element = CardData.Element.LIGHT
	data.combo_type = CardData.ComboType.BRIDGE
	data.cost = 1
	data.fixed_level = true
	data.once_per_run = kind == Kind.SEXY
	var effect := HaloWispEffect.new()
	effect.kind = kind
	data.effects = [effect]
	return CardInstance.new(data)


func _spell(id: StringName, amount: int = 5, target: Effect.Target = Effect.Target.ALL_ENEMIES) -> CardData:
	var data := CardData.new()
	data.id = id
	data.display_name = String(id)
	data.kind = CardData.Kind.SPELL
	data.element = CardData.Element.FIRE
	data.cost = 2
	var hit := DamageEffect.new()
	hit.amount = amount
	hit.strip_block = true
	hit.target = target
	data.effects = [hit]
	return data


func _sim(encounter: StringName = &"slimes", heroes: int = 1, seed_value: int = 3, next: StringName = &"") -> BattleSim:
	var team: Array = []
	if heroes > 0:
		team.append(t._hero(String(t._class_heroes()[0].id), Vector2i(2, 5), 2))
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, team, t.lib.encounters[encounter], 4, [] as Array[RelicData], seed_value)
	if next != &"":
		sim.use_next_round(t.lib.encounters[next])
	sim.start()
	sim.take_events()
	return sim


func _deck(sim: BattleSim, count: int = 12) -> FightDeck:
	var cards: Array[CardInstance] = []
	for i in count:
		cards.append(CardInstance.new(_spell(StringName("plain_%d" % i))))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var deck := FightDeck.new(sim.rules, cards, 6, 3, rng, 0, 10)
	deck.bind(sim)
	return deck


func _finish_turn(sim: BattleSim) -> Array[Dictionary]:
	sim.end_turn()
	var events: Array[Dictionary] = []
	while not sim.finished and not sim.planning:
		events.append_array(sim.step())
	return events


func _stages(events: Array) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == "halowisp").map(
			func(e: Dictionary) -> StringName: return e["stage"])


func _sturdy(sim: BattleSim) -> void:
	for unit in sim.living(BattleSim.Team.ENEMY) + sim.living(BattleSim.Team.PLAYER):
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP


func _wipe(sim: BattleSim, but: BattleUnit = null) -> void:
	for unit in sim.living(BattleSim.Team.ENEMY):
		for blow in 20:
			if unit != but and unit.is_alive():
				sim.lose_hp(unit, 1000000, "Test")


# ---------------------------------------------------------------- drunk

func _test_drunk() -> void:
	var sim := _sim()
	_sturdy(sim)
	sim.wisp_cards.pool = [_spell(&"zap")] as Array[CardData]
	var wisp := _wisp(Kind.DRUNK)
	var mult: float = sim.mult.value() + sim.outlook(wisp)["gain"]
	var hp := sim.living(BattleSim.Team.ENEMY)[0].hp
	t.check(sim.play_spell(wisp), "drunk is played")
	var events := sim.take_events()
	t.check(_stages(events) == [&"arrive", &"cast"], "arrives and casts at once")
	t.check(sim.living(BattleSim.Team.ENEMY)[0].hp < hp, "the spell hits")
	t.check(is_equal_approx(sim.mult.value(), mult) and sim.counts.cards_this_turn == 1 and sim.wisp_cards.drunk_turns == 2, "no card of its own, no Mult")
	t.check(not sim.nothing_left_to_do([] as Array[CardInstance]), "still something to do")
	t.check(_stages(_finish_turn(sim)) == [&"cast"], "casts in turn 2")
	t.check(_stages(_finish_turn(sim)) == [&"cast", &"leave"], "casts in turn 3 and leaves")
	t.check(_stages(_finish_turn(sim)).is_empty() and sim.wisp_cards.drunk_turns == 0, "gone")
	sim.play_spell(_wisp(Kind.DRUNK))
	sim.play_spell(_wisp(Kind.DRUNK))
	t.check(sim.wisp_cards.drunk_turns == 4, "turns add up")


func _test_drunk_wins() -> void:
	var sim := _sim()
	sim.wisp_cards.pool = [_spell(&"nuke", 100000)] as Array[CardData]
	sim.play_spell(_wisp(Kind.DRUNK))
	t.check(sim.finished and sim.winner == "player", "a drunk spell wins while planning")
	sim = _sim(&"slimes", 1, 3, &"slimes")
	sim.wisp_cards.pool = [_spell(&"nuke", 100000)] as Array[CardData]
	sim.play_spell(_wisp(Kind.DRUNK))
	t.check(not sim.finished and sim.round == 2 and sim.wisp_cards.drunk_turns == 2, "round 2 comes and it goes on")
	_finish_turn(sim)
	t.check(sim.finished and sim.winner == "player", "and it wins round 2")


func _test_drunk_never() -> void:
	var sim := _sim()
	var bad := _spell(&"bad")
	var cost := HpCostEffect.new()
	cost.target = Effect.Target.YOU
	bad.effects = [cost]
	var wisp := _wisp(Kind.DRUNK)
	sim.wisp_cards.pool = [bad, _wisp(Kind.SAINT).data] as Array[CardData]
	var hp := sim.commander.hp
	sim.play_spell(wisp)
	t.check(sim.commander.hp == hp and _stages(sim.take_events()) == [&"arrive"], "no HaloWisp card and none that costs HP")


# ---------------------------------------------------------------- adhd

func _test_adhd() -> void:
	var sim := _sim()
	_sturdy(sim)
	var deck := _deck(sim)
	deck.start()
	var wisp := _wisp(Kind.ADHD)
	deck.give_back(wisp)
	t.check(deck.pay(wisp), "adhd is paid")
	sim.play_spell(wisp)
	for event in sim.take_events():
		deck.wisp_event(event)
		deck.wisp_event(event)
	deck.put_away(wisp)
	var rolled: Array = deck.hand.map(func(c: CardInstance) -> int: return deck.cost_of(c))
	rolled.sort()
	t.check(rolled == [0, 0, 0, 1, 1, 2], "three 0, two 1, one 2: %s" % str(rolled))
	var later := deck.draw(1)
	t.check(later.size() == 1 and deck.cost_of(later[0]) == 2, "a card drawn later keeps its cost")
	deck.end_turn()
	_finish_turn(sim)
	deck.new_hand()
	t.check(deck.hand.all(func(c: CardInstance) -> bool: return deck.cost_of(c) == 2), "costs are back")


# ---------------------------------------------------------------- saint

func _test_saint() -> void:
	var sim := _sim()
	_sturdy(sim)
	var deck := _deck(sim)
	deck.start()
	sim.wisp_cards.pool = [_spell(&"zap")] as Array[CardData]
	var wisp := _wisp(Kind.SAINT)
	sim.wisp_cards.has_doubles = true
	deck.give_back(wisp)
	t.check(sim.card_refusal(wisp) != "" and not deck.pay(wisp) and not sim.play_spell(wisp), "refused with doubles")
	sim.wisp_cards.has_doubles = false
	var mult: float = sim.mult.value() + sim.outlook(wisp)["gain"]
	t.check(deck.pay(wisp) and sim.play_spell(wisp), "saint is played")
	for event in sim.take_events():
		deck.wisp_event(event)
	deck.put_away(wisp)
	t.check(is_equal_approx(sim.mult.value(), mult * 2.0), "Mult x2")
	var bridges := deck.loose.duplicate()
	t.check(deck.held() == deck.hand_limit and bridges.size() == deck.hand_limit - 6, "the hand is full")
	t.check(bridges.all(func(c: CardInstance) -> bool: return c.data.combo_type == CardData.ComboType.BRIDGE and deck.cost_of(c) == 0 and c.data.id == &"zap"), "free Bridges")
	var one: CardInstance = bridges[0]
	t.check(deck.pay(one) and sim.play_spell(one), "a Bridge is played")
	deck.put_away(one)
	deck.end_turn()
	t.check(deck.all_cards().all(func(c: CardInstance) -> bool: return not bridges.has(c)), "loose Bridges are gone")


# ---------------------------------------------------------------- charm

func _test_charm() -> void:
	for heroes in [0, 1]:
		var sim := _sim(&"slimes", heroes)
		_sturdy(sim)
		var deck := _deck(sim)
		deck.start()
		var wisp := _wisp(Kind.SEXY)
		deck.give_back(wisp)
		var mob := sim.card_picks(wisp)[0]
		var rng_state := sim.rng.state
		sim.outlook(wisp)
		DamagePreview.card(sim, wisp, BattleSim.NO_AIM, mob)
		t.check(sim.rng.state == rng_state and mob.team == BattleSim.Team.ENEMY, "a dry run changes nothing")
		t.check(deck.pay(wisp) and sim.play_spell(wisp, mob), "sexy is played")
		var events := sim.take_events()
		deck.put_away(wisp)
		t.check(mob.team == BattleSim.Team.PLAYER and not sim.living(BattleSim.Team.ENEMY).has(mob), "the mob changed sides")
		t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "card_gone" and e["card"] == wisp.uid)
				and not deck.all_cards().has(wisp), "once per run")
		t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "halowisp" and e["target"] == mob.id), "the event names the mob")
		var attacked := false
		for turn in 6:
			attacked = attacked or _finish_turn(sim).any(func(e: Dictionary) -> bool:
				return e["type"] == "attack" and e["unit"] == mob.id)
		t.check(attacked, "it attacks enemies (%d heroes)" % heroes)
		sim.lose_hp(mob, HIGH_HP * 10, "Test")
		t.check(not mob.is_alive() and not sim.finished, "it can die (%d heroes)" % heroes)


func _test_charm_refused() -> void:
	var sim := _sim(&"worldeater")
	var wisp := _wisp(Kind.SEXY)
	var boss: BattleUnit = sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.is_boss)[0]
	t.check(not sim.card_picks(wisp).has(boss) and not sim.play_spell(wisp, boss), "a boss is refused")
	sim = _sim(&"golem_pair")
	var elite := sim.leader
	t.check(not sim.card_picks(wisp).has(elite) and not sim.play_spell(wisp, elite), "an Elite is refused")
	sim = _sim()
	_wipe(sim, sim.living(BattleSim.Team.ENEMY)[0])
	sim.living(BattleSim.Team.ENEMY)[0].is_boss = true
	t.check(sim.card_refusal(wisp) == "No mob to charm", "no mob: refused")


func _test_charm_wins_and_rounds() -> void:
	var sim := _sim()
	var last := sim.living(BattleSim.Team.ENEMY)[0]
	_wipe(sim, last)
	t.check(sim.play_spell(_wisp(Kind.SEXY)), "no focus picks a mob")
	t.check(sim.finished and sim.winner == "player", "the last mob charmed wins")
	sim = _sim(&"slimes", 1, 3, &"slimes")
	last = sim.living(BattleSim.Team.ENEMY)[0]
	_wipe(sim, last)
	sim.play_spell(_wisp(Kind.SEXY), last)
	t.check(not sim.finished and sim.round == 2 and last.team == BattleSim.Team.PLAYER and last.is_alive(), "it stays for round 2")


func _test_same_seed() -> void:
	var seen: Array[String] = []
	for i in 2:
		var sim := _sim(&"slimes", 1, 11)
		_sturdy(sim)
		var deck := _deck(sim)
		deck.start()
		sim.wisp_cards.pool = [_spell(&"a", 3, Effect.Target.RANDOM_ENEMY), _spell(&"b", 9, Effect.Target.ENEMY)] as Array[CardData]
		var log := ""
		for kind in [Kind.DRUNK, Kind.SAINT, Kind.ADHD]:
			sim.play_spell(_wisp(kind))
			for event in sim.take_events():
				deck.wisp_event(event)
				log += str(event) if event["type"] in ["halowisp", "damage", "fill_bridges"] else ""
		log += str(_finish_turn(sim).size()) + str(deck.hand.map(func(c: CardInstance) -> int: return deck.cost_of(c)))
		seen.append(log)
	t.check(seen[0] == seen[1], "same seed, same result")


func _test_bot() -> void:
	var sim := _sim()
	var deck := _deck(sim, 0)
	sim.wisp_cards.pool = [_spell(&"zap")] as Array[CardData]
	for kind in [Kind.DRUNK, Kind.ADHD, Kind.SAINT, Kind.SEXY]:
		deck.give_back(_wisp(kind))
	deck.start()
	BattleBot.play_turn(sim, deck)
	t.check(sim.cards_played >= 3 and not deck.hand.any(func(c: CardInstance) -> bool: return WispCards.is_wisp_card(c.data) and deck.cost_of(c) == 0), "the bot plays them: %d" % sim.cards_played)


## Every spell David can find or has, once through the drunk cast.
func _test_every_spell() -> void:
	var cast := 0
	var spells := 0
	for data: CardData in t.lib.cards.values():
		if data.shelved or not data.is_castable() or not data.fits_class(&"warrior") or WispCards.is_wisp_card(data):
			continue
		spells += 1
		var sim := _sim()
		_sturdy(sim)
		sim.wisp_cards.pool = [data] as Array[CardData]
		sim.play_spell(_wisp(Kind.DRUNK))
		cast += 1 if _stages(sim.take_events()).has(&"cast") else 0
		_finish_turn(sim)
	print("  drunk casts %d of %d spells" % [cast, spells])
	t.check(cast > 100, "most spells can be cast")
