class_name StarterLevels
extends RefCounted
## The starter hero of a class with a hero limit (David): the shop sells one level of it per world,
## and nothing else gives it one (the free level of a world boss aside). One lives in
## RunState.starter_levels and is saved with the run. Without ids (Gwyn, old saves) nothing changes.

## Card ids of the starter and of the heroes that replaced a fallen one.
var ids: Array[StringName] = []
## The act (world) whose shop level is taken, 0 before the first.
var bought_act: int = 0


func note(data: CardData) -> void:
	if not ids.has(data.id):
		ids.append(data.id)


## A starter or a merged hero with a starter in it.
func holds(hero: CardInstance) -> bool:
	return ids.has(hero.data.id) or (hero.part != null and ids.has(hero.part.id))


## Taking `data` would level an owned starter.
func owns(deck: Array[CardInstance], data: CardData) -> bool:
	return data.kind == CardData.Kind.HERO and deck.any(func(own: CardInstance) -> bool:
		return own.data == data and holds(own))


## Packs, rewards, recruits and drawn shop places never offer it.
func is_starter(deck: Array[CardInstance], data: CardData) -> bool:
	return data.kind == CardData.Kind.HERO and (ids.has(data.id) or owns(deck, data))


## The level of this world is taken.
func is_spent(run: Node, data: CardData) -> bool:
	return bought_act == run.act and owns(run.deck, data)


## The starter card every shop must sell now, or null.
func due(run: Node) -> CardData:
	for own: CardInstance in run.deck:
		if own.data.kind == CardData.Kind.HERO and holds(own) and run.can_acquire(own.data):
			return own.data
	return null
