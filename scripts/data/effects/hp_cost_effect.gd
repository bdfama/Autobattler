class_name HpCostEffect
extends Effect
## The target pays HP. Never deadly.

@export var amount: int = 10


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		var loss := mini(amount, t.hp - 1)
		if loss > 0:
			var before := t.hp
			sim.lose_hp(t, loss, "Sacrifice")
			if t == sim.commander and t.hp < before:
				BuildRelics.on_hp_cost(sim)


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(_level: int, circle: bool) -> String:
	if target == Target.YOU:
		return PlayerClassData.card_name() + " loses %d HP" % shown(amount)
	var one := not is_plural()
	return "%s %s %d HP" % [sentence(noun(circle)), "loses" if one else "lose", amount]
