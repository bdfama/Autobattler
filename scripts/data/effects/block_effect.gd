class_name BlockEffect
extends Effect
## Gives 1 Block, at every level: it stops one whole skill. What grows with a card is something else.


func _init() -> void:
	target = Target.SELF


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.gain_block(t)


func covers_player() -> bool:
	return true


func describe(_level: int) -> String:
	if target == Target.SELF:
		return "Gain 1 Block"
	if target == Target.YOU:
		return PlayerClassData.card_name() + " gains 1 Block"
	return "Give 1 Block" + target_suffix()
