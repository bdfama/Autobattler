class_name BondData
extends Resource
## What a hero talks about at the campfire and the skill you share in love (data/bonds/<unit id>.tres).
## Hearts: RunState (`CardInstance.bond`, in half hearts). Fight rules: scripts/battle/bond_rules.gd.

const FOLDER := "res://data/bonds"
## Half hearts of the steps: Trust, Close, Love.
const TRUST := 2
const CLOSE := 4
const LOVE := 6

## The unit id of the hero it belongs to.
@export var id: StringName
## {"line": String, "answers": [3 Strings], "replies": [3 Strings]}. The first answer fits the hero.
## Lines at most 14 words, answers at most 8.
@export var chats: Array[Dictionary] = []

@export_group("Love")
## False: this hero only becomes your best friend. Same hearts and skill, but no love scene:
## `love_answer` is the friendship answer and "Friends for life." is left out.
@export var romance: bool = true
@export var love_line: String = ""
@export var love_answer: String = ""
@export var love_reply: String = ""

@export_group("Skill")
@export var skill_name: String = ""
## {placeholders} are keys of `values`; "damage_power" is shown as {damage}, its amount.
@export_multiline var description: String = ""
## Keys ending in "_power" are power factors (like HeroSkill.TEMPLATES), the rest plain numbers.
@export var values: Dictionary = {}


## Null when the hero has nothing to say yet.
static func of(unit: UnitData) -> BondData:
	return by_id(unit.id) if unit != null else null


static func by_id(unit_id: StringName) -> BondData:
	var path := "%s/%s.tres" % [FOLDER, unit_id]
	return load(path) as BondData if unit_id != &"" and ResourceLoader.exists(path) else null


func value(key: String) -> float:
	return float(values.get(key, 0.0))


## `power` is the skill power of the hero it is cast with.
func describe(power: float) -> String:
	var filled := {}
	for key: String in values:
		if key.ends_with("_power"):
			filled[key.trim_suffix("_power")] = HeroSkill.amount(power, value(key), 1.0)
		else:
			filled[key] = Effect.number(value(key))
	return description.format(GameRules.attack_placeholders(filled, values))
