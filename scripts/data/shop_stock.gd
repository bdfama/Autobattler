class_name ShopStock
extends RefCounted
## The card stock of a shop: its sections and what replaces an offer that can't grow any more.
## A card is never for sale twice in one shop. `run` is always RunState.

const SECTIONS: Array[String] = ["heroes", "gear", "cards"]


## See RunState.open_shop().
static func open(run: Node) -> Dictionary:
	if run.tutorial.fixes(run) and run.current_node >= 0:
		return run.tutorial.shop(run)
	var kept := {}
	var seen: Array[CardData] = []
	for key: String in SECTIONS:
		var cards: Array[CardData] = []
		for card: CardData in run.shop_kept.get(key, []):
			# A locked card can still be offered. A full roster only stops the buying, not the offer.
			if not seen.has(card) and not card.shelved and _sellable(run, card):
				seen.append(card)
				cards.append(card)
		kept[key] = cards
	var relic_list: Array[RelicData] = []
	relic_list.assign(run.shop_kept.get("relics", []).filter(func(r: RelicData) -> bool: 
			return not run.relics.has(r) and not EternalFade.blocks_relic(run, r)))
	var offers := sections(run, [], kept)
	offers["relics"] = run.shop_relics([] as Array[RelicData], relic_list)
	var old_pack: Array = [run.shop_kept["pack"]] if run.shop_kept.has("pack") else []
	offers["packs"] = run.shop_packs(run.shop_kept.get("packs", old_pack))
	offers["service"] = run.shop_service()
	run.shop_kept = {}
	return offers


## The card sections (RunState.shop_offers). `kept` (the same sections) holds locked offers: they
## come first and only the rest is drawn.
static func sections(run: Node, shown: Array[CardData], kept: Dictionary) -> Dictionary:
	var rules: GameRules = run.rules
	var kept_heroes: Array[CardData] = []
	var kept_gear: Array[CardData] = []
	var kept_cards: Array[CardData] = []
	kept_heroes.assign(kept.get("heroes", []))
	kept_gear.assign(kept.get("gear", []))
	kept_cards.assign(kept.get("cards", []))
	var returning: Array[CardInstance] = RunShop.shop_fallen(run)
	# A due starter always has a place, also beside fallen heroes.
	var starter: CardData = run.starter_levels.due(run)
	if starter != null:
		returning = returning.slice(0, run.SHOP_FALLEN - 1)
	var hero_places := maxi(rules.shop_heroes - returning.size(), 0 if starter == null else 1)
	kept_heroes.assign(kept_heroes.slice(0, hero_places))
	# It comes first; locked heroes that fill every place are not dropped for it.
	if starter != null and (kept_heroes.has(starter) or kept_heroes.size() < hero_places):
		kept_heroes.erase(starter)
		kept_heroes.push_front(starter)
	var taken := kept_heroes + kept_gear + kept_cards
	var pool: Array = run._offer_pool().filter(func(c: CardData) -> bool: return not taken.has(c))
	var hero_group := pool.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)
	var heroes_drawn: Array[CardData] = []
	if starter != null and kept_heroes.has(starter):
		# Beside the starter an ordinary draw, else no shop would show a new hero.
		heroes_drawn = RunOffers.shop_section(run, hero_group, hero_places - kept_heroes.size(),
				RunOffers.is_known_hero.bind(run), rules.known_hero_share, false, shown)
	else:
		heroes_drawn = RunOffers.hero_offers(run, hero_group, hero_places - kept_heroes.size(), true, shown)
	var gear := kept_gear.duplicate()
	var own := _own_gear(run, gear + shown)
	if gear.size() < rules.shop_gear and not own.is_empty() and not gear.any(run.reserve.has):
		gear.append(own[run.rng.randi_range(0, own.size() - 1)])
	gear.append_array(RunOffers.shop_section(run, pool.filter(func(c: CardData) -> bool: return c.is_gear() and not gear.has(c)),
			rules.shop_gear - gear.size(), Callable(), 0.0, true, shown))
	var cards_drawn := _build_cards(run, pool.filter(func(c: CardData) -> bool: return c.is_castable()), kept_cards, shown)
	var hero_list: Array[CardData] = kept_heroes + heroes_drawn
	run.tutorial.keep_required(run, hero_list, false)
	return {
		"fallen": returning,
		"heroes": hero_list,
		"gear": gear,
		"cards": kept_cards + cards_drawn,
	}


## See RunState.refresh_stock(). An offer with nothing to replace it is marked in `sold`.
static func refresh(run: Node, offers: Dictionary, _relics_shown: Array, sold: Dictionary) -> bool:
	var changed := false
	for section in SECTIONS:
		var list: Array = offers.get(section, [])
		for i in list.size():
			var key := "%s%d" % [section, i]
			if sold.has(key) or _sellable(run, list[i]):
				continue
			var card := _replacement(run, offers, section, i, sold)
			if card == null:
				sold[key] = true
			else:
				list[i] = card
			changed = true
	return changed


## Buying it would still do something.
static func _sellable(run: Node, card: CardData) -> bool:
	return run._can_grow(card) and not run._is_fallen(card)


## Items and skills of your own deck that can be sold, without those in `left_out`.
static func _own_gear(run: Node, left_out: Array) -> Array:
	return run.reserve.filter(func(c: CardData) -> bool:
		return c.is_gear() and not c.shelved and run._suits(c) and run.can_acquire(c) and not left_out.has(c))


## A new offer for place `index` of `section`, by the rules of sections(); null if none is left.
static func _replacement(run: Node, offers: Dictionary, section: String, index: int, sold: Dictionary) -> CardData:
	var rules: GameRules = run.rules
	var taken: Array = []
	for key in SECTIONS:
		taken.append_array(offers.get(key, []))
	# The other offers of this section that are still for sale.
	var others: Array = []
	var list: Array = offers[section]
	for i in list.size():
		if i != index and not sold.has("%s%d" % [section, i]) and _sellable(run, list[i]):
			others.append(list[i])
	var pool: Array = run._offer_pool().filter(func(c: CardData) -> bool: return not taken.has(c))
	var picked: Array[CardData] = []
	var none: Array[CardData] = []
	match section:
		"heroes":
			var group := pool.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)
			var starter: CardData = run.starter_levels.due(run)
			if starter != null and not taken.has(starter):
				return starter # Merged during this shop.
			if starter != null:
				picked = RunOffers.shop_section(run, group, 1, RunOffers.is_known_hero.bind(run), rules.known_hero_share, false, none)
			elif run.places_heroes() and others.any(RunOffers.is_known_hero.bind(run)):
				picked = RunOffers.shop_section(run, group, 1, RunOffers.is_known_hero.bind(run), rules.known_hero_share, false, none)
			else:
				picked = RunOffers.hero_offers(run, group, 1, false, none)
		"gear":
			var own := _own_gear(run, taken)
			if not own.is_empty() and not others.any(run.reserve.has):
				return own[run.rng.randi_range(0, own.size() - 1)]
			picked = RunOffers.shop_section(run, pool.filter(func(c: CardData) -> bool: return c.is_gear()),
					1, Callable(), 0.0, true, none)
		"cards":
			var group := pool.filter(func(c: CardData) -> bool: return c.is_castable())
			if others.filter(run.fits_build).size() < ceili(rules.shop_cards / 2.0):
				picked = RunOffers.shop_section(run, group.filter(run.fits_build), 1, RunOffers.is_known_spell.bind(run),
						rules.known_spell_share, true, none)
			if picked.is_empty():
				picked = RunOffers.shop_section(run, group, 1, RunOffers.is_known_spell.bind(run), rules.known_spell_share, true, none)
	return null if picked.is_empty() else picked[0]


## The new card offers beside the `kept` ones: at least half of the section fits your build
## while the pool allows, the rest is drawn from everything.
static func _build_cards(run: Node, group: Array, kept: Array[CardData], shown: Array[CardData]) -> Array[CardData]:
	var rules: GameRules = run.rules
	var room := maxi(rules.shop_cards - kept.size(), 0)
	var need := clampi(ceili(rules.shop_cards / 2.0) - kept.filter(run.fits_build).size(), 0, room)
	var picked: Array[CardData] = RunOffers.shop_section(run, group.filter(run.fits_build), need, RunOffers.is_known_spell.bind(run),
			rules.known_spell_share, true, shown)
	var rest := group.filter(func(c: CardData) -> bool: return not picked.has(c))
	var fitting := not picked.is_empty()
	picked.append_array(RunOffers.shop_section(run, rest, room - picked.size(), RunOffers.is_known_spell.bind(run),
			rules.known_spell_share, true, shown))
	if fitting:
		RunOffers.shuffle(run, picked) # The place must not give away which one was meant for you.
	return picked
