class_name ContentLibrary
extends RefCounted
## Loads every content resource from the data folders (subfolders included).
## Used by the CardDB autoload and by headless tests.

const DATA_ROOT := "res://data"

var cards: Dictionary = {} ## StringName -> CardData
var units: Dictionary = {} ## StringName -> UnitData (heroes and enemies)
var encounters: Dictionary = {} ## StringName -> EncounterData
var relics: Dictionary = {} ## StringName -> RelicData
var classes: Dictionary = {} ## StringName -> PlayerClassData
var perks: Dictionary = {} ## StringName -> PerkData
var afflictions: Dictionary = {} ## StringName -> RelicData (negative, from elites)
var combos: Dictionary = {} ## StringName -> SkillComboData
var bridges: Dictionary = {} ## StringName -> SkillComboData, what a Bridge between two elements does
var blessings: Dictionary = {} ## StringName -> RelicData (temporary buffs bought at wells)
var hero_classes: Dictionary = {} ## StringName -> HeroClassData
var buff_tiles: Dictionary = {} ## StringName -> BuffTileData
var player_skills: Dictionary = {} ## StringName -> CardData, the skills of the classes
var charms: Dictionary = {} ## StringName -> CharmData
var recipes: Dictionary = {} ## StringName -> RecipeData
var boss_rules: Dictionary = {} ## StringName -> BossRuleData
var boss_skills: Dictionary = {} ## StringName -> BossSkillData
var rules: GameRules


func load_all(root: String = DATA_ROOT) -> void:
	cards = _load_folder(root.path_join("cards"))
	units = _load_folder(root.path_join("units"))
	encounters = _load_folder(root.path_join("encounters"))
	relics = _load_folder(root.path_join("relics"))
	classes = _load_folder(root.path_join("classes"))
	perks = _load_folder(root.path_join("perks"))
	afflictions = _load_folder(root.path_join("afflictions"))
	blessings = _load_folder(root.path_join("blessings"))
	combos = _load_folder(root.path_join("combos"))
	bridges = _load_folder(root.path_join("bridges"))
	hero_classes = _load_folder(root.path_join("hero_classes"))
	buff_tiles = _load_folder(root.path_join("buff_tiles"))
	charms = _load_folder(root.path_join("charms"))
	recipes = _load_folder(root.path_join("recipes"))
	boss_rules = _load_folder(root.path_join("boss_rules"))
	boss_skills = _load_folder(root.path_join("boss_skills"))
	player_skills = _load_folder(root.path_join("player_skills"))
	for unit: UnitData in units.values():
		if unit.hero_class != null:
			unit.use_class()
	BattleSim.combos.assign(combos.values())
	BattleSim.bridges.assign(bridges.values())
	BattleSim.relic_pool.assign(relics.values())
	var rules_path := root.path_join("rules.tres")
	rules = load(rules_path) if ResourceLoader.exists(rules_path) else GameRules.new()
	UnitData.attack_tempo = rules.attack_tempo
	BattleSim.hero_pairs = rules.hero_element_pairs


## Every card that is in the game, so without the shelved ones. Take random or listed cards from
## here; `cards` keeps all of them for loading by id.
func active_cards() -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(cards.values().filter(func(c: CardData) -> bool: return not c.shelved))
	return list


func card_or_player_skill(id: StringName) -> CardData:
	return cards.get(id, player_skills.get(id))


## Checks a deck against the rules of its class. Returns "" when valid, else the problem.
func validate_deck(deck: Array[CardData], player_class: PlayerClassData) -> String:
	var groups := [
		["combat cards", player_class.deck_cards, deck.filter(func(c: CardData) -> bool: return c.is_combat_card())],
		["skills", player_class.deck_skills, deck.filter(func(c: CardData) -> bool: return c.is_gear())],
		["heroes", player_class.deck_heroes, deck.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)],
	]
	for group: Array in groups:
		if group[2].size() != group[1]:
			return "Deck needs exactly %d %s (now %d)." % [group[1], group[0], group[2].size()]
	var counts := {}
	for card in deck:
		counts[card] = counts.get(card, 0) + 1
	var own := {}
	for card in player_class.own_cards:
		own[card] = own.get(card, 0) + 1
	for card: CardData in own:
		if counts.get(card, 0) < own[card]:
			return "%s decks always have %d copies of %s." % [player_class.display_name, own[card], card.display_name]
	for card: CardData in counts:
		var limit: int = own.get(card, rules.max_spell_copies if card.is_castable() else 1)
		if counts[card] > limit:
			return "Max %d copies of %s." % [limit, card.display_name]
	return ""


static func _load_folder(path: String) -> Dictionary:
	var found := {}
	_load_into(path, found)
	return found


static func _load_into(path: String, found: Dictionary) -> void:
	for entry in ResourceLoader.list_directory(path):
		if entry.ends_with("/"):
			_load_into(path.path_join(entry.trim_suffix("/")), found)
			continue
		if not (entry.ends_with(".tres") or entry.ends_with(".res")):
			continue
		var res := load(path.path_join(entry))
		if res == null or not ("id" in res):
			push_warning("Skipping %s: not a content resource" % entry)
			continue
		if String(res.id) == "":
			res.id = StringName(entry.get_basename())
		if found.has(res.id):
			push_warning("Duplicate content id '%s' in %s" % [res.id, path])
		found[res.id] = res
