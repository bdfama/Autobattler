class_name ManaEffect
extends Effect
## Gives (positive) or drains (negative) mana. A given bar casts with the next mana, not at once.

@export var amount: int = 20
@export var per_level: int = 0
## Drains the whole bar.
@export var empty: bool = false


## `per_level` always makes it stronger, also for a drain.
func get_amount(level: int) -> int:
	return amount + signi(amount) * absi(per_level) * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		if empty:
			sim.drain_mana(t, t.mana)
		elif get_amount(level) < 0:
			sim.drain_mana(t, -get_amount(level))
		else:
			sim.add_mana(t, get_amount(level))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	if empty:
		return "Empty the mana of " + noun(circle)
	if get_amount(level) < 0:
		return "Drain %d mana from %s" % [-get_amount(level), noun(circle)]
	return "Give %d mana to %s" % [get_amount(level), noun(circle)]
