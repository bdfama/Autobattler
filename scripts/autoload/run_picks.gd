class_name RunPicks
extends RefCounted
## The pick queue: heroes, skills, spells, recruits and the start relic.
## `run` is always RunState, which forwards its public functions here. No state of its own.

## A run starts with a modest relic; the strong ones come from shops and bosses.
const START_RELIC_RARITIES: Array[CardData.Rarity] = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON]


## `why` tells the screens where the pick comes from: &"start", &"boss" (spells, with "world"), &"fallen" (the pick also
## gets "fallen": the name of who died). Old saves: &"campfire", none, &"places", &"elite", a &"boss" hero.
## One place gives one new hero at most: a second hero pick joins the one that waits already, with
## the latest reason. Apart are the two picks a run
## starts with. Returns the pick.
static func _queue_pick(run: Node, kind: StringName, why: StringName = &"") -> Dictionary:
	var options: Array[CardData] = []
	var place := Vector2i(run.act, run.current_node)
	if kind in run.HERO_PICKS and why != &"start":
		for pick in run.pending_picks:
			if not pick["kind"] in run.HERO_PICKS or pick.get("place") != place:
				continue
			if kind == &"deck_hero":
				pick["kind"] = kind
				pick["why"] = why
				pick["options"] = options # They may be rolled for a recruit.
			return pick
	run.pending_picks.append({"kind": kind, "options": options, "why": why, "place": place})
	return run.pending_picks.back()


## The pick the player has to make now, {} without one. Its options are rolled the first time
## (a hero pick with too few is filled up); picks without any option disappear.
static func next_pick(run: Node) -> Dictionary:
	while not run.pending_picks.is_empty():
		var pick: Dictionary = run.pending_picks[0]
		if pick["kind"] == &"relic":
			if _fill_relic_pick(run, pick):
				return pick
			run.pending_picks.pop_front()
			continue
		var options: Array[CardData] = []
		options.assign((pick["options"] as Array).filter(run.can_acquire))
		if pick.get("why") == &"start" and pick["kind"] == &"deck_hero":
			options.assign(options.filter(func(c: CardData) -> bool: return run.find_instance(c) == null))
		if options.is_empty() and pick["kind"] != &"deck_hero":
			options = _roll_pick(run, pick["kind"])
		elif pick["kind"] == &"deck_hero" and options.size() < run.PICK_OPTIONS:
			_fill_hero_options(run, options, pick.get("exclude", []))
		if pick.get("why") == &"start" and pick["kind"] == &"deck_hero":
			_offer_start_element(run, options)
		if not options.is_empty():
			pick["options"] = options
			return pick
		run.pending_picks.pop_front()
	return {}


## Takes option `index` of next_pick(). Returns the text of acquire(), "" without such an option.
static func take_pick(run: Node, index: int) -> String:
	var pick: Dictionary = run.next_pick()
	if pick.is_empty() or index < 0 or index >= pick["options"].size():
		return ""
	if pick["kind"] == &"relic":
		return _take_start_relic(run, pick["options"][index])
	var data: CardData = pick["options"][index]
	var level: int = run.pick_level(data)
	run.pending_picks.pop_front()
	var owned: int = run.deck.size()
	var text: String = run.acquire(data)
	if pick.get("starter", false): # After, so this takes no shop level.
		run.starter_levels.replace(data)
	# Replacements and heroes of later worlds start above level 1, with a perk for every level.
	if run.deck.size() > owned and data.kind == CardData.Kind.HERO:
		var card: CardInstance = run.deck.back()
		if card.uses_kit() and mini(level, run.max_level_of(data)) > 1:
			LevelChoice.arrive(card, mini(level, run.max_level_of(data)), CardDB.library, run.pending_level_ups, run.rng, 2)
		while card.level < mini(level, run.max_level_of(data)):
			card.level += 1
			run._queue_level_up(card)
		run.changed.emit()
	return text


## The level `data` has after taking it in the pick of next_pick().
static func pick_level(run: Node, data: CardData) -> int:
	if run.find_instance(data) != null:
		return run.level_after_acquire(data)
	var level := int(run.next_pick().get("level", 1))
	if data.kind == CardData.Kind.HERO and not data.is_totem():
		return maxi(level, run.rules.hero_join_levels[clampi(run.act, 1, run.rules.hero_join_levels.size()) - 1])
	return level


## Only a recruit or a spell can be turned down.
static func skip_pick(run: Node) -> bool:
	if run.next_pick().get("kind") not in [&"recruit", &"deck_spell"]:
		return false
	run.pending_picks.pop_front()
	run.changed.emit()
	return true


## Rolls the options of the &"relic" pick once. False when there is nothing to offer.
static func _fill_relic_pick(run: Node, pick: Dictionary) -> bool:
	var options: Array[RelicData] = []
	for relic: Variant in pick["options"]: # An unrolled pick holds an empty Array[CardData].
		if relic is RelicData and not run.relics.has(relic):
			options.append(relic)
	if not options.is_empty():
		pick["options"] = options
		return true
	options = _draw_start_relics(run, [], [])
	if options.is_empty():
		return false
	_show_start_relics(run, pick, options)
	return true


## Common and Uncommon relics of the normal pool, never those in `current`. One with an element and
## one without, the third any; those in `shown` (ids offered in this pick before) only if too few are left.
static func _draw_start_relics(run: Node, shown: Array, current: Array) -> Array[RelicData]:
	var all: Array = run._relic_pool().filter(func(r: RelicData) -> bool:
			return START_RELIC_RARITIES.has(r.rarity) and not current.has(r))
	var unseen := all.filter(func(r: RelicData) -> bool: return not shown.has(r.id))
	var options: Array[RelicData] = []
	for with_element: bool in [true, false]:
		_pick_start_relic(run, options, unseen.filter(func(r: RelicData) -> bool:
				return (r.element != CardData.Element.NEUTRAL) == with_element))
	for source: Array in [unseen, all]:
		while options.size() < run.PICK_OPTIONS:
			var left := source.filter(func(r: RelicData) -> bool: return not options.has(r))
			if left.is_empty():
				break
			_pick_start_relic(run, options, left)
	return options


static func _show_start_relics(run: Node, pick: Dictionary, options: Array[RelicData]) -> void:
	RunOffers.shuffle(run, options)
	_set_start_relics(run, pick, options)
	if run.tracks_bosses():
		var ids: Array[StringName] = []
		ids.assign(options.map(func(r: RelicData) -> StringName: return r.id))
		SaveManager.note_start_relics(ids)


## Free rerolls left for the waiting start relic pick; 0 without one.
static func start_relic_rerolls_left(run: Node) -> int:
	var pick: Dictionary = run.next_pick()
	if pick.get("kind") != &"relic":
		return 0
	return maxi(run.rules.start_relic_rerolls - int(pick.get("rerolls", 0)), 0)


## Three other relics for the waiting start relic pick. False without a reroll or another relic.
static func reroll_start_relics(run: Node) -> bool:
	if start_relic_rerolls_left(run) <= 0:
		return false
	var pick: Dictionary = run.pending_picks[0]
	var options := _draw_start_relics(run, pick.get("shown", []), pick["options"])
	if options.is_empty():
		return false
	pick["rerolls"] = int(pick.get("rerolls", 0)) + 1
	_show_start_relics(run, pick, options)
	run.changed.emit()
	return true


## One of `pool`, if it has any: preferably not offered at the start of the previous run.
static func _pick_start_relic(run: Node, options: Array[RelicData], pool: Array) -> void:
	var fresh := pool.filter(func(r: RelicData) -> bool: return not run.start_relic_exclude.has(r.id))
	var from := pool if fresh.is_empty() else fresh
	if not from.is_empty():
		options.append(from[run.rng.randi_range(0, from.size() - 1)])


## Puts these options in the start relic pick, each with its two cards.
static func _set_start_relics(run: Node, pick: Dictionary, options: Array[RelicData]) -> void:
	var cards := {}
	for relic in options:
		cards[relic.id] = _roll_start_cards(run, relic)
	pick["options"] = options
	pick["cards"] = cards
	var shown: Array = pick.get("shown", [])
	shown.append_array(options.map(func(r: RelicData) -> StringName: return r.id))
	pick["shown"] = shown


## For balance runs and tests: these relics are the options of the waiting start relic pick.
static func offer_start_relics(run: Node, options: Array[RelicData]) -> bool:
	if run.next_pick().get("kind") != &"relic":
		return false
	_set_start_relics(run, run.pending_picks[0], options)
	return true


## Two Common combat cards of the relic's element (the same one twice if there is only one).
static func _roll_start_cards(run: Node, relic: RelicData) -> Array[CardData]:
	if relic.element == CardData.Element.NEUTRAL:
		return [] as Array[CardData]
	var pool: Array[CardData] = run._offer_pool().filter(func(c: CardData) -> bool:
		return c.is_castable() and c.element == relic.element and c.rarity == CardData.Rarity.COMMON)
	var cards := RunOffers.draw_offers(run, pool, run.START_RELIC_CARDS, Callable(), 0.0, false)
	if cards.size() == 1:
		cards.append(cards[0])
	return cards


## The cards that come with `relic` in the waiting start relic pick; none without an element.
static func start_relic_cards(run: Node, relic: RelicData) -> Array[CardData]:
	var cards: Array[CardData] = []
	for pick in run.pending_picks:
		if pick["kind"] == &"relic":
			cards.assign(pick.get("cards", {}).get(relic.id, []))
	return cards


static func _take_start_relic(run: Node, relic: RelicData) -> String:
	var cards: Array[CardData] = run.start_relic_cards(relic)
	run.pending_picks.pop_front()
	run.add_relic(relic)
	run.start_element = relic.element
	for card in cards:
		CardFinds.taken(run, card)
		run._add_or_merge(card)
	run.changed.emit()
	return "%s joins your relics." % relic.display_name


## A start relic with an element brings at least one hero of it into the start hero pick, if your
## reserve has one and you have none yet.
static func _offer_start_element(run: Node, options: Array[CardData]) -> void:
	var of_element := func(c: CardData) -> bool: return c.element == run.start_element
	if run.start_element == CardData.Element.NEUTRAL or options.any(of_element) \
			or run.heroes().any(func(hero: CardInstance) -> bool: return hero.defense_element() == run.start_element):
		return
	var pool: Array[CardData] = run.reserve.filter(func(c: CardData) -> bool:
		return run._is_hero(c) and not c.shelved and run._suits(c) and run.can_acquire(c) and of_element.call(c))
	if pool.is_empty():
		return
	var hero: CardData = pool[run.rng.randi_range(0, pool.size() - 1)]
	if options.size() < run.PICK_OPTIONS:
		options.append(hero)
	else:
		options[run.rng.randi_range(0, options.size() - 1)] = hero


## deck_skill comes from the reserve; a deck_spell is any spell, often one you own (it levels up);
## a recruit is any other hero, often one you own. A class that places no heroes gets no hero
## picks after the start, so its recruits can also be the heroes left in its deck.
static func _roll_pick(run: Node, kind: StringName) -> Array[CardData]:
	if kind == &"deck_spell":
		return RunOffers.draw_offers(run, run._offer_pool().filter(func(c: CardData) -> bool: return c.is_castable()),
				run.PICK_OPTIONS, RunOffers.is_known_spell.bind(run), run.rules.known_spell_share, true)
	if kind == &"recruit":
		var pool: Array = run._recruit_pool()
		if not run.places_heroes():
			pool.append_array(run.reserve.filter(func(c: CardData) -> bool:
				return run._is_hero(c) and not c.shelved and run._suits(c) and run.can_acquire(c)))
		return RunOffers.draw_offers(run, pool, run.PICK_OPTIONS, RunOffers.is_known_hero.bind(run), run.rules.known_hero_share, false)
	var pool: Array[CardData] = run.reserve.filter(func(c: CardData) -> bool:
		return c.is_gear() and not c.shelved and run._suits(c) and run.can_acquire(c))
	return RunOffers.draw_offers(run, pool, run.PICK_OPTIONS, Callable(), 0.0, false)


## A hero pick always has PICK_OPTIONS choices while there are enough: your own heroes from the
## reserve first, then (not for a replacement) those of the class's starting deck, then any
## hero you could recruit. Never one you own, the pick has to bring an extra hero; only with a
## full roster it levels one of yours up instead.
static func _fill_hero_options(run: Node, options: Array[CardData], exclude: Array) -> void:
	var groups: Array = [run.reserve]
	# With a hero limit the starting deck is just the hero you began with.
	if exclude.is_empty() and run.player_class.hero_limit == 0:
		groups.append(run.player_class.starting_deck)
	groups.append(run._recruit_pool())
	for group: Array in groups:
		var pool: Array = []
		for c: CardData in group:
			if run._is_hero(c) and not c.shelved and run._suits(c) and run.can_acquire(c) \
					and not options.has(c) and not exclude.has(c) and not pool.has(c) and run.find_instance(c) == null:
				pool.append(c)
		if options.size() < run.PICK_OPTIONS and not pool.is_empty():
			options.append_array(RunOffers.draw_offers(run, pool, run.PICK_OPTIONS - options.size(), Callable(), 0.0, false))
	if run.player_class.hero_limit > 0:
		_fit_one_hero(run, options, exclude)
	if options.is_empty() and run.heroes().size() >= run.roster_limit():
		var own: Array = []
		for hero in run.heroes():
			if not own.has(hero.data) and run.can_acquire(hero.data) \
					and not run.starter_levels.is_starter(run.deck, hero.data):
				own.append(hero.data)
		options.append_array(RunOffers.draw_offers(run, own, run.PICK_OPTIONS, Callable(), 0.0, false))


## At least one of the heroes to choose from fits your build, while there is such a hero.
static func _fit_one_hero(run: Node, options: Array[CardData], exclude: Array) -> void:
	if options.is_empty() or options.any(run.fits_build):
		return
	var pool: Array = run._recruit_pool().filter(func(c: CardData) -> bool:
		return run.fits_build(c) and run.can_acquire(c) and not exclude.has(c) and run.find_instance(c) == null)
	if not pool.is_empty():
		options[run.rng.randi_range(0, options.size() - 1)] = pool[run.rng.randi_range(0, pool.size() - 1)]
