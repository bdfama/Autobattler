class_name ShieldRules
extends RefCounted
## Shield: points that take the damage of normal attacks until your next turn.


static func give(sim: BattleSim, target: BattleUnit, amount: int) -> void:
	if target.companion or not target.is_alive():
		return
	amount = sim._scaled(amount)
	if amount <= 0:
		return
	target.shield += amount
	sim._emit("shield", {"target": target.id, "amount": amount, "shield": target.shield})
	sim.legends.shared.on_shield(sim, target, amount)


## The part of a normal attack of `total` that the Shield of `target` takes, and uses up.
static func absorb(sim: BattleSim, target: BattleUnit, total: int) -> int:
	var taken := clampi(total, 0, target.shield)
	if taken > 0:
		target.shield -= taken
		sim._emit("shield", {"target": target.id, "amount": -taken, "shield": target.shield})
	return taken


## The turn is over: every Shield that is left goes.
static func expire(sim: BattleSim) -> void:
	for unit: BattleUnit in sim.units + ([sim.commander] as Array[BattleUnit]):
		if unit.shield > 0:
			sim._emit("shield", {"target": unit.id, "amount": -unit.shield, "shield": 0})
			unit.shield = 0


## The card has its own line for you beside this one for the heroes: covering you too would count twice.
static func names_you(effects: Array, effect: Effect) -> bool:
	return effects.any(func(other: Effect) -> bool: return other != null and other.target == Effect.Target.YOU \
		and other.get_script() == effect.get_script() and other.get("status") == effect.get("status"))
