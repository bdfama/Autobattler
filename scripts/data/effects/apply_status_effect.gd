class_name ApplyStatusEffect
extends Effect
## Adds stacks of a status (Burn, Poison, Regen, Strength, Thorns), or a duration (Weak,
## Shock, Silence, Stun).
## Set target to SELF for buffs like Strength or Regen.

## Statuses that never add up: a second one keeps the longest.
const LONGEST: Array[BattleUnit.Status] = [BattleUnit.Status.RAGE, BattleUnit.Status.SLOW, BattleUnit.Status.BLIND]

@export var status: BattleUnit.Status = BattleUnit.Status.BURN
@export var stacks: int = 2
@export var per_level: int = 1
## Weak, Shock, Silence, Rage, Slow, Blind (whole turns) and Stun (half turns) last this long; `stacks` is not used.
@export var turns: float = 1.0
@export var turns_per_level: float = 0.0


## Duration of a timed status at this level.
func get_turns(level: int) -> float:
	var value := turns + turns_per_level * level
	if status == BattleUnit.Status.STUN:
		return maxf(snappedf(value, 0.5), 0.5)
	return maxf(roundf(value), 1.0)


## What add_status() takes: points, turns, or half turns for Stun.
func get_stacks(level: int) -> int:
	if status == BattleUnit.Status.STUN:
		return GameRules.stun_units(get_turns(level))
	if is_timed():
		return int(get_turns(level))
	return stacks + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	var amount := get_stacks(level)
	if status == BattleUnit.Status.STRENGTH:
		amount = WorldGrowth.strength(sim, amount)
	for t in sim.effect_targets(source, self, focus):
		sim.add_status(t, status, amount)
		sim.note_status(t, status, amount)


func covers_player() -> bool:
	return status in [BattleUnit.Status.THORNS, BattleUnit.Status.REGEN]


## Weak, Shock, Silence, Stun, Rage, Slow and Blind are counted in time.
func is_timed() -> bool:
	return status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.STUN] \
		or status in LONGEST


func _verb() -> bool:
	return status in [BattleUnit.Status.STUN, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.SLOW,
		BattleUnit.Status.BLIND]


func describe_in(level: int, circle: bool) -> String:
	if _verb() and (circle or target != Target.ENEMY or target_count > 1) and target != Target.SELF:
		return "%s %s for %s" % [BattleUnit.STATUS_NAMES[status], noun(circle), GameRules.duration_text(get_turns(level))]
	if status == BattleUnit.Status.WEAK and (circle or target != Target.ENEMY or target_count > 1) and target != Target.SELF:
		return "%s %s Weak for %s" % [sentence(noun(circle)), "are" if is_plural() else "is", GameRules.duration_text(get_turns(level))]
	if status == BattleUnit.Status.RAGE and target != Target.SELF:
		return "%s %s Rage for %s" % [sentence(noun(circle)), "get" if is_plural() else "gets", GameRules.duration_text(get_turns(level))]
	var text := super(level, circle)
	return text.replace(HealRules.and_you(), "") if circle else text


func describe(level: int) -> String:
	var status_name: String = BattleUnit.STATUS_NAMES.get(status, "")
	if is_timed():
		if _verb() and target != Target.SELF and (target != Target.ENEMY or target_count > 1):
			return describe_in(level, false)
		var timed := "%s for %s" % [status_name, GameRules.duration_text(get_turns(level))]
		if target == Target.SELF:
			return "Gain " + timed
		return timed if target == Target.ENEMY and target_count <= 1 and status != BattleUnit.Status.RAGE else describe_in(level, false)
	if target == Target.SELF:
		return "Gain %d %s" % [get_stacks(level), status_name]
	var you := HealRules.and_you() if HealRules.reaches_you(self) else ""
	return "Apply %d %s%s%s" % [get_stacks(level), status_name, target_suffix(), you]
