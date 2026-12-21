class_name HealEffect
extends Effect
## Restores HP, up to max HP.

@export var amount: int = 4
@export var per_level: int = 2


func _init() -> void:
	target = Target.SELF


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.get_targets(source, target, focus):
		sim.heal(t, get_amount(level))


func describe(level: int) -> String:
	if target == Target.SELF:
		return "Heal %d" % get_amount(level)
	return "Heal %d%s" % [get_amount(level), target_suffix()]
