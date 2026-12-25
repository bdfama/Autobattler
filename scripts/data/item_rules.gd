class_name ItemRules
extends RefCounted
## Items and skills: each exists once per run, and a hero holds at most one Legendary of them.


## In the bag or worn, also as half of a fused card.
static func owned(deck: Array[CardInstance], data: CardData) -> bool:
	return data.is_gear() and deck.any(func(own: CardInstance) -> bool: return own.data == data or own.part == data)


static func is_legendary(item: CardInstance) -> bool:
	return item.data.rarity == CardData.Rarity.LEGENDARY \
			or (item.part != null and item.part.rarity == CardData.Rarity.LEGENDARY)


## Why `item` can't go on `hero` in `slot` (-1: a free one), or "". With a `from` holder, the item
## it replaces goes back there and has to fit too.
static func legendary_refusal(item: CardInstance, hero: CardInstance, slot: int, from: CardInstance = null) -> String:
	var reason := _second_legendary(item, hero, slot)
	if reason == "" and from != null and from != hero and slot >= 0 and slot < hero.items.size():
		reason = _second_legendary(hero.items[slot], from, from.items.find(item))
	return reason


static func _second_legendary(item: CardInstance, hero: CardInstance, slot: int) -> String:
	if hero.is_you or not is_legendary(item):
		return ""
	for i in hero.items.size():
		if i != slot and hero.items[i] != item and is_legendary(hero.items[i]):
			return "%s holds a Legendary item already." % hero.base_name()
	return ""


## Old saves: every Legendary after a hero's first goes back to the bag.
static func settle(heroes: Array[CardInstance]) -> void:
	for hero in heroes:
		for item: CardInstance in hero.items.filter(is_legendary).slice(1):
			hero.items.erase(item)
			item.locked = false
