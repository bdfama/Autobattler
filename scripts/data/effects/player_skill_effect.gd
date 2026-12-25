class_name PlayerSkillEffect
extends Effect
## The Player skills with a rule of their own (PlayerSkillRules).

enum Mode {
	LAST_ORDER, ## A fallen hero gets up with `amount`% HP for `turns`.
	THORNS, ## `amount` Thorns on You until you are hit.
	SHIELD_WALL, ## 1 Block and `amount` Thorns for the front row, or the front-most heroes.
	ECHO, ## The next spell from the hand goes off twice.
	WHOLE_FIELD, ## The next aimed spell from the hand has no edge.
}

@export var mode: Mode = Mode.ECHO
@export var amount: int = 0
@export var per_level: int = 0
@export var turns: float = 1.0


func _init() -> void:
	target = Target.SELF


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, _source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	match mode:
		Mode.LAST_ORDER:
			sim.skill_rules.raise(sim, get_amount(level), turns)
		Mode.THORNS:
			sim.skill_rules.guard(sim, get_amount(level))
		Mode.SHIELD_WALL:
			for unit in _front_row(sim):
				sim.gain_block(unit)
				sim.add_status(unit, BattleUnit.Status.THORNS, get_amount(level))
		Mode.ECHO:
			sim.skill_rules.arm_echo()
		Mode.WHOLE_FIELD:
			sim.skill_rules.arm_wide()


## The living heroes nearest to the enemy; You when there are none.
func _front_row(sim: BattleSim) -> Array[BattleUnit]:
	var heroes := sim.living(BattleSim.Team.PLAYER)
	if heroes.is_empty():
		return [sim.commander]
	var front := heroes.filter(func(u: BattleUnit) -> bool: return sim.zone_of_row(u.cell.y) == UnitData.Zone.FRONT)
	if front.is_empty():
		var row: int = heroes.map(func(u: BattleUnit) -> int: return u.cell.y).min()
		front = heroes.filter(func(u: BattleUnit) -> bool: return u.cell.y == row)
	var result: Array[BattleUnit] = []
	result.assign(front)
	return result


func describe(level: int) -> String:
	match mode:
		Mode.LAST_ORDER:
			return "A fallen hero rises with %d%% HP and fights on for %s" % [get_amount(level), GameRules.duration_text(turns)]
		Mode.THORNS:
			return "Gain %d Thorns until you are hit" % get_amount(level)
		Mode.SHIELD_WALL:
			return "Give your front row 1 Block and %d Thorns" % get_amount(level)
		Mode.ECHO:
			return "Your next spell goes off twice"
	return "Your next spell hits the whole field"
