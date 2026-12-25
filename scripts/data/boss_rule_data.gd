class_name BossRuleData
extends Resource
## The one rule of a boss. It has a form per world: weakest in world 1, ultimate in the last
## world of a run (and in Eternal). BossRules does the work in a fight; the player reads it from the start of the
## world, so a build can prepare for it.

const FORMS := 3
## What a form is called on screen.
const FORM_NAMES: Array[String] = ["Weakened", "Awakened", "Ultimate"]

## Worlds in a run (GameRules.worlds_per_run), set when the rules load.
static var worlds: int = 3

## Also what BossRules matches on.
@export var id: StringName
@export var display_name: String = ""
## Full text per form; `{key}` is replaced by that form's entry of `values`, "turns" and "stun"
## as whole turns ("6 turns").
@export var texts: Array[String] = []
## Key -> one number per form.
@export var values: Dictionary = {}
## Per form, on top of the own stats of the boss.
@export var hp_factors: Array[float] = [1.0, 1.0, 1.0]
## Basic attacks (the attack stat).
@export var attack_factors: Array[float] = [1.0, 1.0, 1.0]
## The flat damage of its ability, which does not follow the enemy attack curve.
@export var skill_factors: Array[float] = [1.0, 1.0, 1.0]


## Form in this act, from 0 to 2: the ultimate one only in the last world, the middle one in every world
## between the first and the last.
static func form_of(act: int) -> int:
	return FORMS - 1 if act >= worlds else clampi(act, 1, FORMS - 1) - 1


static func form_name(act: int) -> String:
	return FORM_NAMES[form_of(act)]


func value(key: String, act: int) -> float:
	return float(values[key][form_of(act)]) if values.has(key) else 0.0


func text(act: int) -> String:
	if texts.is_empty():
		return ""
	var numbers := {}
	for key: String in values:
		var number := value(key, act)
		if key in ["turns", "stun"]:
			numbers[key] = GameRules.turns_text(number)
		else:
			numbers[key] = str(int(number)) if is_equal_approx(number, roundf(number)) else str(number)
	return texts[mini(form_of(act), texts.size() - 1)].format(numbers)
