extends Node
## Knows every card, enemy, hero and encounter in res://data.
## Drop a new .tres file in the right folder and it shows up in the game.

var library := ContentLibrary.new()


func _ready() -> void:
	reload()


func reload() -> void:
	library.load_all()
	print("CardDB: %d cards, %d enemies, %d heroes, %d encounters" % [
		library.cards.size(), library.enemies.size(),
		library.heroes.size(), library.encounters.size()])


func get_card(id: StringName) -> CardData:
	return library.cards.get(id)


func all_cards() -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(library.cards.values())
	list.sort_custom(func(a: CardData, b: CardData) -> bool: return String(a.id) < String(b.id))
	return list


func all_heroes() -> Array[HeroData]:
	var list: Array[HeroData] = []
	list.assign(library.heroes.values())
	return list


## Cards that may appear in rewards and shops for this save.
func reward_pool() -> Array[CardData]:
	var list: Array[CardData] = []
	for card in all_cards():
		if card.in_reward_pool and card.rarity != CardData.Rarity.STARTER and SaveManager.is_card_unlocked(card):
			list.append(card)
	return list


func encounters_of(kind: EncounterData.Kind) -> Array[EncounterData]:
	var list: Array[EncounterData] = []
	for e: EncounterData in library.encounters.values():
		if e.kind == kind:
			list.append(e)
	list.sort_custom(func(a: EncounterData, b: EncounterData) -> bool: return String(a.id) < String(b.id))
	return list
