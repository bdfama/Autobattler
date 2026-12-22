class_name PullEffect
extends Effect
## Drags enemies together on the free cells nearest the center of the circle. Bosses stay.


func _init() -> void:
	target = Target.ALL_ENEMIES


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	sim.pull(sim.effect_targets(source, self, focus))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(_level: int, circle: bool) -> String:
	return "Pull %s together" % noun(circle)
