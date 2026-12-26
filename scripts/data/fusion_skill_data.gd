class_name FusionSkillData
extends Resource
## The extra skill a merged hero gets from the half you keep (data/fusion_skills/<unit id>.tres).
## The rules are in scripts/battle/fusion_rules.gd; all numbers live in `values`.

const FOLDER := "res://data/fusion_skills"

## The unit id of the hero it belongs to.
@export var id: StringName
@export var display_name: String = ""
## {placeholders} are keys of `values`; "damage_power" is shown as {damage}, its amount.
@export_multiline var description: String = ""
## Keys ending in "_power" are power factors (like HeroSkill.TEMPLATES), the rest plain numbers.
@export var values: Dictionary = {}


## Null when the hero has no fusion skill yet.
static func of(unit: UnitData) -> FusionSkillData:
	if unit == null:
		return null
	var path := "%s/%s.tres" % [FOLDER, unit.id]
	return load(path) as FusionSkillData if ResourceLoader.exists(path) else null


func value(key: String) -> float:
	return float(values.get(key, 0.0))


## `power` is the skill power it is cast with; negative = that of the unit on its own.
func describe(unit: UnitData, level: int, power: float = -1.0) -> String:
	return PlayerClassData.fill_you(_describe(unit, level, power))


func _describe(unit: UnitData, level: int, power: float) -> String:
	if power < 0.0:
		power = unit.skill_power_at(level)
	var filled := {}
	for key: String in values:
		if key.ends_with("_power"):
			filled[key.trim_suffix("_power")] = HeroSkill.stacks(power, value(key)) if key == "strength_power" else HeroSkill.amount(power, value(key), 1.0)
		else:
			filled[key] = Effect.number(value(key))
	return description.format(filled)
