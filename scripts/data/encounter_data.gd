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
## An elite led by a former boss: its first unit keeps its own HP while it does the trick.
@export var champion: bool = false
## Epic fights: the trick of the first enemy.
@export var trick: TrickData
## Normal fights: only as this fight of a world (1 = enemies that attack what is nearest, 2 = with hunters,
## see UnitData.Hunt). 0 = either.
@export_range(0, 2) var fight: int = 0
@export var enemies: Array[EncounterSlot] = []
@export var gold_min: int = 15
@export var gold_max: int = 25

## Composed in code for Eternal (EternalSquad): the encounters it was made of, a boss first; empty = a data file.
var parts: Array[EncounterData] = []
## Composed: the company of the Elites came along.
var with_mobs: bool = false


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


## Id of the battlefield that belongs to this fight alone: every final boss has its own arena, in
## every world. Empty for the other fights.
func arena() -> StringName:
	return id if final_boss else &""


## The different enemies that hunt.
func hunters() -> Array[UnitData]:
	var list: Array[UnitData] = []
	for slot in enemies:
		if slot != null and slot.unit != null and slot.unit.hunt != UnitData.Hunt.NEAREST and not list.has(slot.unit):
			list.append(slot.unit)
	return list


## "2x Goblin, Shaman": equal enemies counted together. No levels: the map does not say them.
func describe() -> String:
	var counts := {}
	for slot in enemies:
		if slot != null and slot.unit != null:
			counts[slot.unit.display_name] = counts.get(slot.unit.display_name, 0) + 1
	var parts: PackedStringArray = []
	for said: String in counts:
		parts.append(said if counts[said] == 1 else "%dx %s" % [counts[said], said])
	return ", ".join(parts)
