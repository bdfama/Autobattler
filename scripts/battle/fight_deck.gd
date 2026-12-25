class_name FightDeck
extends RefCounted
## Hand, draw pile and energy of one fight. Pure rules without a screen: the battle screen and
## the balance bot use the same ones.
## The hand stays. During the planning cards are played with pay() or put in the recipe slot with
## take(), for free. end_turn() only throws away the curses (they struck when drawn), new_hand() at
## the next turn start draws `hand_size` more, up to `rules.max_hand_size`.

var rules: GameRules
var rng: RandomNumberGenerator
var hand: Array[CardInstance] = []
var pile: Array[CardInstance] = []
## Played and thrown away; shuffled back in when the pile runs out.
var discard: Array[CardInstance] = []
## Cards that belong to the fight, not to the deck (the bond card): they stay in the hand, take no
## place and are never thrown away.
var kept: Array[CardInstance] = []
## Extra cards of worn skills, see set_granted().
var granted: Array[CardInstance] = []
var energy: int = 0
var energy_per_hand: int = 0
var hand_size: int = 0
## Hands drawn this fight.
var hands: int = 0
## The pile was refilled from the discard by the last draw.
var reshuffled: bool = false
## What the last new_hand() drew (the first hand too): only these curses strike now.
var last_drawn: Array[CardInstance] = []

## end_turn() was called; the energy gained since stays for the next turn.
var _ended: bool = false


func _init(p_rules: GameRules, cards: Array[CardInstance], p_hand_size: int, p_energy: int, p_rng: RandomNumberGenerator) -> void:
	rules = p_rules
	rng = p_rng
	hand_size = p_hand_size
	energy_per_hand = p_energy
	pile.assign(cards)
	_shuffle(pile)
	_deal()


## The turn ends: curses go to the discard, the other cards stay, energy is gone.
func end_turn() -> void:
	_discard_curses()
	energy = 0
	_ended = true


## The draw of a new turn.
func new_hand() -> void:
	if not _ended:
		_discard_curses()
		energy = 0
	_deal()


## No energy for any card that is left.
func is_spent() -> bool:
	return hand.all(func(c: CardInstance) -> bool: return kept.has(c) or not c.data.is_castable() or c.get_cost() > energy)


## The fight starts: energy spent in the preparation comes back.
func start() -> void:
	energy = mini(energy_per_hand, rules.max_energy)


## Every card you can still get this fight.
func all_cards() -> Array[CardInstance]:
	return hand + pile + discard


## Pays for a card and takes it out of the hand. The caller casts it and then calls put_away(),
## unless the card has left the deck.
func pay(card: CardInstance) -> bool:
	if not hand.has(card) or card.get_cost() > energy:
		return false
	energy -= card.get_cost()
	hand.erase(card)
	return true


## Takes a card out of the hand without paying or playing it, for the recipe slot.
func take(card: CardInstance) -> bool:
	if not hand.has(card):
		return false
	hand.erase(card)
	return true


## A card taken out for the recipe slot comes back.
func give_back(card: CardInstance) -> void:
	hand.append(card)


func put_away(card: CardInstance) -> void:
	discard.append(card)


func throw_away(card: CardInstance) -> void:
	if take(card):
		put_away(card)


func add_energy(amount: int) -> void:
	energy = clampi(energy + amount, 0, rules.max_energy)


## Extra cards on top of this hand; returns what was drawn.
func draw(count: int) -> Array[CardInstance]:
	var drawn: Array[CardInstance] = []
	reshuffled = false
	for i in count:
		if pile.is_empty() and not discard.is_empty():
			pile.append_array(discard)
			discard.clear()
			_shuffle(pile)
			reshuffled = true
		if pile.is_empty() or held() >= rules.max_hand_size:
			break
		var card: CardInstance = pile.pop_back()
		hand.append(card)
		drawn.append(card)
	return drawn


## Deck cards in the hand.
func held() -> int:
	return hand.filter(func(c: CardInstance) -> bool: return not kept.has(c)).size()


## `gone` was merged into `kept_card` before the fight. The merged card takes a place in the hand if
## either was there; a place that opens up is filled from the pile.
func merge(kept_card: CardInstance, gone: CardInstance) -> void:
	if hand.has(gone) and pile.has(kept_card):
		hand[hand.find(gone)] = kept_card
		pile.erase(kept_card)
	elif hand.has(gone):
		hand.erase(gone)
		draw(1)
	else:
		pile.erase(gone)


## The extra cards of worn skills (RunState.granted_cards) before the fight. One of every kind starts
## in the hand, on top of the draw; the others go in the pile. Cards no longer given leave.
func set_granted(cards: Array[CardInstance]) -> void:
	for card in granted:
		if not cards.has(card):
			hand.erase(card)
			pile.erase(card)
			discard.erase(card)
	var known := granted
	granted = cards.duplicate()
	var opened: Array[CardData] = []
	for card in granted:
		if known.has(card):
			continue
		if not opened.has(card.data) and held() < rules.max_hand_size:
			opened.append(card.data)
			hand.append(card)
		else:
			shuffle_in(card)
	if held() < hand_size:
		draw(hand_size - held())


func shuffle_in(card: CardInstance) -> void:
	pile.insert(rng.randi_range(0, pile.size()), card)


func _deal() -> void:
	hands += 1
	energy = mini(energy_per_hand + energy, rules.max_energy)
	_ended = false
	last_drawn = draw(hand_size)


func _discard_curses() -> void:
	for card in hand.duplicate():
		if not kept.has(card) and not card.data.is_castable():
			hand.erase(card)
			discard.append(card)


func _shuffle(cards: Array[CardInstance]) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept := cards[i]
		cards[i] = cards[j]
		cards[j] = kept
