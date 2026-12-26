class_name LingerRules
extends RefCounted
## Spells that stay (CardData.linger_turns): the cells an aimed spell hit keep working while the
## fight runs, when a turn ends, for who stands there then. Damage goes the spell's own way, with the
## element, Mult, level and factors of the moment it was cast; no marks, no reactions. The same card
## on the same cells renews. No rng of its own.

var _areas: Array[Dictionary] = []
var _count: int = 0


## Call while the spell resolves: its aim, spell data and source are still set. `casts`: an echoed
## spell does not lie twice but works that much harder.
func add(sim: BattleSim, card: CardInstance, casts: int) -> void:
	var cells := _cells(sim)
	if cells.is_empty():
		return
	for area in _areas.duplicate():
		if area["card_id"] == String(card.data.id) and area["cells"] == cells:
			_end(sim, area)
	var parts: Array[Dictionary] = []
	for i in card.data.linger_effects.size():
		var effect := card.data.linger_effects[i]
		if effect == null:
			continue
		var element := int(card.data.linger_element(i))
		parts.append({"effect": effect, "element": element, "factor": sim._spell_factor(card.data, element) * casts})
	_count += 1
	var spell := sim._spell.duplicate()
	spell.merge({"touched": [], "healed": [], "hits": []}, true)
	var area := {"id": "spell_zone_%d" % _count, "card_id": String(card.data.id), "name": card.get_display_name(),
		"kind": String(card.data.lingering_kind()), "cells": cells, "turns": card.data.linger_turns,
		"element": int(card.data.element),
		# With `you_effects` David has his own version; the zone on the field leaves him out.
		"you": card.data.you_effects.is_empty(), "aim": sim._aim, "radius": sim._aim_radius, "shape": sim._aim_shape,
		"age": 0, "total": sim.ticks(card.data.linger_turns), "parts": parts, "spell": spell,
		"source": sim._source, "level": card.effect_level(), "mult": sim.mult.hit_value()}
	_areas.append(area)
	sim._emit("zone", {"id": area["id"], "kind": area["kind"], "cells": cells, "turns": area["turns"],
		"seconds": area["turns"] * sim.rules.turn_seconds, "team": BattleSim.Team.PLAYER})


## Once per running tick.
func on_tick(sim: BattleSim) -> void:
	for area in _areas.duplicate():
		if sim.finished:
			return
		area["age"] += 1
		if sim.tick % sim.turn_ticks() == 0:
			_pulse(sim, area)
		if area["age"] >= area["total"]:
			_end(sim, area)


func clear(sim: BattleSim) -> void:
	for area in _areas.duplicate():
		_end(sim, area)


func list(sim: BattleSim) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for area in _areas:
		var row := {}
		for key: String in ["id", "card_id", "name", "kind", "cells", "turns", "element", "aim", "radius", "shape"]:
			row[key] = area[key]
		row["turns_left"] = ceili(float(area["total"] - area["age"]) / sim.turn_ticks())
		result.append(row)
	return result


func _end(sim: BattleSim, area: Dictionary) -> void:
	if _areas.has(area):
		_areas.erase(area)
		sim._emit("zone_end", {"id": area["id"]})


## The floor cells the resolving spell covers.
func _cells(sim: BattleSim) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var probe := BattleUnit.new()
	var probes: Array[BattleUnit] = [probe]
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			probe.cell = Vector2i(x, y)
			if sim.layout.has_cell(probe.cell) and not sim._in_area(probes, sim._aim, sim._aim_radius, sim._aim_shape).is_empty():
				cells.append(probe.cell)
	return cells


func _pulse(sim: BattleSim, area: Dictionary) -> void:
	var spell := sim._spell
	var source := sim._source
	var caster := sim._caster
	var magic := sim._magic
	var no_marks := sim._no_marks
	var element := sim._current_element
	var override := sim._mult_override
	sim._spell = area["spell"]
	sim._source = area["source"]
	sim._caster = sim.commander
	sim._magic = true
	sim._no_marks = true
	sim._mult_override = area["mult"]
	var level: int = area["level"] - 1
	for part: Dictionary in area["parts"]:
		var effect: Effect = part["effect"]
		sim._current_element = part["element"]
		var standing := _standing(sim, area, effect.targets_enemies())
		if area["you"] and not effect.targets_enemies() and effect.covers_player() and sim.commander.is_alive() and not standing.has(sim.commander):
			standing.append(sim.commander)
		for unit in standing:
			if effect is DamageEffect:
				var damage := effect as DamageEffect
				sim.deal_damage(sim.commander, unit, damage.exact_amount(level) * float(part["factor"]), false,
					sim.hit_options(damage))
			elif effect is HealEffect:
				var healed := (effect as HealEffect).exact_amount(level)
				sim.spell_heal(unit, HealRules.in_points(effect, unit, roundi(healed)) if unit.is_commander
					else roundi(healed * float(part["factor"])))
			elif effect is BlockEffect:
				sim.gain_block(unit)
	sim._spell = spell
	sim._source = source
	sim._caster = caster
	sim._magic = magic
	sim._no_marks = no_marks
	sim._current_element = element
	sim._mult_override = override


## Who stands in it now; a player without heroes is in every area of his side.
func _standing(sim: BattleSim, area: Dictionary, enemies: bool) -> Array[BattleUnit]:
	var cells: Array = area["cells"]
	var result := sim.living(BattleSim.Team.ENEMY if enemies else BattleSim.Team.PLAYER).filter(
		func(u: BattleUnit) -> bool: return cells.has(u.cell))
	if area["you"] and not enemies and not sim._has_fighters() and sim.commander.is_alive():
		result.append(sim.commander)
	return result
