class_name HealerSpots
extends RefCounted
## Where the Elite Healer stands (Davy): always in world 2, by chance in world 1. There is one per element.

const PREFIX := "elite_healer_"
const SURE_WORLD := 2


static func is_healer(encounter: EncounterData) -> bool:
	if encounter == null:
		return false
	return String(encounter.id).begins_with(PREFIX) or encounter.parts.any(
			func(part: EncounterData) -> bool: return String(part.id).begins_with(PREFIX))


## Narrows the Elites for a spot in this world. `spots_left`: Elite spots of the world picked after this one.
## In SURE_WORLD every spot is as likely and the last one never misses. Elsewhere all healers count as one option.
static func narrow(run: Node, options: Array[EncounterData], spots_left: int, dice: RandomNumberGenerator) -> void:
	var healers := options.filter(is_healer)
	var others := options.filter(func(e: EncounterData) -> bool: return not is_healer(e))
	if healers.is_empty() or others.is_empty():
		return
	var met: bool = run.map.any(func(node: MapNode) -> bool: return is_healer(node.encounter) or is_healer(node.opening))
	var misses := spots_left if run.act == SURE_WORLD else others.size()
	options.assign(healers if not met and dice.randi_range(0, misses) == 0 else others)
