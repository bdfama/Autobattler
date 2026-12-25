class_name BlockEffect
extends Effect
## Gives Block: each point stops one hit. Stays until it is used up.

@export var amount: int = 1
## Block per upgrade level; only the whole part counts.
@export var per_level: float = 0.5


func _init() -> void:
	target = Target.SELF


## Whole number, for texts.
func get_amount(level: int) -> int:
	return amount + int(per_level * level)


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.gain_block(t, get_amount(level))


func describe(level: int) -> String:
	if target == Target.SELF:
		return "Gain %d Block" % get_amount(level)
	if target == Target.YOU:
		return "You gain %d Block" % get_amount(level)
	return "Give %d Block%s" % [get_amount(level), target_suffix()]
