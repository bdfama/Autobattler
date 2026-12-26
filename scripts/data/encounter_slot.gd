class_name EncounterSlot
extends Resource
## One enemy in an encounter: which unit, its level and where it stands.
## Enemy rows are 0 (back) to 4 (front). Columns 0 to 6.

@export var unit: UnitData
@export_range(1, 4) var level: int = 1
@export var cell: Vector2i = Vector2i(3, 3)
## An Elite: the enemy that leads an Epic, also when it stands beside another Elite or a boss (Eternal).
## Only set on composed encounters (EncounterData.parts); elsewhere the first enemy of an Epic is it.
@export var elite: bool = false
