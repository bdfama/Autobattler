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
var player_skills: Dictionary = {} ## StringName -> CardData, the skills of the classes
var recipes: Dictionary = {} ## StringName -> RecipeData
var boss_rules: Dictionary = {} ## StringName -> BossRuleData
var boss_skills: Dictionary = {} ## StringName -> BossSkillData
var bans: Dictionary = {} ## StringName -> BanData
var tricks: Dictionary = {} ## StringName -> TrickData
var achievements: Dictionary = {} ## StringName -> AchievementData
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
	recipes = _load_folder(root.path_join("recipes"))
	boss_rules = _load_folder(root.path_join("boss_rules"))
	boss_skills = _load_folder(root.path_join("boss_skills"))
	bans = _load_folder(root.path_join("bans"))
	tricks = _load_folder(root.path_join("tricks"))
	player_skills = _load_folder(root.path_join("player_skills"))
	achievements = _load_folder(root.path_join("achievements"))
	for unit: UnitData in units.values():
		if unit.hero_class != null:
			unit.use_class()
	BattleSim.combos.assign(combos.values())
	BattleSim.bridges.assign(bridges.values())
	BattleSim.relic_pool.assign(relics.values())
	var rules_path := root.path_join("rules.tres")
	rules = load(rules_path) if ResourceLoader.exists(rules_path) else GameRules.new()
	rules.use_worlds(rules.worlds_per_run)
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
	if deck.size() != player_class.deck_size():
		return "Deck needs exactly %d cards (now %d)." % [player_class.deck_size(), deck.size()]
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
		if counts[card] > max_copies(card, player_class):
			return copy_refusal(card, player_class)
	if player_class.hero_limit > 0 and hero_count(deck) != player_class.hero_limit:
		return "%s decks have exactly %d hero%s." % [player_class.display_name, player_class.hero_limit,
				"" if player_class.hero_limit == 1 else "es"]
	if player_class.item_limit > 0 and item_count(deck) != player_class.item_limit:
		return "%s decks have exactly %d item%s." % [player_class.display_name, player_class.item_limit,
				"" if player_class.item_limit == 1 else "s"]
	return ""


## A hero card, not a totem.
static func is_hero(card: CardData) -> bool:
	return card.kind == CardData.Kind.HERO and not card.is_totem()


static func hero_count(deck: Array[CardData]) -> int:
	return deck.filter(is_hero).size()


## True if the class limits its heroes and `deck` has no room for this one.
static func over_hero_limit(deck: Array[CardData], card: CardData, player_class: PlayerClassData) -> bool:
	return player_class.hero_limit > 0 and is_hero(card) and hero_count(deck) >= player_class.hero_limit


static func item_count(deck: Array[CardData]) -> int:
	return deck.filter(func(c: CardData) -> bool: return c.is_gear()).size()


## True if the class limits its items and `deck` has no room for this one.
static func over_item_limit(deck: Array[CardData], card: CardData, player_class: PlayerClassData) -> bool:
	return player_class.item_limit > 0 and card.is_gear() and item_count(deck) >= player_class.item_limit


## No room for this hero or item.
static func over_limit(deck: Array[CardData], card: CardData, player_class: PlayerClassData) -> bool:
	return over_hero_limit(deck, card, player_class) or over_item_limit(deck, card, player_class)


## Copies of this card a deck you build may hold. Own cards of the class are fixed; during a run
## you can own more.
func max_copies(card: CardData, player_class: PlayerClassData) -> int:
	var own := player_class.own_cards.count(card)
	if own > 0:
		return own
	if not card.is_castable() or _single_kind(card) != "":
		return 1
	return rules.max_spell_copies


## Why a deck can't hold more of this card than max_copies().
func copy_refusal(card: CardData, player_class: PlayerClassData) -> String:
	var kind := _single_kind(card)
	if kind != "" and not player_class.own_cards.has(card):
		return "%s: only 1 of the same %s card in a deck." % [card.display_name, kind]
	return "Max %d copies of %s." % [max_copies(card, player_class), card.display_name]


## "Detonate" or "Legendary" for a card that is one of a kind in a deck, else "".
static func _single_kind(card: CardData) -> String:
	if card.combo_type == CardData.ComboType.DETONATE:
		return "Detonate"
	return "Legendary" if card.rarity == CardData.Rarity.LEGENDARY else ""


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
