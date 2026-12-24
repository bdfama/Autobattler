class_name CorruptEffect
extends Effect
## Strips Strength, Regen, Thorns, Block and positive changes; each removed kind gives Weak.

@export var weak_seconds: int = 2


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.corrupt(t, weak_seconds)


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(_level: int, circle: bool) -> String:
	return "Remove buffs and Block from %s, Weak for %s per kind" % [noun(circle), GameRules.duration_text(weak_seconds)]
