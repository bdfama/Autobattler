class_name MultiplyStatusEffect
extends Effect
## Adds the points of a status a unit already has once more, `percent` of them.

@export var status: BattleUnit.Status = BattleUnit.Status.BURN
@export var percent: int = 100
@export var percent_per_level: int = 50


func get_percent(level: int) -> int:
	return percent + percent_per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		var extra := roundi(t.get_status(status) * get_percent(level) / 100.0)
		if t.is_alive() and extra > 0:
			sim.add_status(t, status, extra)
			sim.note_status(t, status, extra)


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	return "x%s %s on %s" % [number(1.0 + get_percent(level) / 100.0), BattleUnit.STATUS_NAMES[status], noun(circle)]
