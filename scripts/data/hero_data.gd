class_name HeroData
extends Resource
## A playable hero with its starting deck.

@export var id: StringName
@export var display_name: String = "New Hero"
@export var max_hp: int = 70
@export var art: Texture2D
@export var energy_per_turn: int = 3
@export var cards_per_turn: int = 4
@export var starting_gold: int = 99
@export var starting_deck: Array[CardData] = []
