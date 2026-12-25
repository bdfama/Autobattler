class_name MergedHalves
extends RefCounted
## A merge takes both halves out of the hero pool and puts the merged hero in it (the kept hero's card,
## taking it levels it). It is drawn like any other hero: 1 in the number of heroes, never favoured.


## The half that was merged into another hero: never offered or taken again.
static func is_gone(deck: Array[CardInstance], data: CardData) -> bool:
	return data.kind == CardData.Kind.HERO and deck.any(func(own: CardInstance) -> bool:
		return own.data.kind == CardData.Kind.HERO and own.part == data and own.data != data)


static func is_merged(deck: Array[CardInstance], data: CardData) -> bool:
	return merged_hero(deck, data) != null


## Your merged hero that `data` offers, or null.
static func merged_hero(deck: Array[CardInstance], data: CardData) -> CardInstance:
	for own in deck:
		if data.kind == CardData.Kind.HERO and own.data == data and own.part != null:
			return own
	return null


## For one offer out of `group`: a merged hero with its flat chance, else null.
static func roll(deck: Array[CardInstance], group: Array, rng: RandomNumberGenerator) -> CardData:
	var merged := group.filter(func(c: CardData) -> bool: return is_merged(deck, c))
	if merged.is_empty() or rng.randf() * group.size() >= merged.size():
		return null
	return merged[rng.randi_range(0, merged.size() - 1)]


## `group` without the merged heroes, for the offers they did not win; all of it when nothing else is left.
static func others(deck: Array[CardInstance], group: Array) -> Array:
	var rest := group.filter(func(c: CardData) -> bool: return not is_merged(deck, c))
	return group if rest.is_empty() else rest
