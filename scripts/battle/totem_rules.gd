class_name TotemRules
extends RefCounted
## Rules of the totems (UnitData.totem_rule), one per sim; null without one. A rule works while
## its totem lives, with the numbers of UnitData.totem_value(); damage grows with the world like
## the totem's HP. Each rule that does something emits "totem" {unit, rule, targets (ids)}.
## Holds no sim reference.

## Bosses follow a taunt only this long, like that of Living Fortress.
const BOSS_TAUNT_TICKS := BattleSim.TICKS_PER_SECOND

var _totems: Array[BattleUnit] = []
## Bombs that fell, resolved on the next tick: {"unit", "cell"}.
var _blasts: Array[Dictionary] = []
var _spells: int = 0 ## Spells cast this fight.


static func create(sim: BattleSim) -> TotemRules:
	var made := TotemRules.new()
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and unit.is_totem() and unit.data.totem_rule != &"":
			made._totems.append(unit)
	return null if made._totems.is_empty() else made


func _working(rule: StringName) -> Array[BattleUnit]:
	return _totems.filter(func(u: BattleUnit) -> bool: return u.data.totem_rule == rule and u.is_alive())


static func _value(unit: BattleUnit, key: String) -> float:
	return unit.data.totem_value(key, unit.level)


static func _damage(sim: BattleSim, unit: BattleUnit) -> int:
	return int(round(_value(unit, "damage") * sim.totem_growth()))


func _source(unit: BattleUnit) -> Dictionary:
	return FightSources.source(&"totem", unit.data.id, unit.display_name, unit)


func _fire(sim: BattleSim, unit: BattleUnit, targets: Array[BattleUnit]) -> void:
	sim._row(_source(unit))["uses"] += 1
	sim._emit("totem", {"unit": unit.id, "rule": String(unit.data.totem_rule),
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id)})


func _hit(sim: BattleSim, unit: BattleUnit, target: BattleUnit, amount: int, element: int, marks: bool) -> void:
	if amount > 0:
		sim.isolated_hit(unit, target, amount, element, element != CardData.Element.NEUTRAL, _source(unit), false, marks)


# ---------------------------------------------------------------- fight

func on_tick(sim: BattleSim) -> void:
	# The taunt on bosses is over: they choose again.
	if sim.tick - sim.round_start_tick == BOSS_TAUNT_TICKS:
		for foe in sim.living(BattleSim.Team.ENEMY):
			if foe.is_boss and foe.target in _working(&"taunt"):
				foe.target = null
	for blast in _blasts.duplicate():
		if sim.finished:
			return
		_blasts.erase(blast)
		var unit: BattleUnit = blast["unit"]
		var near := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool:
			return BattleSim.cells_apart(u.cell, blast["cell"]) <= _value(unit, "radius") and not u.flags.has("wake"))
		_fire(sim, unit, near)
		for foe: BattleUnit in near:
			_hit(sim, unit, foe, _damage(sim, unit), int(unit.element), false)


func on_died(unit: BattleUnit) -> void:
	if unit in _totems and unit.data.totem_rule == &"bomb":
		_blasts.append({"unit": unit, "cell": unit.cell})


## The totem this enemy has to attack, see nearest_taunt(); a new choice is an event.
func taunter(sim: BattleSim, enemy: BattleUnit) -> BattleUnit:
	var best := nearest_taunt(sim, enemy)
	if best != null and enemy.target != best:
		_fire(sim, best, [enemy] as Array[BattleUnit])
	return best


## The nearest totem that taunts this enemy, or null.
func nearest_taunt(sim: BattleSim, enemy: BattleUnit) -> BattleUnit:
	if enemy.team != BattleSim.Team.ENEMY or (enemy.is_boss and sim.tick - sim.round_start_tick >= BOSS_TAUNT_TICKS):
		return null
	var best: BattleUnit = null
	for unit in _working(&"taunt"):
		if not unit.flags.has("wake") and (best == null
				or BattleSim.cells_apart(unit.cell, enemy.cell) < BattleSim.cells_apart(best.cell, enemy.cell)):
			best = unit
	return best


## Thorns: after a basic attack that hit a totem.
func after_attack(sim: BattleSim, attacker: BattleUnit, foe: BattleUnit) -> void:
	if sim.finished or attacker.team != BattleSim.Team.ENEMY or not attacker.is_alive() or not foe in _working(&"thorns"):
		return
	_fire(sim, foe, [attacker] as Array[BattleUnit])
	_hit(sim, foe, attacker, _damage(sim, foe), int(foe.element), false)


# ---------------------------------------------------------------- spells

func _attuned(element: int, key: String) -> float:
	var percent := 0.0
	for unit in _working(&"attune"):
		if unit.defense_element() == element:
			percent += _value(unit, key)
	return percent


## A merged spell is as wide as its better half.
func area_factor(data: CardData) -> float:
	var percent := 0.0
	for element in _elements(data):
		percent = maxf(percent, _attuned(element, "area"))
	return 1.0 + percent / 100.0


func power_factor(element: int) -> float:
	return 1.0 + _attuned(element, "power") / 100.0


static func _elements(data: CardData) -> Array[int]:
	var elements: Array[int] = [int(data.element)]
	if data.is_merged_spell():
		elements.assign(data.halves.map(func(half: CardData) -> int: return int(half.element)))
	return elements


## A spell is about to resolve; returns how many extra times.
func on_spell(sim: BattleSim, data: CardData) -> int:
	for unit in _working(&"attune"):
		if unit.defense_element() in _elements(data):
			_fire(sim, unit, [] as Array[BattleUnit])
	_spells += 1
	var left := _spells
	for unit in _working(&"echo"):
		left -= int(_value(unit, "count"))
		if left <= 0:
			_fire(sim, unit, [] as Array[BattleUnit])
			return 1
	return 0


## Prism: `hits` are the direct hits of the spell, {"target", "element", "amount" (before magic,
## resists and the Mult)}. Each enemy takes a share of what it got, once per element.
func after_spell(sim: BattleSim, hits: Array) -> void:
	var prisms := _working(&"prism")
	if prisms.is_empty() or hits.is_empty():
		return
	var totals: Array[Dictionary] = []
	for hit: Dictionary in hits:
		var opposite := _opposite(hit["element"])
		if opposite == CardData.Element.NEUTRAL:
			continue
		var found := false
		for total in totals:
			if total["target"] == hit["target"] and total["element"] == opposite:
				total["amount"] += hit["amount"]
				found = true
		if not found:
			totals.append({"target": hit["target"], "element": opposite, "amount": hit["amount"]})
	for unit in prisms:
		var alive := totals.filter(func(t: Dictionary) -> bool: return t["target"].is_alive())
		if alive.is_empty() or sim.finished:
			return
		var targets: Array[BattleUnit] = []
		for total in alive:
			if not total["target"] in targets:
				targets.append(total["target"])
		_fire(sim, unit, targets)
		for total in alive:
			_hit(sim, unit, total["target"], int(round(total["amount"] * _value(unit, "power") / 100.0)), total["element"], true)


static func _opposite(element: int) -> int:
	for pair in TeamMult.OPPOSITES:
		if element in pair:
			return pair[1] if pair[0] == element else pair[0]
	return CardData.Element.NEUTRAL
