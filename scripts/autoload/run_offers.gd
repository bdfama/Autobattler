class_name RunOffers
extends RefCounted
## Card odds and offers of a run: random cards, shop sections, relic draws and what fits your build.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## Random cards. Heroes, combat cards (spells and player cards) and gear each get a
## fixed share of the offers, so a big group does not drown the others. Heroes and combat
## cards are often ones you already have, so levelling up stays possible. For a class that
## places no heroes a hero offer is a totem with chance rules.totem_offer_share.
## Without `with_heroes` only totems of that share are left; without `with_gear` no items or skills.
static func random_cards(run: Node, count: int, with_heroes := true, with_gear := true, left_out: Array = []) -> Array[CardData]:
	var pool: Array = run._offer_pool().filter(func(c: CardData) -> bool: return not left_out.has(c))
	if not with_heroes:
		pool = pool.filter(func(c: CardData) -> bool: return not run._is_hero(c))
	if not with_gear:
		pool = pool.filter(func(c: CardData) -> bool: return not c.is_gear())
	var known := func(c: CardData) -> bool: return run.deck.any(func(own: CardInstance) -> bool: return own.data == c)
	var known_spell := func(c: CardData) -> bool: return run.find_instance(c) != null
	var picked: Array[CardData] = []
	while picked.size() < count and not pool.is_empty():
		var hero: bool = run.rng.randf() < run.rules.hero_offer_share \
				and pool.any(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)
		var group: Array = pool.filter(func(c: CardData) -> bool: return (c.kind == CardData.Kind.HERO) == hero)
		if hero and not run.places_heroes():
			var totem: bool = run.rng.randf() < run.rules.totem_offer_share
			var kind: Array = group.filter(func(c: CardData) -> bool: return c.is_totem() == totem)
			group = group if kind.is_empty() else kind
		var merged: CardData = MergedHalves.roll(run.deck, group, run.rng) if hero else null
		if merged != null:
			group = [merged]
		elif hero:
			group.assign(MergedHalves.others(run.deck, group))
			if run.rng.randf() < run.rules.known_hero_share and group.any(known):
				group = group.filter(known)
		var combat := false
		if not hero:
			combat = run.rng.randf() < run.rules.spell_offer_share
			var part: Array = group.filter(func(c: CardData) -> bool: return c.is_castable() == combat)
			if part.is_empty():
				combat = not combat
			else:
				group = part
		if group.is_empty():
			group = pool
			combat = group[0].is_castable() and group.all(func(c: CardData) -> bool: return c.is_castable())
		if not hero:
			group = run.quota.narrow(run, group)
		var card: CardData
		if combat and run.rng.randf() < run.rules.known_spell_share and group.any(known_spell):
			group = group.filter(known_spell)
		card = group[run.rng.randi_range(0, group.size() - 1)]
		pool.erase(card)
		picked.append(card)
	return picked


## The relics for sale: `kept` (locked) first, then new ones, at least half of the section fitting
## your build while the pool allows. Also for a reroll: `shown` only come back if there are too
## few others. `left_out` are given away for free already.
static func shop_relics(run: Node, shown: Array[RelicData] = [], kept: Array[RelicData] = [], left_out: Array = []) -> Array[RelicData]:
	var room := maxi(run.rules.shop_relics - kept.size(), 0)
	var pool: Array = run._relic_pool().filter(func(r: RelicData) -> bool: return not kept.has(r) and not left_out.has(r))
	var need := clampi(ceili(run.rules.shop_relics / 2.0) - kept.filter(fits_build.bind(run)).size(), 0, room)
	# A relic that was just shown does not come back to make the build fit.
	var picked := draw_fresh_relics(run, pool.filter(func(r: RelicData) -> bool: return fits_build(r, run) and not shown.has(r)), need, shown)
	var fitting := not picked.is_empty()
	var rest := pool.filter(func(r: RelicData) -> bool: return not picked.has(r))
	picked.append_array(draw_fresh_relics(run, rest, room - picked.size(), shown))
	if fitting:
		shuffle(run, picked)
	var offers: Array[RelicData] = []
	offers.assign(kept + picked)
	run.tutorial.keep_required(run, offers, true)
	return offers


static func shuffle(run: Node, list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j: int = run.rng.randi_range(0, i)
		var tmp: Variant = list[i]
		list[i] = list[j]
		list[j] = tmp


## The elements you lean on, at most 2, strongest first: heroes count 3, combat cards in the deck 1,
## relics with an element 4.
static func build_elements(run: Node) -> Array[CardData.Element]:
	var score := {} ## element -> points
	var count := func(element: CardData.Element, points: int) -> void:
		if element != CardData.Element.NEUTRAL:
			score[element] = int(score.get(element, 0)) + points
	for card in run.deck:
		if card.data.kind == CardData.Kind.HERO and not card.data.is_totem():
			count.call(card.defense_element(), 3) # A merged hero is neutral: it counts for none.
		elif card.data.is_combat_card():
			count.call(card.data.element, 1)
	for relic in run.relics:
		count.call(relic.element, 4)
	var order: Array = score.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b] or (score[a] == score[b] and a < b))
	var result: Array[CardData.Element] = []
	result.assign(order.slice(0, 2))
	return result


## A CardData or RelicData that goes with what you have. A relic without element fits when it is
## made for a hero you own.
static func fits_build(thing: Resource, run: Node) -> bool:
	if thing is CardData:
		return build_elements(run).has((thing as CardData).element)
	var relic := thing as RelicData
	if relic == null:
		return false
	if relic.element != CardData.Element.NEUTRAL:
		return build_elements(run).has(relic.element)
	if not run.places_heroes():
		return false
	for effect in relic.effects:
		var class_stat := effect as ClassStatRelicEffect
		if class_stat != null and not class_stat.all_classes \
				and run.heroes().any(func(hero: CardInstance) -> bool: return hero.data.unit.unit_class == class_stat.unit_class):
			return true
		var rule := effect as RuleRelicEffect
		if rule == null:
			continue
		for who in rule.needs.split("|", false):
			if not who.begins_with("cards:") and run.heroes().any(func(hero: CardInstance) -> bool: return RelicRules.fits(hero, who)):
				return true
	return false


static func relic_price(run: Node, relic: RelicData) -> int:
	return int(run.rules.relic_prices.get(relic.rarity, run.rules.relic_prices[CardData.Rarity.COMMON]))


## A shop always has a copy of one of your heroes, while that still does something.
static func with_known_hero(run: Node, offers: Array[CardData], group: Array) -> Array[CardData]:
	var known := group.filter(is_known_hero.bind(run))
	if not offers.is_empty() and not known.is_empty() and not offers.any(is_known_hero.bind(run)):
		for i in offers.size(): # The merged hero keeps the place it drew.
			if not MergedHalves.is_merged(run.deck, offers[i]):
				offers[i] = known[run.rng.randi_range(0, known.size() - 1)]
				break
	return offers


## Hero offers. For a class that places none each is a totem with chance rules.totem_offer_share;
## with `both` there is at least one of either kind.
static func hero_offers(run: Node, group: Array, count: int, both: bool, shown: Array[CardData] = []) -> Array[CardData]:
	if run.places_heroes():
		return with_known_hero(run, shop_section(run, group, count, is_known_hero.bind(run), run.rules.known_hero_share, false, shown), group)
	var kinds: Array[Array] = [group.filter(func(c: CardData) -> bool: return not c.is_totem()),
			group.filter(func(c: CardData) -> bool: return c.is_totem())]
	var wanted: Array[int] = [0, 0]
	for i in count:
		wanted[int(run.rng.randf() < run.rules.totem_offer_share)] += 1
	for kind in 2:
		if both and count >= 2 and wanted[kind] == 0:
			wanted[kind] = 1
			wanted[1 - kind] -= 1
	# A kind that runs out leaves its places to the other.
	for kind in 2:
		var missing := maxi(wanted[kind] - kinds[kind].size(), 0)
		wanted[kind] -= missing
		wanted[1 - kind] += missing
	var picked: Array[CardData] = []
	for kind in 2:
		picked.append_array(shop_section(run, kinds[kind], wanted[kind], is_known_hero.bind(run), run.rules.known_hero_share, false, shown))
	return picked


## One shop section: cards not in `shown` first, filled up from `shown` if that is too few.
static func shop_section(run: Node, group: Array, count: int, known: Callable, share: float, by_rarity: bool,
		shown: Array[CardData]) -> Array[CardData]:
	var fresh := group.filter(func(c: CardData) -> bool: return not shown.has(c))
	var old := group.filter(func(c: CardData) -> bool: return shown.has(c))
	var picked := draw_offers(run, fresh, count, known, share, by_rarity)
	picked.append_array(draw_offers(run, old, count - picked.size(), known, share, by_rarity))
	return picked


static func is_known_hero(data: CardData, run: Node) -> bool:
	return run.deck.any(func(own: CardInstance) -> bool: return own.data == data) and not MergedHalves.is_merged(run.deck, data)


static func is_known_spell(data: CardData, run: Node) -> bool:
	return run.find_instance(data) != null


## Up to `count` different cards from `group` (which it empties): with chance `share` one that
## passes `known`, else any of them, by rarity tier if `by_rarity`: the
## tier the quota says, without `fair` by chance (guaranteed pack contents).
static func draw_offers(run: Node, group: Array, count: int, known: Callable, share: float, by_rarity: bool, fair := true) -> Array[CardData]:
	var picked: Array[CardData] = []
	while picked.size() < count and not group.is_empty():
		var card := MergedHalves.roll(run.deck, group, run.rng)
		var rest := MergedHalves.others(run.deck, group)
		if card == null:
			if by_rarity and fair:
				rest = run.quota.narrow(run, rest)
			if known.is_valid() and run.rng.randf() < share and rest.any(known):
				rest = rest.filter(known)
			elif by_rarity and not fair:
				card = RarityQuota.by_weights(run.rng, rest, run.rules.card_rarity_weights)
			if card == null:
				card = rest[run.rng.randi_range(0, rest.size() - 1)]
		while group.has(card): # A deck may bring an item twice; it is offered once.
			group.erase(card)
		picked.append(card)
	return picked


## Order of the rarities from low to high; the enum has Legendary before Epic.
static func rarity_rank(rarity: CardData.Rarity) -> int:
	return [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE,
			CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY].find(rarity)


## Common and Uncommon are one rarity tier.
static func rarity_tier(rarity: CardData.Rarity) -> CardData.Rarity:
	return CardData.Rarity.COMMON if rarity == CardData.Rarity.UNCOMMON else rarity


## Relics to offer: none you own, only ones your heroes can use (none if they stay off the
## board), drawn by rarity tier.
## Relics in `shown` (the offers before a reroll) only come back if there are too few others.
static func random_relics(run: Node, count: int, shown: Array[RelicData] = []) -> Array[RelicData]:
	return draw_fresh_relics(run, run._relic_pool(), count, shown)


## `count` relics of `from`; those in `shown` only when the others run out.
static func draw_fresh_relics(run: Node, from: Array, count: int, shown: Array[RelicData], fair := true) -> Array[RelicData]:
	var fresh: Array[RelicData] = []
	var old: Array[RelicData] = []
	for relic: RelicData in from:
		if shown.has(relic):
			old.append(relic)
		else:
			fresh.append(relic)
	var picked := draw_relics(run, fresh, count, fair)
	picked.append_array(draw_relics(run, old, count - picked.size(), fair))
	return picked


## `count` of `from`, their tiers by the quota, without `fair` by chance (the boss chest).
static func draw_relics(run: Node, from: Array[RelicData], count: int, fair: bool) -> Array[RelicData]:
	var left := from.duplicate()
	var picked: Array[RelicData] = []
	while picked.size() < count and not left.is_empty():
		var pool: Array
		if fair:
			pool = run.quota.narrow(run, left)
		else:
			var tiers := {} ## tier rarity -> Array[RelicData]
			for relic in left:
				var tier := rarity_tier(relic.rarity)
				if not tiers.has(tier):
					tiers[tier] = []
				tiers[tier].append(relic)
			pool = tiers[RarityQuota.draw_tier(run.rng, tiers.keys(), run.rules.relic_rarity_weights)]
		var relic: RelicData = pool[run.rng.randi_range(0, pool.size() - 1)]
		left.erase(relic)
		picked.append(relic)
	return picked


## False if none of `owned_heroes` can use the relic.
static func relic_useful(run: Node, relic: RelicData, owned_heroes: Array[CardInstance]) -> bool:
	if owned_heroes.is_empty() and relic.needs_heroes:
		return false
	if not run.you_wears_items() and relic.only_adds_you_slots():
		return false
	for effect in relic.effects:
		if effect is SwapCardRelicEffect and run.find_instance(effect.from) == null:
			return false
		var rule := effect as RuleRelicEffect
		if rule == null or rule.needs == "":
			continue
		var alternatives := rule.needs.split("|", false)
		if Array(alternatives).any(func(who: String) -> bool: return who.begins_with("cards:") and has_cards_of(run, int(who.get_slice(":", 1)))):
			continue
		if not owned_heroes.any(func(hero: CardInstance) -> bool:
				return Array(alternatives).any(func(who: String) -> bool: return not who.begins_with("cards:") and RelicRules.fits(hero, who))):
			return false
	return true


## Enough cards of an element in the deck for a relic that is about them.
static func has_cards_of(run: Node, element: int) -> bool:
	return run.deck.filter(func(c: CardInstance) -> bool: return c.data.is_combat_card() and int(c.data.element) == element).size() >= 3
