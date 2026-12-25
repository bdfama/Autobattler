class_name BanData
extends Resource
## What a boss forbids or makes harder. A world shows its bans from its first fight, so a deck can prepare.
## RunState rolls them (a ban of a run is {"id", "element"}), BanRules does the work in a fight.

## Also what BanRules matches on.
@export var id: StringName
@export var display_name: String = ""
## `{key}` is replaced by the number in `values`, `{element}` by the element that was rolled.
@export_multiline var text: String = ""
@export var values: Dictionary = {}
## The first world only has mild bans.
@export var mild: bool = false
## Works on one element, which is rolled with it.
@export var needs_element: bool = false
## Only for classes that place heroes.
@export var needs_heroes: bool = false


func value(key: String) -> float:
	return float(values.get(key, 0.0))


func title(element: int = CardData.Element.NEUTRAL) -> String:
	return display_name.format({"element": CardData.element_name(element)})


func describe(element: int = CardData.Element.NEUTRAL) -> String:
	return text.format(values).format({"element": CardData.element_name(element)})
