class_name HealerSpots
extends RefCounted
## Where the Elite Healer stands (Davy): always in world 2, by chance in world 1. There is one per element.

const PREFIX := "elite_healer_"
const SURE_WORLD := 2


static func is_healer(encounter: EncounterData) -> bool:
	return encounter != null and String(encounter.id).begins_with(PREFIX)


## Narrows the Elites for a spot in this world. `spots_left`: Elite spots of the world picked after this one.
## Without a healer in a world, SURE_WORLD's last spot takes one. Elsewhere all healers count as one option.
static func narrow(run: Node, options: Array[EncounterData], spots_left: int, dice: RandomNumberGenerator) -> void:
	var healers := options.filter(is_healer)
	var others := options.filter(func(e: EncounterData) -> bool: return not is_healer(e))
	if healers.is_empty() or others.is_empty():
		return
	var met: bool = run.map.any(func(node: MapNode) -> bool: return is_healer(node.encounter) or is_healer(node.get("opening")))
	var sure: bool = run.act == SURE_WORLD and spots_left == 0
	options.assign(healers if not met and (sure or dice.randi_range(0, others.size()) == 0) else others)
