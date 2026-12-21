class_name DamageEffect
extends Effect
## Deals damage. Block absorbs damage first.

@export var amount: int = 6
@export_range(1, 10) var hits: int = 1
## Extra damage per upgrade level.
@export var per_level: int = 3


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for i in hits:
		for t in sim.get_targets(source, target, focus):
			sim.deal_damage(source, t, get_amount(level))


func describe(level: int) -> String:
	var text := "Deal %d damage" % get_amount(level)
	if hits > 1:
		text += " %d times" % hits
	return text + target_suffix()
