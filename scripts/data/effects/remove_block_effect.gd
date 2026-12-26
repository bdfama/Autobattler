class_name RemoveBlockEffect
extends Effect
## Takes away all Block. On a card it resolves before the other effects (SpellPlay.effect_order).


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim._stopped.erase(t)
		if t.block > 0:
			sim._emit("block", {"target": t.id, "amount": -t.block, "block": 0})
			t.block = 0


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(_level: int, circle: bool) -> String:
	if is_plural():
		return "Remove all Block from %s" % noun(circle)
	if target == Target.ENEMY and not circle:
		return "Remove an enemy's Block"
	return "Remove %s's Block" % noun(circle)
