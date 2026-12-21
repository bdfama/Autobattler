class_name EnemyData
extends Resource
## One enemy type. Its actions run in order (or randomly) every turn.

@export var id: StringName
@export var display_name: String = "New Enemy"
@export var element: CardData.Element = CardData.Element.NEUTRAL
@export var max_hp: int = 20
@export var art: Texture2D
@export var actions: Array[EnemyAction] = []
## Off: actions loop in order. On: pick a random action each turn.
@export var random_order: bool = false
