class_name PlayerSkillRules
extends RefCounted
## State of the Player skills that wait for something (Echo, Attunement, Iron Thorns, Last Order),
## and the facts of a fight that the unlock goals count. One per BattleSim.

## Reaches every cell from any aim.
const WHOLE_FIELD := 50.0

var _echo := false
var _wide := false
## Thorns stacks of Iron Thorns that go with the next hit.
var _thorns: int = 0
## Heroes that Last Order raised -> the tick they fall again.
var _risen: Dictionary = {}
var _row_element: int = -1
var _row_length: int = 0
var _rows: int = 0


func arm_echo() -> void:
	_echo = true


func arm_wide() -> void:
	_wide = true


func take_echo() -> bool:
	var armed := _echo
	_echo = false
	return armed


func take_wide() -> bool:
	var armed := _wide
	_wide = false
	return armed


## Gives You Thorns until the next hit; a second use before that hit replaces the first.
func guard(sim: BattleSim, stacks: int) -> void:
	_drop_thorns(sim)
	var before := sim.commander.get_status(BattleUnit.Status.THORNS)
	sim.add_status(sim.commander, BattleUnit.Status.THORNS, stacks)
	_thorns = sim.commander.get_status(BattleUnit.Status.THORNS) - before


func on_thorns_used(sim: BattleSim) -> void:
	_drop_thorns(sim)


func _drop_thorns(sim: BattleSim) -> void:
	var stacks := mini(_thorns, sim.commander.get_status(BattleUnit.Status.THORNS))
	_thorns = 0
	if stacks > 0:
		sim.add_status(sim.commander, BattleUnit.Status.THORNS, -stacks)


## Raises a fallen hero for some seconds. False when nobody fell.
func raise(sim: BattleSim, hp_percent: int, seconds: float) -> bool:
	var unit := sim.revive(BattleSim.Team.PLAYER, hp_percent)
	if unit == null:
		return false
	_risen[unit] = sim.tick + roundi(seconds * BattleSim.TICKS_PER_SECOND)
	return true


func on_tick(sim: BattleSim) -> void:
	for unit: BattleUnit in _risen.keys():
		if not unit.is_alive():
			_risen.erase(unit)
		elif sim.tick >= int(_risen[unit]):
			_risen.erase(unit)
			sim.lose_hp(unit, unit.hp, "Last Order", null, false)


## Three hand spells of one element in a row make a row; a fourth starts counting again.
func count_spell(element: int) -> void:
	_row_length = _row_length + 1 if element == _row_element else 1
	_row_element = element
	if _row_length == 3:
		_rows += 1
		_row_length = 0


func unlock_facts(sim: BattleSim) -> Dictionary:
	var placed := 0
	var alive := 0
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and not unit.is_commander and not unit.summoned:
			placed += 1
			if unit.is_alive() and not _risen.has(unit):
				alive += 1
	return {"won": sim.finished and sim.winner == "player", "heroes_placed": placed, "heroes_alive": alive,
		"heroes_lost": placed - alive, "your_hp": PlayerHp.to_hp(sim.commander.hp), "element_rows": _rows,
		"gold": sim.gold_earned()}
