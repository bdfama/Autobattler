class_name CallEffect
extends Effect
## An enemy calls more enemies of its own level next to itself (CallRules). Does nothing for your side.

@export var unit: UnitData
@export var count: int = 1
## Never more than this many of its called ones alive at a time.
@export var most: int = 3


func _init() -> void:
	target = Target.SELF


func apply(sim: BattleSim, source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	CallRules.call_up(sim, source, self)


func describe(_level: int) -> String:
	if unit == null:
		return ""
	var what := "%d %ss" % [count, unit.display_name]
	if count == 1:
		what = "%s %s" % ["an" if unit.display_name.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a", unit.display_name]
	return "Call %s, at most %d at a time" % [what, most]
