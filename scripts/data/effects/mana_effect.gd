class_name ManaEffect
extends Effect
## Gives (positive) or drains (negative) mana. Amounts are old mana points (GameRules.charge_share).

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
			sim.drain_mana(t, -GameRules.charge_share(get_amount(level)))
		else:
			sim.add_mana(t, GameRules.charge_share(get_amount(level)))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var who := sentence(noun(circle)) + (" are " if is_plural() else " is ")
	var next := " %s next skill" % ("their" if is_plural() else "its")
	if empty:
		return who + "back at the start for" + next
	if get_amount(level) < 0:
		return who + GameRules.charge_text(-GameRules.charge_share(get_amount(level))) + " further from" + next
	return who + GameRules.charge_text(GameRules.charge_share(get_amount(level))) + " closer to" + next
