class_name BlockEffect
extends Effect
## Gives block. Block absorbs damage and resets at the start of your turn.

@export var amount: int = 5
@export var per_level: int = 3


func _init() -> void:
	target = Target.SELF


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.get_targets(source, target, focus):
		sim.gain_block(t, get_amount(level))


func describe(level: int) -> String:
	if target == Target.SELF:
		return "Gain %d block" % get_amount(level)
	return "Give %d block%s" % [get_amount(level), target_suffix()]
