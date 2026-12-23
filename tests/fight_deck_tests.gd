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
	t.check(not deck.advance(60.0), "a hand you can still play stays, and time gives no energy")
	t.check(deck.energy == 3, "no energy over time")
	for i in 3:
		var card := deck.hand[0]
		t.check(deck.pay(card), "a card can be paid")
		deck.put_away(card)
	t.check(deck.is_spent() and not deck.pay(deck.hand[0]), "with 3 cards played the energy is gone")
	t.check(not deck.advance(60.0), "leftovers wait until you choose")
	var slotted := deck.hand[0]
	t.check(deck.take(slotted) and not deck.discard.has(slotted), "a leftover can be taken for a recipe")
	deck.redraw()
	t.check(deck.advance(0.1) and deck.hand.size() == 5 and deck.energy == 3, "then the next hand comes with new energy")
	t.check(deck.discard.size() == 4 and deck.hands == 2, "the rest of the old hand is thrown away")
	deck.redraw()
	t.check(not deck.advance(2.0) and deck.advance(3.5), "a new hand can be asked for, after the pause")
	t.check(deck.reshuffled and deck.hand.size() == 5, "an empty pile is filled from the discard")
	t.check(deck.hand.size() + deck.pile.size() + deck.discard.size() == 11 and not deck.hand.has(slotted), "no card is lost or doubled")
	var bond := CardInstance.new(cards[0].data)
	deck.kept.append(bond)
	deck.hand.append(bond)
	deck.new_hand()
	t.check(deck.hand.has(bond) and deck.held() == 5 and not deck.discard.has(bond), "a bond card stays and takes no place")
