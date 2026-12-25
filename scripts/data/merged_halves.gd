class_name MergedHalves
extends RefCounted
## Both halves of a merged hero are yours for the rest of the run: neither is offered or taken again.


static func has(deck: Array[CardInstance], data: CardData) -> bool:
	return data.kind == CardData.Kind.HERO and deck.any(func(own: CardInstance) -> bool:
		return own.data.kind == CardData.Kind.HERO and own.part != null and (own.data == data or own.part == data))
