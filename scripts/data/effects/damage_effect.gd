class_name DamageEffect
extends Effect
## Deals damage. Block takes it first.

@export var amount: float = 12
@export_range(1, 10) var hits: int = 1
## Extra damage per upgrade level.
@export var per_level: float = 6
## Share of the hit in percent that ignores Block.
@export var pierce: int = 0
## Ignores the element wheel.
@export var true_damage: bool = false
## Removes the target's Block first.
@export var strip_block: bool = false
## Percent of max HP below which the hit does `execute_bonus` points more.
@export var execute_below: int = 0
@export var execute_bonus: int = 0
@export var execute_bonus_per_level: int = 0
## Never lands on You, also without heroes (for a card that hurts You with its own effect).
@export var heroes_only: bool = false


## Double damage on a target in this state.
@export var double_if: DoubleIf = DoubleIf.NONE
## After the targets it jumps this many times, to the enemy nearest to the one before.
@export var jumps: int = 0

enum DoubleIf { NONE, BURNING, BELOW_HALF, POISONED, SLOWED }

const DOUBLE_TEXTS := {DoubleIf.BURNING: "on a Burning enemy", DoubleIf.BELOW_HALF: "below half HP",
	DoubleIf.POISONED: "on a Poisoned enemy", DoubleIf.SLOWED: "on a Slowed enemy"}
const AREA_DOUBLE_TEXTS := {DoubleIf.BURNING: "on Burning enemies", DoubleIf.BELOW_HALF: "below half HP",
	DoubleIf.POISONED: "on Poisoned enemies", DoubleIf.SLOWED: "on Slowed enemies"}


## Whole number, for texts.
func get_amount(level: int) -> int:
	return roundi(exact_amount(level))


## Unrounded: the sim rounds once, when the hit or heal lands.
func exact_amount(level: int) -> float:
	return amount + per_level * level


## What it does to this target right now; the damage preview asks this too.
func amount_against(_sim: BattleSim, target: BattleUnit, level: int) -> float:
	var low := execute_below > 0 and target.hp * 100 < target.max_hp * execute_below
	var hit := exact_amount(level) + (get_execute_bonus(level) if low else 0)
	return hit * 2.0 if doubles(target) else hit


func doubles(target: BattleUnit) -> bool:
	match double_if:
		DoubleIf.BURNING:
			return target.get_status(BattleUnit.Status.BURN) > 0
		DoubleIf.BELOW_HALF:
			return target.hp * 2 < target.max_hp
		DoubleIf.POISONED:
			return target.get_status(BattleUnit.Status.POISON) > 0
		DoubleIf.SLOWED:
			return target.get_status(BattleUnit.Status.SLOW) > 0
	return false


## `targets` and the enemies the hit jumps to after them.
func chain(sim: BattleSim, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	if jumps <= 0 or targets.is_empty():
		return targets
	var result := targets.duplicate()
	for i in jumps:
		var rest := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return not result.has(u))
		if rest.is_empty():
			break
		var candidates: Array[BattleUnit] = []
		candidates.assign(rest)
		result.append(TargetRules.closest_to(candidates, Vector2(result[-1].cell)))
	return result


func get_execute_bonus(level: int) -> int:
	return execute_bonus + execute_bonus_per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	if sim.marks != null and hits > 1:
		sim.marks.begin_volley(source)
	for i in hits:
		for t in chain(sim, sim.effect_targets(source, self, focus)):
			if heroes_only and t == sim.commander:
				continue
			sim.deal_damage(source, t, amount_against(sim, t, level), false, sim.hit_options(self))
	if sim.marks != null and hits > 1:
		sim.marks.end_volley(source)


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var text := "Deal %d damage" % get_amount(level)
	if hits > 1:
		text += " twice" if hits == 2 else " %d times" % hits
	if circle:
		text += circle_suffix()
	elif hits > 1 and target == Target.RANDOM_ENEMY and target_count <= 1:
		text += " to random enemies"
	else:
		text += target_suffix()
	var extras: PackedStringArray = []
	if true_damage:
		extras.append("ignores Block and elements")
	elif pierce > 0:
		extras.append("ignores Block" if pierce >= 100 else "%d%% ignores Block" % pierce)
	if strip_block:
		extras.append("removes Block first")
	if execute_bonus > 0:
		extras.append("+%d below %d%% HP" % [shown(get_execute_bonus(level)), execute_below])
	text += " (%s)" % ", ".join(extras) if not extras.is_empty() else ""
	if jumps > 0:
		text += ". It jumps to %d more %s" % [jumps, "enemy" if jumps == 1 else "enemies"]
	if double_if != DoubleIf.NONE:
		var area := circle or target == Target.ALL_ENEMIES
		text += ". Double " + (AREA_DOUBLE_TEXTS if area else DOUBLE_TEXTS)[double_if]
	return text
