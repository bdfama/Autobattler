class_name MapNode
extends RefCounted
## One stop on the run map.

enum Type { FIGHT, ELITE, SHOP, REST, TREASURE, BOSS, WELL }

const TYPE_NAMES := {
	Type.FIGHT: "Fight",
	Type.ELITE: "Epic",
	Type.SHOP: "Shop",
	Type.REST: "Rest",
	Type.TREASURE: "Relic",
	Type.BOSS: "Boss",
	Type.WELL: "Well",
}

var index: int
var floor_index: int ## 0-based.
var x: float ## 0..1 horizontal position on the map.
var type: Type = Type.FIGHT
var encounter: EncounterData ## Fights only.
## Round 1 of a fight in two rounds, `encounter` is then the last one; null = one round.
var opening: EncounterData
## Random passives of the enemies (UnitPassives.draw): "main" / "opening" -> {enemy slot index: Array[StringName] of ids}.
var passives: Dictionary = {}
var next: Array[int] = [] ## Indices of reachable nodes on the next floor.


func is_battle() -> bool:
	return type == Type.FIGHT or type == Type.ELITE or type == Type.BOSS


func label() -> String:
	return TYPE_NAMES[type]
