class_name PassiveData
extends Resource
## A passive of an enemy, shown in advance on the boss panel. UnitPassives does the work in a fight.

## Also what UnitPassives matches on.
@export var id: StringName
@export var display_name: String = ""
## `{key}` is replaced by the entry of `values`.
@export var text_template: String = ""
## Key -> number.
@export var values: Dictionary = {}
## Passives this one already contains: never given beside it.
@export var covers: Array[StringName] = []


func value(key: String) -> float:
	return float(values.get(key, 0.0))


func text() -> String:
	var numbers := {}
	for key: String in values:
		var number := value(key)
		numbers[key] = str(int(number)) if is_equal_approx(number, roundf(number)) else str(number)
	return text_template.format(numbers)
