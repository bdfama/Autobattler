class_name ApplyStatusEffect
extends Effect
## Adds stacks of a status (Burn, Regen, Strength, Thorns), or a duration (Weak,
## Shock, Silence, Stun). For Poison `stacks` + `per_level` are its turns.
## Set target to SELF for buffs like Strength or Regen.

## Statuses that never add up: a second one keeps the longest.
const LONGEST: Array[BattleUnit.Status] = [BattleUnit.Status.RAGE, BattleUnit.Status.SLOW, BattleUnit.Status.BLIND]

@export var status: BattleUnit.Status = BattleUnit.Status.BURN
@export var stacks: int = 2
@export var per_level: int = 1
## Weak, Shock, Silence, Rage, Slow, Blind (whole turns) and Stun (half turns) last this long; `stacks` is not used.
@export var turns: float = 1.0
@export var turns_per_level: float = 0.0


## Above 0: it lasts this long instead in the opening of a fight (BattleSim.is_opening()).
@export var opening_turns: int = 0
## Silence: each Dark hit of your side on the silenced one adds this many turns, `max_turns` in all.
@export var dark_adds: int = 0
@export var max_turns: int = 3

static var _max_poison: int = GameRules.new().max_poison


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
	if status == BattleUnit.Status.POISON:
		return mini(stacks + per_level * level, _max_poison)
	return stacks + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	var amount := get_stacks(level)
	if status == BattleUnit.Status.STRENGTH:
		amount = WorldGrowth.strength(sim, amount)
	if opening_turns > 0 and is_timed() and sim.is_opening():
		amount = int(_opening(level))
	for t in sim.effect_targets(source, self, focus):
		var before := t.get_status(status)
		sim.add_status(t, status, amount)
		if dark_adds > 0 and status == BattleUnit.Status.SILENCE and t.get_status(status) > before:
			t.flags[StatusRules.DARK_SILENCE] = {"adds": dark_adds, "left": max_turns - t.get_status(status)}
		sim.note_status(t, status, amount)


func _opening(level: int) -> float:
	return maxf(roundf(opening_turns + turns_per_level * level), 1.0)


## What a card says after the sentence about the status.
func _tail(level: int) -> String:
	var tail := ""
	if opening_turns > 0:
		tail += ". In the first %s of a fight: %s" % [GameRules.turns_text(BattleSim.OPENING_TURNS),
			GameRules.turns_text(_opening(level))]
	if dark_adds > 0:
		tail += ". Each Dark hit on %s adds %s (at most %d)" % ["them" if is_plural() else "it",
			GameRules.turns_text(dark_adds), max_turns]
	return tail


func covers_player() -> bool:
	return status in [BattleUnit.Status.THORNS, BattleUnit.Status.REGEN]


## Weak, Shock, Silence, Stun, Rage, Slow and Blind are counted in time.
func is_timed() -> bool:
	return status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.STUN] \
		or status in LONGEST


func _verb() -> bool:
	return status in [BattleUnit.Status.STUN, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.SLOW,
		BattleUnit.Status.BLIND]


func _poison_text(level: int, circle: bool) -> String:
	var length := GameRules.duration_text(float(get_stacks(level)))
	if target == Target.SELF:
		return "Gain Poison for " + length
	var one := target == Target.ENEMY and target_count <= 1 and not circle
	return "Poison %s for %s" % ["an enemy" if one else noun(circle), length]


func describe_in(level: int, circle: bool) -> String:
	if status == BattleUnit.Status.POISON:
		return _poison_text(level, circle)
	if _verb() and (circle or target != Target.ENEMY or target_count > 1) and target != Target.SELF:
		return "%s %s for %s" % [BattleUnit.STATUS_NAMES[status], noun(circle), GameRules.duration_text(get_turns(level))] + _tail(level)
	if status == BattleUnit.Status.WEAK and (circle or target != Target.ENEMY or target_count > 1) and target != Target.SELF:
		return "%s %s Weak for %s" % [sentence(noun(circle)), "are" if is_plural() else "is", GameRules.duration_text(get_turns(level))] + _tail(level)
	if status == BattleUnit.Status.RAGE and target != Target.SELF:
		return "%s %s Rage for %s" % [sentence(noun(circle)), "get" if is_plural() else "gets", GameRules.duration_text(get_turns(level))] + _tail(level)
	var text := super(level, circle)
	return text.replace(HealRules.and_you(), "") if circle else text


func describe(level: int) -> String:
	if status == BattleUnit.Status.POISON:
		return _poison_text(level, false)
	var status_name: String = BattleUnit.STATUS_NAMES.get(status, "")
	if is_timed():
		if _verb() and target != Target.SELF and (target != Target.ENEMY or target_count > 1):
			return describe_in(level, false)
		var timed := "%s for %s" % [status_name, GameRules.duration_text(get_turns(level))]
		if target == Target.SELF:
			return "Gain " + timed + _tail(level)
		if target != Target.ENEMY or target_count > 1 or status == BattleUnit.Status.RAGE:
			return describe_in(level, false)
		if _verb() or dark_adds > 0:
			timed = "%s an enemy for %s" % [status_name, GameRules.duration_text(get_turns(level))]
		return timed + _tail(level)
	if target == Target.SELF:
		return "Gain %d %s" % [get_stacks(level), status_name]
	if target == Target.YOU:
		return "%s gains %d %s" % [PlayerClassData.card_name(), get_stacks(level), status_name]
	var you := HealRules.and_you() if HealRules.reaches_you(self) else ""
	return "Apply %d %s%s%s" % [get_stacks(level), status_name, target_suffix(), you]
