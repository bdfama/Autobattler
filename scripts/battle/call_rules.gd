class_name CallRules
extends RefCounted
## Enemies called into a running fight (CallEffect). They are beaten like any other enemy and stay when
## their caller dies, but pay no gold, are never marked and never lead. No rng.
## Event `called` {unit (the caller), units (ids), cells}.

## Flag of a called enemy: the id of its caller.
const CALLED := "called"


static func call_up(sim: BattleSim, caller: BattleUnit, effect: CallEffect) -> void:
	if effect.unit == null or caller.team != BattleSim.Team.ENEMY or sim.finished:
		return
	var alive := 0
	var made := 0
	for unit in sim.units:
		if unit.flags.has(CALLED):
			made += 1
			if unit.is_alive() and unit.flags[CALLED] == caller.id:
				alive += 1
	var taken: Dictionary = {}
	for unit in sim._all_living():
		taken[unit.cell] = true
	var ids: Array[String] = []
	var cells: Array[Vector2i] = []
	for i in mini(effect.count, effect.most - alive):
		var cell := sim.layout.nearest_free(caller.cell, taken, 0, BattleSim.PLAYER_FIRST_ROW - 1)
		if cell.x < 0:
			break
		taken[cell] = true
		var unit := _arrive(sim, effect.unit, caller, cell, "enemy_call_%d" % (made + ids.size() + 1))
		ids.append(unit.id)
		cells.append(cell)
	if ids.is_empty():
		return
	if sim.relic_rules != null:
		sim.relic_rules.refresh(sim)
	sim._sync_spots()
	sim._emit("called", {"unit": caller.id, "units": ids, "cells": cells})


static func _arrive(sim: BattleSim, data: UnitData, caller: BattleUnit, cell: Vector2i, id: String) -> BattleUnit:
	var unit := sim._make_unit(data, caller.level, BattleSim.Team.ENEMY, cell)
	unit.id = id
	unit.flags[CALLED] = caller.id
	if sim.round_rules != null and sim.round_rules.pending():
		RoundRules.weaken(sim.rules, unit)
	sim.units.append(unit)
	sim.set_bar(unit)
	unit.block = mini(unit.block + int(unit.start_block + 0.001), sim.rules.max_block)
	if sim.is_hunter(unit) and unit.data.hunt == UnitData.Hunt.BACKLINE:
		unit.flags["opening_jump"] = true
		unit.flags["jump_at"] = sim.tick
		unit.flags["prey"] = ""
	return unit
