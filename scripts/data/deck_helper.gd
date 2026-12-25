class_name DeckHelper
extends RefCounted
## Builds a deck in three steps (hero, item, elements) for a class with one hero. Same input, same deck.

enum Role { DAMAGE, BRIDGE, HEAL, DETONATE }

## Which combat slot wants what; every other slot wants damage. The last slot wants the Detonate.
const BRIDGE_SLOTS: Array[int] = [1, 4]
const HEAL_SLOT := 2
## At most one healing card per this many combat cards.
const CARDS_PER_HEAL := 5
const EXPENSIVE_COST := 3


static func heroes(player_class: PlayerClassData) -> Array[CardData]:
	var list := _open_cards(player_class).filter(ContentLibrary.is_hero)
	list.sort_custom(func(a: CardData, b: CardData) -> bool:
		return a.element < b.element if a.element != b.element else String(a.id) < String(b.id))
	return list


## `for_hero`: the items that suit this hero, best first; else all the other open items.
static func items(player_class: PlayerClassData, hero: CardData, for_hero: bool) -> Array[CardData]:
	var list := _open_cards(player_class).filter(func(c: CardData) -> bool:
		return c.is_gear() and (_fit(c, hero) > 0) == for_hero)
	list.sort_custom(func(a: CardData, b: CardData) -> bool:
		var first := _fit(a, hero)
		var second := _fit(b, hero)
		return first > second if first != second else String(a.id) < String(b.id))
	return list


static func opposite(element: CardData.Element) -> CardData.Element:
	for pair: Array in TeamMult.OPPOSITES:
		if element in pair:
			return pair[1] if pair[0] == element else pair[0]
	return CardData.Element.NEUTRAL


## Own cards, the hero, the item and combat cards of `elements` (none given: all of them).
static func build(player_class: PlayerClassData, hero: CardData, item: CardData,
		elements: Array[CardData.Element]) -> Array[CardData]:
	var deck: Array[CardData] = []
	deck.assign(player_class.own_cards)
	deck.append(hero)
	deck.append(item)
	var order := _turn_order(hero, elements)
	var pool := _open_cards(player_class).filter(func(c: CardData) -> bool: return c.is_castable())
	var picked: Array[CardData] = []
	var slots := player_class.deck_size() - deck.size()
	for slot in slots:
		var role := Role.DAMAGE
		if slot == slots - 1:
			role = Role.DETONATE
		elif slot in BRIDGE_SLOTS:
			role = Role.BRIDGE
		elif slot == HEAL_SLOT:
			role = Role.HEAL
		var next := _pick(pool, deck, picked, order[slot % order.size()], role, slots, player_class)
		if next == null:
			break
		picked.append(next)
		deck.append(next)
	return deck


## The chosen elements once each, the hero's own first and its opposite next, so they get the spare cards.
static func _turn_order(hero: CardData, elements: Array[CardData.Element]) -> Array[CardData.Element]:
	var chosen: Array[CardData.Element] = elements if not elements.is_empty() else CardData.ELEMENTS
	var order: Array[CardData.Element] = []
	for element: CardData.Element in [hero.element, opposite(hero.element)] + chosen:
		if element in chosen and not order.has(element):
			order.append(element)
	return order


## The best card for this slot: of its element, else of the opposite, else of any.
static func _pick(pool: Array[CardData], deck: Array[CardData], picked: Array[CardData], element: CardData.Element,
		role: Role, slots: int, player_class: PlayerClassData) -> CardData:
	var library: ContentLibrary = _autoload("CardDB").library
	var heals := picked.filter(_heals).size()
	var expensive := picked.any(func(c: CardData) -> bool: return c.cost >= EXPENSIVE_COST)
	var detonates := deck.any(_detonates)
	var open := pool.filter(func(c: CardData) -> bool:
		return deck.count(c) < library.max_copies(c, player_class) \
				and not (expensive and c.cost >= EXPENSIVE_COST) \
				and not (detonates and _detonates(c)) \
				and not (heals >= slots / CARDS_PER_HEAL and _heals(c)))
	for wanted: CardData.Element in [element, opposite(element), CardData.Element.NEUTRAL]:
		# NEUTRAL stands for "any element" here.
		var found := open.filter(func(c: CardData) -> bool:
			return wanted == CardData.Element.NEUTRAL or c.element == wanted)
		if found.is_empty():
			continue
		found.sort_custom(func(a: CardData, b: CardData) -> bool:
			return _rank(a, role, deck) < _rank(b, role, deck))
		return found[0]
	return null


## Lower is better: fits the role, then no third copy, then cheap, then not in the deck yet.
static func _rank(card: CardData, role: Role, deck: Array[CardData]) -> Array:
	var is_role := Role.DAMAGE
	if _detonates(card):
		is_role = Role.DETONATE
	elif _heals(card):
		is_role = Role.HEAL
	elif card.combo_type == CardData.ComboType.BRIDGE:
		is_role = Role.BRIDGE
	var miss := 0
	if is_role != role or (role == Role.DAMAGE and not _damages(card)):
		# Stand-ins, best first: a damaging Chain card, another Chain card, healing, a Bridge, a Detonate.
		match is_role:
			Role.DAMAGE:
				miss = 1 if _damages(card) else 2
			Role.HEAL:
				miss = 3
			Role.BRIDGE:
				miss = 4
			Role.DETONATE:
				miss = 5
	return [miss, maxi(deck.count(card) - 1, 0), card.cost, deck.count(card), String(card.id)]


static func _detonates(card: CardData) -> bool:
	return card.combo_type == CardData.ComboType.DETONATE


static func _heals(card: CardData) -> bool:
	return card.spell_group == CardData.SpellGroup.HEALING or card.effects.any(func(e: Effect) -> bool:
		return e is HealEffect or e is ReviveEffect)


## Hits enemies, at once or over time.
static func _damages(card: CardData) -> bool:
	return card.effects.any(func(e: Effect) -> bool:
		if e == null or not e.targets_enemies():
			return false
		if e is ApplyStatusEffect:
			return e.status in [BattleUnit.Status.BURN, BattleUnit.Status.POISON]
		return e is DamageEffect or e is CountDamageEffect)


## How well an item suits a hero: 2 for its element, 1 for a stat the hero's class scales with; 0 = not.
static func _fit(item: CardData, hero: CardData) -> int:
	var score := 2 if item.element == hero.element else 0
	var type: HeroClassData = hero.unit.hero_class if hero.unit != null else null
	if type == null:
		return score
	var attack := item.bonus_attack > 0 or item.bonus_attack_per_level > 0 or item.bonus_strength > 0 \
			or item.bonus_attacks > 0.0 or not item.item_on_hit_effects.is_empty() or item.every_n_attacks > 0
	var magic := item.bonus_magic_per_level > 0 or item.gear_skill != &""
	var defense := item.bonus_defense_per_level > 0 or item.bonus_block > 0
	var suits := false
	match type.scaling:
		HeroClassData.Scaling.STRENGTH:
			suits = attack
		HeroClassData.Scaling.STRENGTH_CRIT:
			suits = attack or item.bonus_crit > 0
		HeroClassData.Scaling.MAGIC:
			suits = magic
		HeroClassData.Scaling.MAGIC_DEFENSE:
			suits = magic or defense
		HeroClassData.Scaling.DEFENSE_HP:
			suits = defense or item.bonus_hp > 0 or item.bonus_hp_per_level > 0
	return score + (1 if suits else 0)


## Cards this class may put in a deck now: no curses, totems, shelved or granted-only cards.
static func _open_cards(player_class: PlayerClassData) -> Array[CardData]:
	var save := _autoload("SaveManager")
	var list: Array[CardData] = []
	list.assign(_autoload("CardDB").library.active_cards().filter(func(c: CardData) -> bool:
		return c.kind != CardData.Kind.CURSE and not c.is_totem() and c.fits_class(player_class.id) \
				and (c.in_reward_pool or player_class.starting_deck.has(c)) \
				and save.can_use_in_deck(c, player_class)))
	return list


## By path: data classes also compile in headless scripts, before the autoload names exist.
static func _autoload(node_name: String) -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node(node_name)
