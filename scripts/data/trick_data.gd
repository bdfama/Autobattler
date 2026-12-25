class_name TrickData
extends Resource
## The nasty trick of an Epic fight. The first enemy of the encounter does it, and it stops when that enemy dies.
## TrickRules does the work in a fight; the map shows it beforehand.

## Also what TrickRules matches on.
@export var id: StringName
## Also the title of the enemy: "Goblin the Thief".
@export var display_name: String = ""
## `{key}` is replaced by the number in `values`; a list has one number per world.
@export_multiline var text: String = ""
@export var values: Dictionary = {}
## The card it puts in your draw pile, for this fight only.
@export var curse: CardData
## The unit it puts on the field.
@export var unit: UnitData


func value(key: String, act: int = 1) -> float:
	var number: Variant = values.get(key, 0.0)
	return float(number[clampi(act, 1, number.size()) - 1]) if number is Array else float(number)


func describe(act: int = 1) -> String:
	var numbers := {}
	for key: String in values:
		var number := value(key, act)
		numbers[key] = str(int(number)) if is_equal_approx(number, roundf(number)) else str(number)
	return text.format(numbers)
