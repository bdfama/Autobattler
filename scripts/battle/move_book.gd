class_name MoveBook
extends FusionSet
## What HeroMoves and its books of casts (FireMoves, TideMoves, ...) share: picking foes and friends,
## amounts and small acts. Holds no state, so a book never needs a fight of its own.

const NEVER := 1 << 30


func _amount(made: Dictionary, key: String) -> int:
	return maxi(roundi(made["power"] * (made["data"] as HeroMoveData).value(key)), 1)


func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _team(sim: BattleSim) -> Array[BattleUnit]:
	var team: Array[BattleUnit] = []
	team.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))
	return team


## The enemy the player clicked, else the one it fights; null without enemies.
func _target(sim: BattleSim, made: Dictionary) -> BattleUnit:
	var foes := _foes(sim)
	return null if foes.is_empty() else FusionRules.front_foe(sim, made["unit"], foes)


## The hero the player clicked, else the weakest (not the caster itself with `other`).
func _friend(sim: BattleSim, made: Dictionary, other: bool = false) -> BattleUnit:
	var team := _team(sim)
	if other:
		team.erase(made["unit"])
	if team.has(sim.chosen_unit()):
		return sim.chosen_unit()
	return null if team.is_empty() else sim._ranked(team, Effect.Target.WEAKEST_ALLY)


func _near(sim: BattleSim, cell: Vector2i, reach: int) -> Array[BattleUnit]:
	var near: Array[BattleUnit] = []
	near.assign(_foes(sim).filter(func(u: BattleUnit) -> bool: return BattleSim.cells_apart(u.cell, cell) <= reach))
	return near


func _show(core: FusionRules, sim: BattleSim, made: Dictionary, targets: Array, turns: float = 0.0) -> void:
	core._announce(sim, made, targets, targets.map(func(u: BattleUnit) -> Vector2i: return u.cell), turns)


func _line(sim: BattleSim, cell: Vector2i, row: bool) -> Array[BattleUnit]:
	var line: Array[BattleUnit] = []
	line.assign(_foes(sim).filter(func(u: BattleUnit) -> bool: return u.cell.y == cell.y if row else u.cell.x == cell.x))
	return line


## Foes on the straight line between two cells: at most half a cell off it.
func _between(sim: BattleSim, from: Vector2i, to: Vector2i) -> Array[BattleUnit]:
	var line: Array[BattleUnit] = []
	line.assign(_foes(sim).filter(func(u: BattleUnit) -> bool:
		return Geometry2D.get_closest_point_to_segment(u.cell, from, to).distance_to(u.cell) <= 0.5))
	return line


func _cells_of_row(sim: BattleSim, row: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in BattleSim.BOARD_WIDTH:
		if sim.layout.has_cell(Vector2i(x, row)):
			cells.append(Vector2i(x, row))
	return cells


## HP per hero level, never deadly.
func _pay_hp(sim: BattleSim, unit: BattleUnit, per_level: float, cause: String) -> void:
	var cost := mini(roundi(per_level * unit.level), unit.hp - 1)
	if cost > 0:
		sim.lose_hp(unit, cost, cause, unit)


## Something harmful works on it.
static func has_debuff(unit: BattleUnit) -> bool:
	for status: int in BattleSim.DEBUFF_STATUSES:
		if unit.get_status(status as BattleUnit.Status) > 0:
			return true
	return unit.stun_ticks > 0 or unit.mods.any(func(m: Dictionary) -> bool:
		return m["stats"].keys().any(func(s: String) -> bool: return StatModEffect.is_harmful(s, m["stats"][s])))


func _stun(sim: BattleSim, foe: BattleUnit) -> void:
	if foe.is_alive() and not sim.finished:
		sim.add_status(foe, BattleUnit.Status.STUN, GameRules.stun_units(1.0))


## A burst of basic attacks right now; goes on to the next enemy when one falls.
func _attack_now(sim: BattleSim, unit: BattleUnit, times: int, target: BattleUnit = null) -> void:
	for i in times:
		var foes := _foes(sim)
		if foes.is_empty() or sim.finished or not unit.is_alive():
			return
		if target == null or not target.is_alive():
			target = FusionRules.front_foe(sim, unit, foes)
		sim._attack(unit, target)


func _typed(list: Array) -> Array[BattleUnit]:
	var units: Array[BattleUnit] = []
	units.assign(list)
	return units


## The clicked enemy, else the one with the most of a status.
func _most(sim: BattleSim, status: BattleUnit.Status) -> BattleUnit:
	if sim.chosen_foe() != null:
		return sim.chosen_foe()
	var best: BattleUnit = null
	for foe in _foes(sim):
		if best == null or foe.get_status(status) > best.get_status(status):
			best = foe
	return best
