class_name CardFinds
extends RefCounted
## What the cards you take in a run leave behind once their world is survived: a locked card is
## unlocked, a card you own already becomes a spare copy. Three spares trade for a new card.

const TRADE_SIZE := 3
## Lowest first; the values of CardData.Rarity are not in this order.
const RARITIES: Array[CardData.Rarity] = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON,
		CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]
## Trades only give cards this class can have.
const TRADE_CLASS := &"warrior"


## The run takes or buys `card`; call it before the card is added. Cards of your own deck (still
## in the reserve) count for nothing. After the world's last boss it counts at once.
static func taken(run: Node, card: CardData) -> void:
	if run.reserve.has(card):
		return
	if run.is_locked_find(card):
		# A locked card you brought along is no find (the Mage starts with one).
		if run.find_instance(card) != null:
			return
		if not run.pending_next_act:
			if not run.found_cards.has(card):
				run.found_cards.append(card)
		elif SaveManager.unlock_card(card):
			run.world_unlocks.append(card)
	elif _gives_spare(run, card) and run.spare_finds.get(card.id, 0) != run.act:
		run.spare_finds[card.id] = run.act
		if run.pending_next_act:
			SaveManager.change_spares(card, 1)
			SaveManager.save_game()


## The world is survived: its locked finds are yours, and its spares.
static func survived(run: Node) -> void:
	for card: CardData in run.found_cards:
		if SaveManager.unlock_card(card):
			run.world_unlocks.append(card)
	run.found_cards.clear()
	for id: StringName in run.spare_finds:
		var card := CardDB.get_card(id)
		if card != null and run.spare_finds[id] == run.act:
			SaveManager.change_spares(card, 1)
	SaveManager.save_game()


static func _gives_spare(run: Node, card: CardData) -> bool:
	# Only heroes and spells: items and skills are always open, so their copies are worth nothing.
	return SaveManager.owns(card) and card.in_reward_pool \
			and (card.kind == CardData.Kind.HERO and not card.is_totem() or card.is_castable()) \
			and not card.is_merged_spell() and (run.player_class == null or not run.player_class.own_cards.has(card))


## The cards you have a spare of; SaveManager.spare_count() says how many.
static func spare_cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	cards.assign(CardDB.all_cards().filter(func(c: CardData) -> bool: return SaveManager.spare_count(c) > 0))
	return cards


## What trading these spares can give; empty if the trade is refused (not three spares you have,
## or nothing new at or below the highest rarity of the three).
static func trade_pool(cards: Array[CardData]) -> Array[CardData]:
	var pool: Array[CardData] = []
	if cards.size() != TRADE_SIZE \
			or cards.any(func(c: CardData) -> bool: return cards.count(c) > SaveManager.spare_count(c)):
		return pool
	var best := 0
	for card in cards:
		best = maxi(best, RARITIES.find(card.rarity))
	var open := CardDB.all_cards().filter(_is_tradable)
	for rank in range(best, -1, -1):
		pool.assign(open.filter(func(c: CardData) -> bool: return c.rarity == RARITIES[rank]))
		if not pool.is_empty():
			break
	return pool


## Uses up the three spares and unlocks a random card of trade_pool(). Null if refused; then
## nothing is used.
static func trade(cards: Array[CardData], rng: RandomNumberGenerator = null) -> CardData:
	var pool := trade_pool(cards)
	if pool.is_empty():
		return null
	var index := randi_range(0, pool.size() - 1) if rng == null else rng.randi_range(0, pool.size() - 1)
	for card in cards:
		SaveManager.change_spares(card, -1)
	SaveManager.unlock_card(pool[index]) # Saves the spares too.
	return pool[index]


## A hero or spell you do not own yet. Deed cards only open by their goal.
static func _is_tradable(card: CardData) -> bool:
	return (card.kind == CardData.Kind.HERO and not card.is_totem() or card.is_castable()) \
			and card.in_reward_pool and card.fits_class(TRADE_CLASS) and not SaveManager.owns(card) \
			and not UnlockRules.is_deed(card, CardDB.unlock_goals)
