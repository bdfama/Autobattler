extends Node
## Knows every card, unit, encounter and relic in res://data, plus the GameRules.
## Drop a new .tres file in the right folder and it shows up in the game.

## Encounter ids of the bosses, at most one per world of a run. As the final boss they follow each other in the order they rotate between runs.
const FINAL_BOSSES: Array[StringName] = [&"worldeater", &"hollow_queen", &"first_champion", &"moth_empress"]

var library := ContentLibrary.new()
## Card designs by id (data/card_looks).
var card_looks: Dictionary = {}
## Target (player skill, card look or deed card) id -> UnlockGoal (data/unlock_goals).
var unlock_goals: Dictionary = {}
var rules: GameRules:
	get:
		return library.rules


func _ready() -> void:
	reload()
	SaveManager.settle_unlocks()
	SaveManager.settle_last_class()


func reload() -> void:
	library.load_all()
	BossRuleData.worlds = rules.worlds_per_run
	card_looks = ContentLibrary._load_folder("res://data/card_looks")
	unlock_goals = ContentLibrary._load_folder("res://data/unlock_goals")
	print("CardDB: %d cards, %d units, %d encounters, %d relics, %d classes" % [
		library.cards.size(), library.units.size(), library.encounters.size(), library.relics.size(), library.classes.size()])
	print("CardDB: %d perks" % library.perks.size())


## Null for an unknown id. "a+b" is the merged spell of a and b, "a+b!" the same as a Detonate.
func get_card(id: StringName) -> CardData:
	var halves := String(id).split("+")
	if halves.size() == 2:
		var a: CardData = library.cards.get(StringName(halves[0]))
		var b: CardData = library.cards.get(StringName(halves[1].trim_suffix("!")))
		return CardData.merge_of(a, b, halves[1].ends_with("!")) if a != null and b != null else null
	return library.cards.get(id)


func all_cards() -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(library.active_cards())
	list.sort_custom(_by_kind_then_name)
	return list


func unlocked_cards() -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(all_cards().filter(func(c: CardData) -> bool:
		return c.kind != CardData.Kind.CURSE and SaveManager.is_card_unlocked(c)))
	return list


## Cards this class can build a deck with, locked ones included. Totems are found in the run.
func cards_for(player_class: PlayerClassData) -> Array[CardData]:
	return all_cards().filter(func(c: CardData) -> bool:
		return c.kind != CardData.Kind.CURSE and not c.is_totem() and c.fits_class(player_class.id))


## Cards that may appear in rewards, shops, packs and picks, locked ones included: taking one
## and surviving the world unlocks it. Deed cards are not among them until their goal is reached.
func reward_pool() -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(all_cards().filter(func(c: CardData) -> bool:
		return c.in_reward_pool and c.kind != CardData.Kind.CURSE \
				and (SaveManager.is_card_unlocked(c) or not UnlockRules.is_deed(c, unlock_goals))))
	return list


## Playable classes in display order.
func all_classes() -> Array[PlayerClassData]:
	var list: Array[PlayerClassData] = []
	list.assign(library.classes.values())
	list.sort_custom(func(a: PlayerClassData, b: PlayerClassData) -> bool:
		return a.sort_order < b.sort_order if a.sort_order != b.sort_order else String(a.id) < String(b.id))
	return list


func get_class_data(id: StringName) -> PlayerClassData:
	var found: PlayerClassData = library.classes.get(id)
	if found == null and not library.classes.is_empty():
		found = all_classes()[0]
	return found


## Perks that can be offered when a card of this kind levels up, sorted by id.
func kit_perks() -> Array[PerkData]:
	var list: Array[PerkData] = []
	list.assign(library.perks.values().filter(func(p: PerkData) -> bool: return p.passive or p.skill != &""))
	list.sort_custom(func(a: PerkData, b: PerkData) -> bool: return String(a.id) < String(b.id))
	return list


func perks_for(kind: CardData.Kind) -> Array[PerkData]:
	var list: Array[PerkData] = []
	for perk: PerkData in library.perks.values():
		if perk.fits(kind) and perk.skill == &"" and not HeroRules.RULES.has(perk.rule):
			list.append(perk)
	list.sort_custom(func(a: PerkData, b: PerkData) -> bool: return String(a.id) < String(b.id))
	return list


## The fusion skill of a merged hero that keeps this unit; null when not built yet.
func fusion_of(unit: UnitData) -> FusionSkillData:
	return FusionSkillData.of(unit)


## Curse cards an elite can add to your deck.
func curse_cards() -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(all_cards().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.CURSE))
	return list


## Lasting negative effects an elite can give you.
func all_blessings() -> Array[RelicData]:
	var list: Array[RelicData] = []
	list.assign(library.blessings.values())
	list.sort_custom(func(a: RelicData, b: RelicData) -> bool: return String(a.id) < String(b.id))
	return list


func all_afflictions() -> Array[RelicData]:
	var list: Array[RelicData] = []
	list.assign(library.afflictions.values())
	list.sort_custom(func(a: RelicData, b: RelicData) -> bool: return String(a.id) < String(b.id))
	return list


## Buff tiles of one tier and zone, sorted by id.
func buff_tiles(tier: int, zone: UnitData.Zone) -> Array[BuffTileData]:
	var list: Array[BuffTileData] = []
	for tile: BuffTileData in library.buff_tiles.values():
		if tile.tier == tier and tile.zone == zone:
			list.append(tile)
	list.sort_custom(func(a: BuffTileData, b: BuffTileData) -> bool: return String(a.id) < String(b.id))
	return list


func all_relics() -> Array[RelicData]:
	var list: Array[RelicData] = []
	list.assign(library.relics.values())
	list.sort_custom(func(a: RelicData, b: RelicData) -> bool: return String(a.id) < String(b.id))
	return list


## The secret recipes of a Player, in the order of their files.
func recipes_of(class_id: StringName) -> Array[RecipeData]:
	var list: Array[RecipeData] = []
	list.assign(library.recipes.values().filter(func(r: RecipeData) -> bool: return r.for_class == class_id))
	return list


## The upgrade pages of all Players, one per element (RecipeData.is_boost), sorted by id.
func recipe_boosts() -> Array[RecipeData]:
	var list: Array[RecipeData] = []
	list.assign(library.recipes.values().filter(func(r: RecipeData) -> bool: return r.is_boost()))
	list.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return String(a.id) < String(b.id))
	return list


func all_charms() -> Array[CharmData]:
	var list: Array[CharmData] = []
	list.assign(library.charms.values())
	list.sort_custom(func(a: CharmData, b: CharmData) -> bool: return String(a.id) < String(b.id))
	return list


func encounters_for(kind: EncounterData.Kind, floor_number: int, act: int = 1) -> Array[EncounterData]:
	var list: Array[EncounterData] = []
	for e: EncounterData in library.encounters.values():
		if e.kind == kind and e.min_floor <= floor_number and e.min_act <= act:
			list.append(e)
	list.sort_custom(func(a: EncounterData, b: EncounterData) -> bool: return String(a.id) < String(b.id))
	return list


## The final bosses that exist as content, in cycle order.
func final_bosses() -> Array[StringName]:
	return FINAL_BOSSES.filter(func(id: StringName) -> bool: return final_boss_encounter(id) != null)


## Null if this is not the id of a final boss.
func final_boss_encounter(id: StringName) -> EncounterData:
	var e: EncounterData = library.encounters.get(id)
	return e if e != null and e.final_boss and id in FINAL_BOSSES else null


func _by_kind_then_name(a: CardData, b: CardData) -> bool:
	if a.kind != b.kind:
		return a.kind < b.kind
	return a.display_name < b.display_name
