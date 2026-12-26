class_name PlayerClassData
extends Resource
## A playable character ("you"): chosen before a run. Sets your HP, gold,
## starting deck and a passive bonus that lasts the whole run.

@export var id: StringName
@export var display_name: String = "New Class"
## The character's own name, shown where the Player appears. Empty = "You".
@export var player_name: String = ""
## Face of the Player, drawn like a hero portrait (160x160). Null = the pixel figure.
@export var portrait: Texture2D
@export_multiline var description: String = ""
@export var element: CardData.Element = CardData.Element.NEUTRAL
## Portrait or 48x48 sprite. Empty = colored placeholder.
@export var art: Texture2D
## The figure next to the board: a folder picture like hero art (see PlayerFigure).
## Null = the default figure.
@export var figure: Texture2D
## Full-size figure and backdrop of the Player setup screen.
@export var big_art: Texture2D
@export var setup_background: Texture2D
## Card design (data/card_looks) of this class, unless the player picked another.
@export var card_look: StringName = &"gold"
## Lower numbers are listed first in the class select screen.
@export var sort_order: int = 0

## False: heroes in the deck never stand on the board. Some of them (RunState.companions) give
## their skill cards in a fight, on a timer. Their gear slots are closed.
@export var places_heroes: bool = true
## You yourself can wear items. When not, You have no item slots at all.
@export var you_wears_items: bool = true
## Spells can be merged (RunState.merge_spells). Classes that place heroes merge those instead.
@export var merges_spells: bool = false
## A level on a spell or player card comes with a perk to pick. False: it only raises its numbers.
@export var spell_perks: bool = true
## Class (id) that must have won a run before this one can be chosen. Empty = open from the start.
@export var unlocked_by: StringName

@export_group("Run start")
@export var max_hp: int = 100
## Enemies have this many times their HP against this class, per world (the last one holds after
## that), so that a class that hits harder still gets long fights. Empty = x1.
@export var enemy_hp_per_act: Array[float] = []
## The same for the attack of enemies.
@export var enemy_attack_per_act: Array[float] = []
## How many enemies go for You each turn (MarkRules), in a normal fight, an Epic and a boss fight. Empty = none.
@export var marks: Array[int] = []
## Damage of this class's cards and own skills per world, so that a card still takes a visible bite
## out of the bigger health bars of later worlds. Empty = x1.
@export var card_power_per_act: Array[float] = []
## Part of the damage of an enemy hit that reaches You (0.25 = 25%).
@export var damage_taken: float = 0.25
@export var starting_gold: int = 50
## A whole recipe brewed in a fight pays recipe_gold + recipe_gold_per_right per right card.
@export var recipe_gold: int = 0
@export var recipe_gold_per_right: int = 0
## The deck this class starts with until the player saves their own.
@export var starting_deck: Array[CardData] = []
## The cards, skills and heroes of the starting deck. Together they are the size of every deck of this
## class (deck_size()); the mix is up to the player.
@export var deck_cards: int = 20
@export var deck_skills: int = 3
@export var deck_heroes: int = 5
## A deck holds exactly this many heroes, and a run starts with them on the bench, without a start
## hero pick. 0 = any mix.
@export var hero_limit: int = 0
## The same for items and skills (is_gear()): exactly this many, in the bag from the start, without
## a start item pick. 0 = any mix.
@export var item_limit: int = 0
## Fixed copies every deck of this class contains.
@export var own_cards: Array[CardData] = []
## Cards every run starts with, on top of the deck.
@export var starting_extras: Array[CardData] = []
## Your own skills in a fight, shown beside your figure: an ultimate (a Detonate) and a signature (a Chain or
## Bridge). They cost no energy; the ultimate fills with what you do, the other with turns. The cards are in
## data/player_skills.
@export var skills: Array[CardData] = []
## Every skill this class can pick from; `skills` is the default pair (ultimate, then signature).
@export var skill_pool: Array[CardData] = []
## What fills the meter of the ultimate (0..100): "hero_skill" (a hero's skill card played), "kill" (an enemy
## died), "card" (a card from the hand), "detonate" (on top, any Detonate card or skill) -> points.
@export var ultimate_gains: Dictionary = {}
## Passive bonus for the whole run. Works like a relic, but is not in the relic pool.
@export var passive: RelicData


const FOLDER := "res://data/classes"

static var _all: Array[PlayerClassData] = []
## The class the deck builder shows (its tab). Card texts name the figure of this class outside a run.
static var viewed: PlayerClassData = null


## `ultimate_gains` of the class this ultimate belongs to.
static func gains_for(card: CardData) -> Dictionary:
	if _all.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			var found := load(FOLDER.path_join(file)) as PlayerClassData
			if found != null:
				_all.append(found)
	for player in _all:
		if player.skill_pool.has(card):
			return player.ultimate_gains
	return {}


## The class whose figure card texts name: the run's, else the deck builder's tab, else the class
## last chosen, else the Warrior (David). Never empty.
static func figure_class() -> PlayerClassData:
	var player := current()
	if player == null:
		player = viewed
	var root := (Engine.get_main_loop() as SceneTree).root
	var card_db: Node = root.get_node_or_null("CardDB")
	var save: Node = root.get_node_or_null("SaveManager")
	if player == null and card_db != null and save != null:
		player = card_db.call("get_class_data", StringName(save.get("last_class")))
	if player == null and card_db != null:
		player = card_db.call("get_class_data", &"warrior")
	return player


## The figure's name in card texts, in capitals: "DAVID", or "GWYN" for Gwyn.
static func card_name() -> String:
	var player := figure_class()
	var who := player.player_name if player != null and player.player_name != "" else "David"
	return who.to_upper()


## Card and relic texts write the figure as {you}; this puts card_name() in its place.
static func fill_you(text: String) -> String:
	return text.replace("{you}", card_name()) if text.contains("{you}") else text


## The class of the current run, null without one. (Looked up by path: data classes also
## compile in headless scripts, before the autoload names exist.)
static func current() -> PlayerClassData:
	var run: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("RunState")
	return run.get("player_class") if run != null else null


## What to call the Player of this run: player_name, else "You".
static func you_name() -> String:
	var player := current()
	return player.player_name if player != null and player.player_name != "" else "You"


static func you_portrait() -> Texture2D:
	var player := current()
	return player.portrait if player != null else null


func enemy_hp_factor(act: int) -> float:
	return GameRules.per_act(enemy_hp_per_act, act)


func card_power(act: int) -> float:
	return GameRules.per_act(card_power_per_act, act)


func enemy_attack_factor(act: int) -> float:
	return GameRules.per_act(enemy_attack_per_act, act)


func marks_in(kind: EncounterData.Kind) -> int:
	return 0 if marks.is_empty() else marks[mini(int(kind), marks.size() - 1)]


func passive_text() -> String:
	return passive.build_description() if passive != null else ""


func deck_size() -> int:
	return deck_cards + deck_skills + deck_heroes
