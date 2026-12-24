class_name ApplyStatusEffect
extends Effect
## Adds stacks of a status (Burn, Poison, Regen, Strength, Weak, Thorns).
## Set target to SELF for buffs like Strength or Regen.

@export var status: BattleUnit.Status = BattleUnit.Status.BURN
@export var stacks: int = 2
@export var per_level: int = 1


func get_stacks(level: int) -> int:
	return stacks + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.add_status(t, status, get_stacks(level))
		sim.note_status(t, status, get_stacks(level))


func describe_in(level: int, circle: bool) -> String:
	if status == BattleUnit.Status.STUN and (circle or target != Target.ENEMY or target_count > 1):
		return "Stun %s for %s" % [noun(circle), GameRules.duration_text(get_stacks(level))]
	return super(level, circle)


func describe(level: int) -> String:
	if status == BattleUnit.Status.STUN:
		if target != Target.ENEMY or target_count > 1:
			return describe_in(level, false)
		return "Stun for %s" % GameRules.duration_text(get_stacks(level))
	var status_name: String = BattleUnit.STATUS_NAMES[status]
	if target == Target.SELF:
		return "Gain %d %s" % [get_stacks(level), status_name]
	return "Apply %d %s%s" % [get_stacks(level), status_name, target_suffix()]
