class_name HpCostEffect
extends Effect
## The target pays a share of its current HP. Never deadly.

@export var percent: int = 10


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		var loss := mini(int(round(t.hp * percent / 100.0)), t.hp - 1)
		if loss > 0:
			sim.lose_hp(t, loss, "Sacrifice")


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(_level: int, circle: bool) -> String:
	if target == Target.YOU:
		return "You lose %d%% of your current HP" % percent
	var one := not is_plural()
	return "%s %s %d%% of %s current HP" % [sentence(noun(circle)), "loses" if one else "lose", percent, "its" if one else "their"]
