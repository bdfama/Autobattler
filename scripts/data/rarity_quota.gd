class_name RarityQuota
extends RefCounted
## Fair rarity: every world offers about rules.rarity_quota Rare, Epic and Legendary cards, items and
## relics, at random moments. The free rarity draws ask narrow() for the tier: owed ones are pushed
## over the fights of the world, a tier that is ahead is held back, and debt carries on. One lives in
## RunState.quota and is saved with the run; `run` is always RunState.

const TIERS: Array[CardData.Rarity] = [CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]

## False only in runs saved before the quota: what was due until then counts as given.
var begun: bool = false
## Rare or better offered so far: tier -> count.
var given: Dictionary = {}
## The fight (total_floor) of the last draw and the draws made at it, rerolls included.
var fight: int = -1
var drawn: int = 0


## What is due by now: every earlier world in full, this one by the share of its fights reached.
static func due(run: Node, tier: CardData.Rarity) -> float:
	var rules: GameRules = run.rules
	var total := 0.0
	for world in range(1, run.act):
		total += rules.quota_of(world, tier)
	var reached := 0 if run.current_node < 0 else int(run.floor_number())
	return total + rules.quota_of(run.act, tier) * reached / float(run.act_floors())


## The `things` (cards or relics) of the tier this draw gets, and counts it: pick one of them. A tier
## without things stays owed. Without Common things the lowest tier there is fills in.
func narrow(run: Node, things: Array) -> Array:
	if things.is_empty():
		return things
	if not begun:
		begun = true
		for tier in TIERS:
			given[tier] = floori(due(run, tier))
	if fight != run.total_floor():
		fight = run.total_floor()
		# A boss without a card reward brings fewer draws: what is owed spreads over the rest.
		var no_cards: bool = run.places_heroes() and run.current_node >= 0 and run.map[run.current_node].type == MapNode.Type.BOSS
		drawn = run.rules.reward_options if no_cards else 0
	var left := maxi(run.rules.quota_draws_per_fight - drawn, 1)
	drawn += 1
	var present := {} ## tier -> Array
	for thing: Variant in things:
		var tier := _tier(thing.rarity)
		if not present.has(tier):
			present[tier] = []
		present[tier].append(thing)
	var chances := {}
	var sum := 0.0
	for tier in TIERS:
		if present.has(tier):
			chances[tier] = clampf((due(run, tier) - int(given.get(tier, 0))) / left, 0.0, 1.0)
			sum += chances[tier]
	var roll: float = run.rng.randf() * maxf(sum, 1.0)
	var chosen: int = -1
	for tier: int in chances:
		roll -= chances[tier]
		if roll < 0.0:
			chosen = tier
			break
	if chosen < 0:
		for tier: int in [CardData.Rarity.COMMON] + TIERS:
			if present.has(tier):
				chosen = tier
				break
	if chosen != CardData.Rarity.COMMON:
		given[chosen] = int(given.get(chosen, 0)) + 1
	return present[chosen]


## A card from a non-empty list by chance per tier, outside the quota: its tier first, then a card
## inside it.
static func by_weights(rng: RandomNumberGenerator, cards: Array, weights: Dictionary) -> CardData:
	var tiers := {} ## tier -> Array of CardData
	for card: CardData in cards:
		var tier := _tier(card.rarity)
		if not tiers.has(tier):
			tiers[tier] = []
		tiers[tier].append(card)
	var pool: Array = tiers[draw_tier(rng, tiers.keys(), weights)]
	return pool[rng.randi_range(0, pool.size() - 1)]


## Draws one of the tiers present, by the given chance per tier.
static func draw_tier(rng: RandomNumberGenerator, tiers: Array, weights: Dictionary) -> int:
	var total := 0.0
	for tier: int in tiers:
		total += float(weights.get(tier, 0))
	var roll := rng.randf() * total
	for tier: int in tiers:
		roll -= float(weights.get(tier, 0))
		if roll < 0.0:
			return tier
	return tiers.back()


## Common and Uncommon are one rarity tier.
static func _tier(rarity: CardData.Rarity) -> CardData.Rarity:
	return CardData.Rarity.COMMON if rarity == CardData.Rarity.UNCOMMON else rarity
