class_name PlayerClassData
extends Resource
## A playable character ("you"): chosen before a run. Sets your HP, gold,
## starting deck and a passive bonus that lasts the whole run.

@export var id: StringName
@export var display_name: String = "New Class"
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

@export_group("Run start")
@export var max_hp: int = 600
@export var starting_gold: int = 50
## The deck this class starts with until the player saves their own.
@export var starting_deck: Array[CardData] = []
## Your own skills in a fight, shown beside your figure: a Detonate and a Chain or Bridge. They cost
## no energy and charge with time. The cards are in data/player_skills.
@export var skills: Array[CardData] = []
## Every skill this class can pick from; `skills` is the default pair (Detonate, then Chain or Bridge).
@export var skill_pool: Array[CardData] = []
## Passive bonus for the whole run. Works like a relic, but is not in the relic pool.
@export var passive: RelicData


func passive_text() -> String:
	return passive.build_description() if passive != null else ""
