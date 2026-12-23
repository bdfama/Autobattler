class_name FightDeck
extends RefCounted
## Hand, draw pile and energy of one fight. Pure rules without a screen: the battle screen and
## the balance bot use the same ones.
## A hand is drawn together with `energy_per_hand` energy, and nothing else fills it up. Cards you
## cannot pay stay until you choose: throw them away with redraw(), or put them in the recipe slot
## with take(). The next hand comes when the hand is empty or given up, at least
## `rules.hand_seconds` after the last one.

var rules: GameRules
var rng: RandomNumberGenerator
var hand: Array[CardInstance] = []
var pile: Array[CardInstance] = []
## Played and thrown away; shuffled back in when the pile runs out.
var discard: Array[CardInstance] = []
## Cards that belong to the fight, not to the deck (the bond card): they stay in the hand, take no
## place and are never thrown away.
var kept: Array[CardInstance] = []
var energy: int = 0
var energy_per_hand: int = 0
var hand_size: int = 0
## Hands drawn this fight.
var hands: int = 0
## The pile was refilled from the discard by the last draw.
var reshuffled: bool = false

var _age: float = 0.0 ## Fight seconds since this hand came.
var _redraw: bool = false


func _init(p_rules: GameRules, cards: Array[CardInstance], p_hand_size: int, p_energy: int, p_rng: RandomNumberGenerator) -> void:
	rules = p_rules
	rng = p_rng
	hand_size = p_hand_size
	energy_per_hand = p_energy
	pile.assign(cards)
	_shuffle(pile)
	_deal()


## Moves the fight clock; true when a new hand has just come.
func advance(seconds: float) -> bool:
	_age += seconds
	if not is_new_hand_coming() or seconds_left() > 0.0:
		return false
	new_hand()
	return true


## No energy for any card that is left: time to throw them away or slot them.
func is_spent() -> bool:
	return hand.all(func(c: CardInstance) -> bool: return kept.has(c) or not c.data.is_castable() or c.get_cost() > energy)


## True once this hand is over and only the pause between two hands is left.
func is_new_hand_coming() -> bool:
	return _redraw or not hand.any(func(c: CardInstance) -> bool: return c.data.is_castable() and not kept.has(c))


## The rest of the pause between two hands, in fight seconds.
func seconds_left() -> float:
	return maxf(rules.hand_seconds - _age, 0.0)


## The player gives up the rest of this hand and its energy; the next one comes after the pause.
func redraw() -> void:
	_redraw = true


func new_hand() -> void:
	for card in hand.duplicate():
		if not kept.has(card):
			hand.erase(card)
			discard.append(card)
	_deal()


## The fight starts: energy spent in the preparation comes back and the pause starts counting.
func start() -> void:
	energy = mini(energy_per_hand, rules.max_energy)
	_age = 0.0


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


func shuffle_in(card: CardInstance) -> void:
	pile.insert(rng.randi_range(0, pile.size()), card)


func _deal() -> void:
	hands += 1
	energy = mini(energy_per_hand, rules.max_energy)
	_age = 0.0
	_redraw = false
	draw(hand_size)


func _shuffle(cards: Array[CardInstance]) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept := cards[i]
		cards[i] = cards[j]
		cards[j] = kept
