class_name ReachRules
extends RefCounted
## A hero with an enemy in attack reach never walks by itself. Assassins keep their own way.


## `foe` when `unit` can hit it from where it stands or nothing else is in reach, else the
## nearest enemy that is. Not for a hero with an order or a taunt.
static func hittable(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> BattleUnit:
	if unit.team != BattleSim.Team.PLAYER or unit.companion or unit.summoned \
			or unit.data.unit_class == UnitData.UnitClass.ASSASSIN \
			or foe != null and BattleSim.cells_apart(unit.cell, foe.cell) <= unit.attack_range:
		return foe
	var best: BattleUnit = null
	var best_apart := unit.attack_range + 1
	for other in sim.living(BattleSim.Team.ENEMY):
		var apart := BattleSim.cells_apart(unit.cell, other.cell)
		if apart < best_apart and not other.flags.has("wake"):
			best = other
			best_apart = apart
	return foe if best == null else best
