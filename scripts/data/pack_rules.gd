class_name PackRules
extends RefCounted
## The surprise packs of the shop: which kinds a shop sells, what they cost and hold. One lives in
## RunState.pack_state and is saved with the run; `run` is always RunState. Screens may call the
## title, tip, picture and price functions.

## Charms and recipes only show up when GameRules switches them on.
const KINDS: Array[StringName] = [&"heroes", &"cards", &"element", &"combo", &"gear", &"charms", &"recipes"]
## Never drawn with the others: once per run it takes one of their places.
const LEGENDARY := &"legendary"

## Element of the element pack on sale (kept while the shop is locked).
var element: CardData.Element = CardData.Element.NEUTRAL
## The Legendary pack has had its shop.
var legendary_done: bool = false


## The fight (total_floor) whose shop brings the Legendary pack, fixed by the run seed.
static func legendary_floor(run: Node) -> int:
	var rules: GameRules = run.rules
	var span := rules.legendary_pack_last - rules.legendary_pack_first + 1
	return rules.legendary_pack_first + posmod(hash("legendary pack %d" % run.seed_value), span)


static func price(kind: StringName, rules: GameRules) -> int:
	return rules.legendary_pack_price if kind == LEGENDARY else rules.pack_price


## File in res://art/ui/shop/. The new kinds borrow a picture until they have their own.
static func picture(kind: StringName) -> String:
	match kind:
		&"heroes":
			return "pack_heroes.png"
		&"charms", &"recipes":
			return "pack_charms.png"
	return "pack_spells.png"


func title(kind: StringName) -> String:
	match kind:
		&"element":
			return "%s pack" % CardData.element_name(element)
		&"cards":
			return "Spell pack"
		&"heroes", &"combo", &"gear", LEGENDARY:
			return "%s pack" % String(kind).capitalize()
		&"charms":
			return "Charm pack"
	return "Recipe pack"


func tip(kind: StringName, rules: GameRules) -> String:
	var what := ""
	match kind:
		&"heroes":
			what = "heroes"
		&"cards":
			what = "spells"
		&"element":
			what = "%s spells" % CardData.element_name(element)
		&"combo":
			what = "Detonate and Bridge spells"
		&"gear":
			what = "items and skills"
		&"charms":
			what = "charms"
		&"recipes":
			what = "recipe pages"
		LEGENDARY:
			return "open it and take 1 of %d Epic or Rare cards, with a chance of a Legendary one" % rules.pack_options
	return "open it and take 1 of %d %s" % [rules.pack_options, what]


## The kinds this shop sells: rules.shop_packs different ones, those of `kept` (locked) first.
## Fewer only when not enough kinds have enough cards.
func shop_packs(run: Node, kept: Array = []) -> Array[StringName]:
	var rules: GameRules = run.rules
	var kinds := KINDS.filter(func(kind: StringName) -> bool: return _available(run, kind))
	var packs: Array[StringName] = []
	for kind: StringName in kept:
		# A kept element pack keeps its element.
		var still := _pool(run, kind).size() >= rules.pack_options
		if packs.size() < rules.shop_packs and still and (kinds.has(kind) or kind == LEGENDARY):
			packs.append(kind)
			kinds.erase(kind)
	var held := packs.size()
	while packs.size() < rules.shop_packs and not kinds.is_empty():
		var kind: StringName = kinds.pop_at(run.rng.randi_range(0, kinds.size() - 1))
		if kind == &"element":
			_roll_element(run)
		packs.append(kind)
	# It takes a new place; when the lock holds them all it waits for the next shop.
	if not legendary_done and packs.size() > held and run.total_floor() >= legendary_floor(run) \
			and _available(run, LEGENDARY):
		packs[run.rng.randi_range(held, packs.size() - 1)] = LEGENDARY
		legendary_done = true
	return packs


## Pays for a pack and returns its options. Empty and nothing paid when short of gold or options.
func open(run: Node, kind: StringName) -> Array:
	var rules: GameRules = run.rules
	if _pool(run, kind).size() < rules.pack_options or not run.spend_gold(price(kind, rules)):
		return []
	return _roll(run, kind)


func _available(run: Node, kind: StringName) -> bool:
	if kind == &"element":
		return not _elements(run).is_empty()
	var pool := _pool(run, kind)
	if kind == LEGENDARY and not pool.any(func(c: CardData) -> bool: return c.rarity != CardData.Rarity.RARE):
		return false
	return pool.size() >= run.rules.pack_options


## The elements with enough spells for a pack.
func _elements(run: Node) -> Array[CardData.Element]:
	var count := {}
	for card: CardData in _pool(run, &"cards"):
		if card.element != CardData.Element.NEUTRAL:
			count[card.element] = int(count.get(card.element, 0)) + 1
	var found: Array[CardData.Element] = []
	found.assign(count.keys().filter(func(e: int) -> bool: return count[e] >= run.rules.pack_options))
	return found


## With chance rules.element_pack_build_share one of your build's elements, else any.
func _roll_element(run: Node) -> void:
	var all := _elements(run)
	var mine: Array = run.build_elements().filter(func(e: int) -> bool: return all.has(e))
	var from: Array = all
	if not mine.is_empty() and run.rng.randf() < run.rules.element_pack_build_share:
		from = mine
	element = from[run.rng.randi_range(0, from.size() - 1)]


## What a pack of this kind draws from: charms, recipes or acquirable cards of the reward pool.
func _pool(run: Node, kind: StringName) -> Array:
	match kind:
		&"charms":
			return run._charm_pool()
		&"recipes":
			return run._recipe_pack_pool()
	# Deed cards are never in a pack, also once unlocked.
	var goals: Dictionary = run.get_node("/root/CardDB").unlock_goals # No autoload name: tests compile this first.
	var pool: Array = run._offer_pool().filter(func(c: CardData) -> bool: return not UnlockRules.is_deed(c, goals))
	return pool.filter(func(c: CardData) -> bool:
		match kind:
			&"heroes":
				return c.kind == CardData.Kind.HERO
			&"cards":
				return c.is_castable()
			&"element":
				return c.is_castable() and c.element == element
			&"combo":
				return c.is_castable() and c.combo_type != CardData.ComboType.CHAIN
			&"gear":
				return c.is_gear()
			LEGENDARY:
				return (c.is_castable() or c.is_gear()) and c.rarity in [CardData.Rarity.RARE,
						CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]
		return false)


## The options of one pack; the pool has enough.
func _roll(run: Node, kind: StringName) -> Array:
	var count: int = run.rules.pack_options
	var pool := _pool(run, kind)
	match kind:
		&"heroes":
			return run._hero_offers(pool, count, false)
		&"charms":
			return run.random_charms(count)
		&"recipes":
			return run.random_recipes(count)
		&"gear":
			return run._draw_offers(pool, count, Callable(), 0.0, true)
		LEGENDARY:
			return _roll_legendary(run, pool)
	return run._draw_offers(pool, count, run._is_known_spell, run.rules.known_spell_share, true)


## One best card (Legendary with chance rules.legendary_pack_chance, else Epic), the rest Epic or Rare.
func _roll_legendary(run: Node, pool: Array) -> Array:
	var rules: GameRules = run.rules
	var of := func(rarity: CardData.Rarity) -> Array:
		return pool.filter(func(c: CardData) -> bool: return c.rarity == rarity)
	var best: Array = of.call(CardData.Rarity.LEGENDARY)
	var epics: Array = of.call(CardData.Rarity.EPIC)
	if best.is_empty() or (not epics.is_empty() and run.rng.randf() >= rules.legendary_pack_chance):
		best = epics
	var picked: Array[CardData] = [best[run.rng.randi_range(0, best.size() - 1)]]
	var rest: Array = pool.filter(func(c: CardData) -> bool:
		return c != picked[0] and c.rarity != CardData.Rarity.LEGENDARY)
	picked.append_array(run._draw_offers(rest, rules.pack_options - 1, Callable(), 0.0, true, false))
	run._shuffle(picked)
	return picked
