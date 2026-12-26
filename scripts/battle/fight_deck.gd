class_name FightDeck
extends RefCounted
## Hand, draw pile and energy of one fight. Pure rules without a screen: the battle screen and
## the balance bot use the same ones.
## The hand stays. During the planning cards are played with pay() or put in the recipe slot with
## take(), for free. new_hand() at the next turn start draws `hand_size` more, up to `hand_limit`.
## A curse with effects strikes when drawn: the caller calls sim.trigger_curse() and then put_curse_away().
## One without (Dead Weight) stays and takes a place, at most `rules.max_idle_curses` of them.

var rules: GameRules
var rng: RandomNumberGenerator
var hand: Array[CardInstance] = []
var pile: Array[CardInstance] = []
## Played and thrown away; shuffled back in when the pile runs out.
var discard: Array[CardInstance] = []
## Played this turn: these stay in the discard until the next turn, so no turn goes on forever.
var played: Array[CardInstance] = []
## Cards that belong to the fight, not to the deck (the bond card): they stay in the hand, take no
## place and are never thrown away.
var kept: Array[CardInstance] = []
## Bridges of Saint HaloWisp: gone when played or at the end of the turn, never in discard or pile.
var loose: Array[CardInstance] = []
## Extra cards of worn skills, see set_granted().
var granted: Array[CardInstance] = []
var energy: int = 0
var energy_per_hand: int = 0
var hand_size: int = 0
## Most deck cards the hand holds.
var hand_limit: int = 0
## Hands drawn this fight.
var hands: int = 0
## The pile was refilled from the discard by the last draw.
var reshuffled: bool = false
## What the last new_hand() drew (the first hand too): only these curses strike now.
var last_drawn: Array[CardInstance] = []

## The fight, for what a boss or an Epic does to the hand (bind()).
var _sim_ref: WeakRef
## Cards fewer than `hand_size` in the first hand.
var _first_less: int = 0
## end_turn() was called; the energy gained since stays for the next turn.
var _ended: bool = false
## CARDs of heroes that fell.
var _buried: Array[CardInstance] = []


func _init(p_rules: GameRules, cards: Array[CardInstance], p_hand_size: int, p_energy: int, p_rng: RandomNumberGenerator,
		draw_less: int = 0, p_hand_limit: int = 0) -> void:
	rules = p_rules
	rng = p_rng
	hand_size = maxi(p_hand_size, 1) # Relics can take cards away, never all of them.
	hand_limit = p_hand_limit if p_hand_limit > 0 else rules.max_hand_size
	energy_per_hand = p_energy
	_first_less = draw_less
	pile.assign(cards)
	_shuffle(pile)
	_deal()


## Ties the deck to the fight: from now on cost, refusals and the size of a new hand follow its bans and
## tricks. Call it before start() of the sim or in its first turn (again does nothing); a first hand that is
## too big gives back what came last, one that is too small is filled up. `draw_less` of new() avoids both.
func bind(sim: BattleSim) -> void:
	if _sim() == sim:
		return
	_sim_ref = weakref(sim)
	sim.wisp_cards.hand_limit = hand_limit
	if hands != 1 or sim.turn != 1:
		return
	var change := _draw_less() - _first_less
	_first_less += change
	if change < 0:
		last_drawn.append_array(draw(-change))
	while change > 0 and not last_drawn.is_empty():
		change -= 1
		var card: CardInstance = last_drawn.pop_back()
		if hand.has(card):
			hand.erase(card)
			pile.append(card)


## What the card costs now.
func cost_of(card: CardInstance) -> int:
	return card.get_cost() + (_sim().extra_cost(card) if _sim() != null else 0)


## Why it can't be played whatever the energy; "" when it can.
func refusal(card: CardInstance) -> String:
	return _sim().card_refusal(card) if _sim() != null else ""


## The turn ends: the cards stay, energy is gone.
func end_turn() -> void:
	_end_loose()
	energy = 0
	_ended = true


## The draw of a new turn.
func new_hand() -> void:
	if not _ended:
		_end_loose()
		energy = 0
	_deal()


## No card that is left can be played or paid.
func is_spent() -> bool:
	return hand.all(func(c: CardInstance) -> bool: return kept.has(c) or not c.data.is_castable() \
			or refusal(c) != "" or cost_of(c) > energy)


## The fight starts: energy spent in the preparation comes back.
func start() -> void:
	energy = mini(energy_per_hand, rules.max_energy)


## Every card you can still get this fight.
func all_cards() -> Array[CardInstance]:
	return hand + pile + discard


## Pays for a card and takes it out of the hand. The caller casts it and then calls put_away(),
## unless the card has left the deck.
func pay(card: CardInstance) -> bool:
	var cost := cost_of(card)
	if not hand.has(card) or cost > energy or refusal(card) != "":
		return false
	energy -= cost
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
	if card.data.moves.any(func(m: HeroMoveData) -> bool: return m.is_ultimate()):
		return # Once per fight.
	if loose.has(card) or (card.data.once_per_run and (_sim() == null or _sim().wisp_cards.is_gone(card))):
		return
	if card.data.once_per_battle:
		return # Gone until the next fight.
	discard.append(card)
	played.append(card)


## A curse that has struck leaves the hand for the discard; call it after sim.trigger_curse() for every
## drawn curse. A curse without effects stays, so does anything that is no curse.
func put_curse_away(card: CardInstance) -> void:
	if card.data.kind != CardData.Kind.CURSE or _is_idle_curse(card) or not hand.has(card):
		return
	hand.erase(card)
	discard.append(card)
	played.append(card) # Not drawn again this turn.


## A curse that does nothing but take a place.
func _is_idle_curse(card: CardInstance) -> bool:
	return card.data.kind == CardData.Kind.CURSE and card.data.effects.all(func(e: Effect) -> bool: return e == null)


## The sim asked for a played card back in the hand (event "return_card"): that card, or any CARD of
## that hero. Returns it, or null when there is none or the hand is full.
func return_card(event: Dictionary) -> CardInstance:
	if held() >= hand_limit:
		return null
	for card in discard:
		if card.uid == event["card"] or (card.hero != null and card.hero.uid == event["hero"]):
			discard.erase(card)
			hand.append(card)
			return card
	return null


## CARDs of fallen heroes leave the deck; they come back with the hero.
func _bury() -> void:
	var sim := _sim()
	if sim == null:
		return
	for card in _buried.duplicate():
		if sim.unit_of(card) != null:
			_buried.erase(card)
			shuffle_in(card)
	for cards: Array[CardInstance] in [hand, pile, discard]:
		for card in cards.duplicate():
			if card.hero != null and sim.unit_of(card) == null:
				cards.erase(card)
				_buried.append(card)


func throw_away(card: CardInstance) -> void:
	if take(card):
		put_away(card)


func add_energy(amount: int) -> void:
	energy = clampi(energy + amount, 0, rules.max_energy)


## Extra cards on top of this hand; returns what was drawn. An idle curse over the maximum goes to the
## discard and another card is drawn for it.
func draw(count: int) -> Array[CardInstance]:
	var drawn: Array[CardInstance] = []
	var skipped: Array[CardInstance] = [] # Aside until the draw is done, so it can't come round again.
	var idle := hand.filter(_is_idle_curse).size()
	reshuffled = false
	while drawn.size() < count and held() < hand_limit:
		if pile.is_empty():
			var back := discard.filter(func(c: CardInstance) -> bool: return not played.has(c))
			if not back.is_empty():
				pile.append_array(back)
				discard.assign(discard.filter(func(c: CardInstance) -> bool: return played.has(c)))
				_shuffle(pile)
				reshuffled = true
		if pile.is_empty():
			break
		var card: CardInstance = pile.pop_back()
		if _is_idle_curse(card):
			if idle >= rules.max_idle_curses:
				skipped.append(card)
				continue
			idle += 1
		hand.append(card)
		drawn.append(card)
	discard.append_array(skipped)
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
## in the hand, on top of the draw (in a full hand instead of a drawn card); the others go in the pile.
## Cards no longer given leave.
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
		if card.hero != null:
			_mix_in(card)
			continue
		if not opened.has(card.data) and _open_place():
			opened.append(card.data)
			hand.append(card)
		else:
			shuffle_in(card)
	if held() < hand_size - _first_less:
		draw(hand_size - _first_less - held())


## Room for one more card: in a full hand the last drawn deck card goes back in the pile.
func _open_place() -> bool:
	if held() < hand_limit:
		return true
	for i in range(hand.size() - 1, -1, -1):
		var out := hand[i]
		if not kept.has(out) and not granted.has(out) and out.data.is_castable():
			hand.remove_at(i)
			last_drawn.erase(out)
			shuffle_in(out)
			return true
	return false


## A CARD of a hero is a card like the others: it can be in the first hand instead of another one.
func _mix_in(card: CardInstance) -> void:
	var others := hand.filter(func(c: CardInstance) -> bool: return not kept.has(c) and c.hero == null)
	if not others.is_empty() and rng.randi_range(1, all_cards().size() + 1) <= held():
		var out: CardInstance = others[-1]
		hand[hand.find(out)] = card
		shuffle_in(out)
	else:
		shuffle_in(card)


func shuffle_in(card: CardInstance) -> void:
	pile.insert(rng.randi_range(0, pile.size()), card)


func _deal() -> void:
	hands += 1
	energy = mini(energy_per_hand + energy, rules.max_energy)
	_ended = false
	played.clear()
	_bury()
	last_drawn = draw(maxi(hand_size - _draw_less(), 0))


## Cards fewer in a new hand; before the fight that of the first one.
func _draw_less() -> int:
	var sim := _sim()
	if sim == null:
		return _first_less if hands == 1 else 0
	return sim.ban_rules.draw_less() if sim.ban_rules != null else 0


func _sim() -> BattleSim:
	return _sim_ref.get_ref() if _sim_ref != null else null


## A deck event of a card: HaloWisp ("hand_costs", "fill_bridges"), Déjà Vu ("recall_cards") or Stolen Hour
## ("end_turn_request": the hand is given up; the caller then ends the turn). False for any other. Acts
## once per event, so BattleBot and an event loop may both pass it on.
func wisp_event(event: Dictionary) -> bool:
	if not event["type"] in ["hand_costs", "fill_bridges", "recall_cards", "end_turn_request"]:
		return false
	if not event.has("done"):
		event["done"] = true
		match event["type"]:
			"hand_costs":
				shuffle_costs()
			"fill_bridges":
				add_bridges(event)
			"recall_cards":
				recall(event["cards"])
			"end_turn_request":
				give_up_hand()
	return true


## Stolen Hour: every card of the hand goes to the discard.
func give_up_hand() -> void:
	for card: CardInstance in hand.duplicate():
		if not kept.has(card):
			hand.erase(card)
			if not loose.has(card):
				discard.append(card)


## Déjà Vu: the hand goes back in the draw pile and the cards of `uids` that are still in the deck come
## into it, in that order, up to the hand limit.
func recall(uids: Array) -> void:
	for card: CardInstance in hand.duplicate():
		if not kept.has(card):
			hand.erase(card)
			if not loose.has(card):
				pile.append(card)
	for uid: int in uids:
		if held() >= hand_limit:
			break
		for cards: Array[CardInstance] in [pile, discard]:
			var found := cards.filter(func(c: CardInstance) -> bool: return c.uid == uid and not loose.has(c))
			if not found.is_empty():
				cards.erase(found[0])
				played.erase(found[0])
				hand.append(found[0])
				break
	_shuffle(pile)


## ADHD HaloWisp: the cards in hand get new costs for this turn: three 0, two 1, one 2, more 0 to 2.
func shuffle_costs() -> void:
	var sim := _sim()
	if sim == null:
		return
	var cards: Array[CardInstance] = []
	cards.assign(hand.filter(func(c: CardInstance) -> bool: return not kept.has(c) and c.data.is_castable()))
	_shuffle(cards)
	sim.wisp_cards.costs.clear()
	var spread: Array[int] = [0, 0, 0, 1, 1, 2]
	for i in cards.size():
		sim.wisp_cards.costs[cards[i]] = spread[i] if i < spread.size() else rng.randi_range(0, 2)


## Saint HaloWisp: loose Bridge copies of the spells in `event`, up to the hand limit.
func add_bridges(event: Dictionary) -> void:
	var sim := _sim()
	if sim == null:
		return
	for id: String in event["cards"]:
		if held() >= hand_limit:
			return
		var found := sim.wisp_cards.pool_card(StringName(id))
		if found == null:
			continue
		var data: CardData = found.duplicate()
		data.combo_type = CardData.ComboType.BRIDGE
		data.cost = 0
		var card := CardInstance.new(data)
		loose.append(card)
		hand.append(card)


## The turn is over for what only lasted it: loose Bridges and the costs of ADHD HaloWisp.
func _end_loose() -> void:
	for card in loose:
		hand.erase(card)
	if _sim() != null:
		_sim().wisp_cards.costs.clear()


func _shuffle(cards: Array[CardInstance]) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kept := cards[i]
		cards[i] = cards[j]
		cards[j] = kept
