extends RefCounted
## Hands of 5 with 3 energy (FightDeck).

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
	deck.end_turn()
	t.check(deck.hand.is_empty() and deck.energy == 0 and deck.discard.size() == 4, "the turn ends: the rest is thrown away")
	deck.new_hand()
	t.check(deck.hand.size() == 5 and deck.energy == 3 and deck.hands == 2 and deck.discard.size() == 4, "a new hand with new energy")
	deck.end_turn()
	deck.draw(1)
	deck.add_energy(1)
	deck.new_hand()
	t.check(deck.hand.size() == 6 and deck.energy == 4, "what comes in during the turn stays for the next hand")
	t.check(deck.reshuffled, "an empty pile is filled from the discard")
	deck.end_turn()
	deck.new_hand()
	t.check(deck.hand.size() + deck.pile.size() + deck.discard.size() == 11 and not deck.hand.has(slotted), "no card is lost or doubled")
	var bond := CardInstance.new(cards[0].data)
	deck.kept.append(bond)
	deck.hand.append(bond)
	deck.new_hand()
	t.check(deck.hand.has(bond) and deck.held() == 5 and not deck.discard.has(bond), "a bond card stays and takes no place")
	_test_merge(rules, rng)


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
