class_name Combatant
extends RefCounted
## Runtime state of the hero or one enemy inside a CombatSim.

enum Status {
	BURN, ## Lose HP equal to stacks at turn start, then -1 stack.
	POISON, ## Lose HP equal to stacks at turn start, then -1 stack. Ignores block.
	REGEN, ## Heal HP equal to stacks at turn start, then -1 stack.
	STRENGTH, ## +1 damage per stack on every hit. Lasts the whole combat.
	WEAK, ## Deal 25% less damage. -1 stack per turn.
}

const STATUS_NAMES := {
	Status.BURN: "Burn",
	Status.POISON: "Poison",
	Status.REGEN: "Regen",
	Status.STRENGTH: "Strength",
	Status.WEAK: "Weak",
}

var id: String
var display_name: String
var is_player: bool = false
var max_hp: int = 1
var hp: int = 1
var block: int = 0
var statuses: Dictionary = {} ## Status -> stacks
var enemy_data: EnemyData
var next_action: EnemyAction


func is_alive() -> bool:
	return hp > 0


func get_status(status: Status) -> int:
	return statuses.get(status, 0)


func change_status(status: Status, amount: int) -> void:
	var value: int = get_status(status) + amount
	if value <= 0:
		statuses.erase(status)
	else:
		statuses[status] = value


func snapshot() -> Dictionary:
	var named := {}
	for s in statuses:
		named[STATUS_NAMES[s]] = statuses[s]
	var data := {"hp": hp, "max_hp": max_hp, "block": block, "statuses": named}
	if next_action != null:
		data["intent"] = "%s: %s" % [next_action.display_name, next_action.describe()]
	return data
