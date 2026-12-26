class_name ItemRules
extends RefCounted
## Items and skills: each exists once per run. A hero may hold any rarity in every slot.


## In the bag or worn, also as half of a fused card.
static func owned(deck: Array[CardInstance], data: CardData) -> bool:
	return data.is_gear() and deck.any(func(own: CardInstance) -> bool: return own.data == data or own.part == data)
