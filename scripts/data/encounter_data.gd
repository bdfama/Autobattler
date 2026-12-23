class_name EncounterData
extends Resource
## A group of enemies. The map shows its main element so players can prepare.

enum Kind { NORMAL, ELITE, BOSS }

@export var id: StringName
@export var display_name: String = "New Encounter"
@export var kind: Kind = Kind.NORMAL
## Only appears on this floor or later (floor 1 = first).
@export var min_floor: int = 1
## Only appears in this act or later (1 = first world).
@export var min_act: int = 1
## One of the bosses that end a world (CardDB.FINAL_BOSSES); it can end every world, in the form
## its `rule` has there. The first enemy slot is the boss unit.
@export var final_boss: bool = false
@export var rule: BossRuleData
## An elite led by a former boss: its first unit keeps its own skill and never becomes the Curser.
@export var champion: bool = false
@export var enemies: Array[EncounterSlot] = []
@export var gold_min: int = 15
@export var gold_max: int = 25


## The element most enemies have. Shown on the map.
func main_element() -> CardData.Element:
	var counts := {}
	for slot in enemies:
		if slot != null and slot.unit != null:
			counts[slot.unit.element] = counts.get(slot.unit.element, 0) + 1
	var best: CardData.Element = CardData.Element.NEUTRAL
	var best_count := 0
	for element in counts:
		if counts[element] > best_count:
			best = element
			best_count = counts[element]
	return best


## The element that picks the battlefield: a final boss fights on its own ground, whatever its
## helpers are.
func battlefield_element() -> CardData.Element:
	if final_boss and not enemies.is_empty() and enemies[0] != null and enemies[0].unit != null:
		return enemies[0].unit.element
	return main_element()


func describe() -> String:
	var names: PackedStringArray = []
	for slot in enemies:
		if slot != null and slot.unit != null:
			names.append("%s%s" % [slot.unit.display_name, " Lv%d" % slot.level if slot.level > 1 else ""])
	return ", ".join(names)
