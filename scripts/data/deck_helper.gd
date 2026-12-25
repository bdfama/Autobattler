class_name DeckHelper
extends RefCounted
## What the deck helper offers per step (hero, item, starter cards) for a class with one hero.
## The player picks everything; nothing is filled in.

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


## Every open combat card of these elements, by element, cost and name. Own cards are always in the deck.
static func cards(player_class: PlayerClassData, elements: Array[CardData.Element]) -> Array[CardData]:
	var list := _open_cards(player_class).filter(func(c: CardData) -> bool:
		return c.is_castable() and c.element in elements and not player_class.own_cards.has(c))
	list.sort_custom(func(a: CardData, b: CardData) -> bool:
		var first := [CardData.ELEMENTS.find(a.element), a.cost, a.display_name]
		return first < [CardData.ELEMENTS.find(b.element), b.cost, b.display_name])
	return list


## How many starter cards the player picks, next to the own cards, the hero and the item.
static func slots(player_class: PlayerClassData) -> int:
	return player_class.deck_size() - player_class.own_cards.size() - 2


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
