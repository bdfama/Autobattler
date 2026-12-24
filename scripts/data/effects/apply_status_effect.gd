class_name ApplyStatusEffect
extends Effect
## Adds stacks of a status (Burn, Poison, Regen, Strength, Weak, Thorns, Shock, Stun).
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


## Weak, Shock and Stun are counted in time: stacks = seconds, shown in turns.
func is_timed() -> bool:
	return status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.STUN]


func _verb() -> bool:
	return status == BattleUnit.Status.STUN or status == BattleUnit.Status.SHOCK


func describe_in(level: int, circle: bool) -> String:
	if _verb() and (circle or target != Target.ENEMY or target_count > 1) and target != Target.SELF:
		return "%s %s for %s" % [BattleUnit.STATUS_NAMES[status], noun(circle), GameRules.duration_text(get_stacks(level))]
	if status == BattleUnit.Status.WEAK and (circle or target != Target.ENEMY or target_count > 1) and target != Target.SELF:
		return "%s %s Weak for %s" % [sentence(noun(circle)), "are" if is_plural() else "is", GameRules.duration_text(get_stacks(level))]
	return super(level, circle)


func describe(level: int) -> String:
	var status_name: String = BattleUnit.STATUS_NAMES.get(status, "")
	if is_timed():
		if _verb() and target != Target.SELF and (target != Target.ENEMY or target_count > 1):
			return describe_in(level, false)
		var timed := "%s for %s" % [status_name, GameRules.duration_text(get_stacks(level))]
		if target == Target.SELF:
			return "Gain " + timed
		return timed if target == Target.ENEMY and target_count <= 1 else describe_in(level, false)
	if target == Target.SELF:
		return "Gain %d %s" % [get_stacks(level), status_name]
	return "Apply %d %s%s" % [get_stacks(level), status_name, target_suffix()]
