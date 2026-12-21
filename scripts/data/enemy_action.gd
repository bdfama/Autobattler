class_name EnemyAction
extends Resource
## One move of an enemy, built from the same effects as cards.

@export var display_name: String = "Attack"
@export var effects: Array[Effect] = []


func describe() -> String:
	var parts: PackedStringArray = []
	for effect in effects:
		if effect != null:
			parts.append(effect.describe(0))
	return ". ".join(parts)
