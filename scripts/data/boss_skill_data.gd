class_name BossSkillData
extends Resource
## An extra skill of a boss, on top of its signature. BossSkills does the work in a fight.

@export var id: StringName
## Unit id of the boss.
@export var boss: StringName
@export var display_name: String = ""
## `{key}` is replaced by the entry of `values`, "turns" as whole turns ("1 turn").
@export var text: String = ""
## Key -> number.
@export var values: Dictionary = {}
## Place in the rotation; a form has the first 1, 2 or 3.
@export var order: int = 1


func value(key: String) -> float:
	return float(values.get(key, 0.0))


func description() -> String:
	var numbers := {}
	for key: String in values:
		var number := value(key)
		if key.ends_with("turns"):
			numbers[key] = "%d turn%s" % [int(number), "" if int(number) == 1 else "s"]
		else:
			numbers[key] = str(int(number)) if is_equal_approx(number, roundf(number)) else str(number)
	return text.format(numbers)
