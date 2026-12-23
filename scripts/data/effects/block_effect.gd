class_name BlockEffect
extends Effect
## Gives block. Block absorbs damage and resets at the start of your turn.

@export var amount: int = 50
@export var per_level: int = 30
## Extra block per point of the target's armor.
@export var per_armor: float = 0.0


func _init() -> void:
	target = Target.SELF


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.gain_block(t, get_amount(level) + int(round(maxi(t.armor, 0) * per_armor)))


func describe(level: int) -> String:
	var extra := " (+%s per armor)" % number(per_armor) if per_armor > 0.0 else ""
	if target == Target.SELF:
		return "Gain %d block%s" % [shown(get_amount(level)), extra]
	if target == Target.YOU:
		return "You gain %d block%s" % [shown(get_amount(level)), extra]
	return "Give %d block%s%s" % [get_amount(level), target_suffix(), extra]
