class_name EncounterData
extends Resource
## A group of enemies the player can meet on the map.

enum Kind { NORMAL, ELITE, BOSS }

@export var id: StringName
@export var kind: Kind = Kind.NORMAL
@export var enemies: Array[EnemyData] = []
@export var gold_min: int = 15
@export var gold_max: int = 25
