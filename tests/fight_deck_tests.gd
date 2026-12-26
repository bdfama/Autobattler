extends RefCounted
## A hand that stays, 5 new cards and 3 energy per turn (FightDeck).

var t ## The test run: check().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Fight deck")
	var rules := GameRules.new()
	var cards: Array[CardInstance] = []
	for i in 12:
		var data := CardData.new()
		data.kind = CardData.Kind.SPELL
		data.cost = 1
		cards.append(CardInstance.new(data))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var deck := FightDeck.new(rules, cards, 5, 3, rng)
	t.check(deck.hand.size() == 5 and deck.energy == 3 and deck.pile.size() == 7, "a hand is 5 cards with 3 energy")
	t.check(deck.energy == 3, "energy comes with the hand")
	for i in 3:
		var card := deck.hand[0]
		t.check(deck.pay(card), "a card can be paid")
		deck.put_away(card)
	t.check(deck.is_spent() and not deck.pay(deck.hand[0]), "with 3 cards played the energy is gone")
	var slotted := deck.hand[0]
	t.check(deck.take(slotted) and not deck.discard.has(slotted), "a leftover can be taken for a recipe")
	var held := deck.hand.duplicate()
	deck.end_turn()
	t.check(deck.hand == held and deck.energy == 0 and deck.discard.size() == 3, "the turn ends: the hand stays")
	deck.new_hand()
	t.check(deck.hand.size() == 5 and deck.last_drawn.size() == 4 and deck.energy == 3 and deck.hands == 2
		and not deck.last_drawn.has(held[0]), "drawn up to 5 and only those are new")
	deck.end_turn()
	deck.new_hand()
	t.check(deck.hand.size() == 5 and deck.last_drawn.is_empty(), "a kept hand of 5 draws nothing")
	t.check(deck.hand.size() + deck.pile.size() + deck.discard.size() == 11 and not deck.hand.has(slotted), "no card is lost or doubled")
	t.check(deck.draw(2).is_empty(), "draw effects obey the maximum")
	deck.give_back(slotted)
	t.check(deck.hand.has(slotted) and deck.hand.size() == 6, "a card back from the slot is never lost")
	deck.new_hand()
	t.check(deck.hand.size() == 6 and deck.last_drawn.is_empty(), "an overfull hand draws nothing")
	_test_limit(rules, cards, rng)
	_test_run_limit()
	_test_no_endless_turn(rules, cards, rng)

	var hex := CardData.new()
	hex.kind = CardData.Kind.CURSE
	var curse := CardInstance.new(hex)
	deck = FightDeck.new(rules, [curse] as Array[CardInstance], 5, 3, rng)
	deck.end_turn()
	t.check(deck.hand.is_empty() and deck.discard == [curse], "a curse struck when drawn and is thrown away")
	var bond := CardInstance.new(cards[0].data)
	deck.kept.append(bond)
	deck.hand.append(bond)
	deck.end_turn()
	deck.new_hand()
	t.check(deck.hand.has(bond) and deck.held() == 1 and not deck.discard.has(bond), "a bond card stays and takes no place")
	_test_merge(rules, rng)


## A card played this turn comes back from the next turn on, so no turn goes on forever.
func _test_no_endless_turn(rules: GameRules, cards: Array[CardInstance], rng: RandomNumberGenerator) -> void:
	var deck := FightDeck.new(rules, cards.slice(0, 5), 5, 5, rng)
	var first := deck.hand[0]
	deck.pay(first)
	deck.put_away(first)
	t.check(deck.draw(1).is_empty() and deck.discard == [first] and not deck.reshuffled, "a card played this turn is not drawn again")
	deck.end_turn()
	deck.new_hand()
	t.check(deck.hand.has(first) and deck.reshuffled, "the next turn it is")


## A higher limit keeps what it drew; a granted card in a full hand takes the place of a drawn one.
func _test_limit(rules: GameRules, cards: Array[CardInstance], rng: RandomNumberGenerator) -> void:
	var deck := FightDeck.new(rules, cards, 5, 3, rng, 0, 8)
	deck.end_turn()
	deck.new_hand()
	t.check(deck.held() == 8 and deck.last_drawn.size() == 3, "a limit of 8 holds 8")
	deck = FightDeck.new(rules, cards, 5, 3, rng)
	var data := CardData.new()
	data.kind = CardData.Kind.SPELL
	var extra := CardInstance.new(data)
	deck.set_granted([extra] as Array[CardInstance])
	t.check(deck.held() == 5 and deck.hand.has(extra) and deck.last_drawn.size() == 4, "a granted card starts in a full hand")
	var all := deck.all_cards()
	t.check(all.size() == cards.size() + 1 and cards.all(func(c: CardInstance) -> bool: return all.has(c)), "no card is lost")


## The limit of the run: 5, with Deep Pockets 8, a draw bonus raises it too.
func _test_run_limit() -> void:
	var run: Node = t.root.get_node("RunState")
	run.start_run(t.lib.classes[&"warrior"], 1)
	run.relics.clear()
	t.check(run.hand_limit() == 5 and run.hand_size() == 5 and run.fight_deck().hand_limit == 5, "hand limit 5")
	run.relics.assign([t.lib.relics[&"lucky_charm"]])
	t.check(run.hand_limit() == 6 and run.hand_size() == 6, "a draw bonus gives 6")
	run.relics.assign([t.lib.relics[&"deep_pockets"]])
	t.check(run.hand_limit() == 8 and run.hand_size() == 5 and run.fight_deck().hand_limit == 8, "Deep Pockets holds 8")
	run.relics.append(t.lib.relics[&"lucky_charm"])
	t.check(run.hand_limit() == 8, "never above 8")
	t.check(t.lib.relics[&"deep_pockets"].build_description().contains("8 cards instead of 5"), "Deep Pockets says so")
	run.relics.clear()


## A merge just before the fight: the hand stays full and the merged card is in it once.
func _test_merge(rules: GameRules, rng: RandomNumberGenerator) -> void:
	var cards: Array[CardInstance] = []
	for i in 12:
		cards.append(CardInstance.new(CardData.new()))
	var deck := FightDeck.new(rules, cards, 5, 3, rng)
	var kept := deck.hand[0]
	var gone := deck.hand[1]
	deck.merge(kept, gone)
	t.check(deck.hand.size() == 5 and deck.hand.has(kept) and not deck.all_cards().has(gone), "both in the hand: a new card comes in")
	var waiting := deck.pile[0]
	gone = deck.hand[1]
	deck.merge(waiting, gone)
	t.check(deck.hand.size() == 5 and deck.hand[1] == waiting and not deck.pile.has(waiting) and not deck.all_cards().has(gone),
		"it takes the place of the other")
	gone = deck.pile[0]
	deck.merge(waiting, gone)
	t.check(deck.hand.size() == 5 and deck.all_cards().size() == 9, "one from the pile just leaves")
