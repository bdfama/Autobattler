class_name FusionRules
extends RefCounted
## The fusion skills of merged heroes (FusionSkillData), one per sim; null without them.
## A damaging cast hits with the element of both halves, one after the other, and sets off
## one reaction at most. Damage over time uses the own element and leaves no marks.
## Holds no sim reference, so nothing keeps the fight alive.

const SEED_REACH := 1

## Lasting effects: {"kind", "unit", "cast", "until", "next", ...}.
var _active: Array[Dictionary] = []
## Seeded enemy id -> {"cast", "generation"}.
var _seeds: Dictionary = {}
## Explosions of dead seeded enemies, resolved on the next tick: {"cell", "seed"}.
var _blasts: Array[Dictionary] = []
var _zones: int = 0


static func create(sim: BattleSim) -> FusionRules:
	for unit in sim.units:
		if unit.hero_skills.any(func(s: Dictionary) -> bool: return s.has("fusion")):
			return FusionRules.new()
	return null


# ---------------------------------------------------------------- casting

func cast(sim: BattleSim, unit: BattleUnit, entry: Dictionary, strength: float) -> void:
	var data: FusionSkillData = entry["fusion"]
	var hero_class := unit.data.hero_class
	var power := sim._merged_power(unit, false) * strength * sim._timing_factor(hero_class)
	if sim.relic_rules != null:
		power *= sim.relic_rules.skill_factor()
	var made := {"data": data, "unit": unit, "power": power, "magic": hero_class.magic_damage, "reacted": false,
		"source": sim._cast_source(unit, &"fusion", data.id, data.display_name)}
	var foes: Array[BattleUnit] = []
	match data.id:
		&"briarwyn":
			foes = _thornline(sim, made)
		&"emberroot":
			foes = _wildfire_seed(sim, made)
		&"solpetal":
			_second_dawn(sim, made)
		&"mosswarden":
			_living_fortress(sim, made)
		&"wildspark":
			foes = _phoenix_rush(sim, made)
		&"raincaller":
			foes = _monsoon(sim, made)
		&"aegis_01":
			_bastion(sim, made)
		&"pyroclast":
			_siege(sim, made)
		&"nullwing":
			_void_twin(sim, made)
	if sim.relic_rules != null and not sim.finished:
		sim.relic_rules.on_cast(sim, unit, entry, foes, power)


func _thornline(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var row := _fullest_line(foes, unit, true)
	var hit: Array[BattleUnit] = []
	hit.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.y == row))
	var cells: Array[Vector2i] = []
	for x in BattleSim.BOARD_WIDTH:
		if sim.layout.has_cell(Vector2i(x, row)):
			cells.append(Vector2i(x, row))
	var data: FusionSkillData = made["data"]
	_announce(sim, made, hit, cells, data.value("seconds"))
	_hit(sim, made, hit, "damage_power")
	var effect := _last(sim, made, &"thorns", data.value("seconds"), cells)
	effect["rooted"] = {}
	for foe in hit:
		_root(sim, effect, foe)
	return hit


func _wildfire_seed(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	var hit: Array[BattleUnit] = []
	if foes.is_empty():
		return hit
	var target := unit.target if unit.target != null and unit.target.is_alive() and unit.target.team == BattleSim.Team.ENEMY \
		else sim._closest_to_source(unit, foes)
	hit.append(target)
	_announce(sim, made, hit, [target.cell], 0.0)
	# Before the damage, so a kill by the cast itself explodes too.
	_seeds[target.id] = {"cast": made, "generation": 0}
	_hit(sim, made, hit, "damage_power")
	return hit


func _second_dawn(sim: BattleSim, made: Dictionary) -> void:
	var data: FusionSkillData = made["data"]
	_announce(sim, made, sim.living(BattleSim.Team.PLAYER), [], data.value("seconds"))
	_last(sim, made, &"dawn", data.value("seconds"))


func _living_fortress(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	_announce(sim, made, [unit], [unit.cell], data.value("seconds"))
	_last(sim, made, &"fortress", data.value("seconds"))["taken"] = 0


func _phoenix_rush(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var all_hit: Array[BattleUnit] = []
	var burning: Array[Vector2i] = []
	var announced := false
	var last_column := -1
	for charge in 2:
		var foes := sim.living(BattleSim.Team.ENEMY)
		if foes.is_empty() or sim.finished or not unit.is_alive():
			break
		var column := _fullest_line(foes, unit, false, last_column)
		last_column = column
		var line: Array[BattleUnit] = []
		line.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.x == column))
		var far := line[0]
		for foe in line:
			if absi(foe.cell.y - unit.cell.y) > absi(far.cell.y - unit.cell.y):
				far = foe
		var direction := 1 if far.cell.y > unit.cell.y else -1
		var cells: Array[Vector2i] = []
		var y := unit.cell.y
		while true:
			if sim.layout.has_cell(Vector2i(column, y)):
				cells.append(Vector2i(column, y))
			if y == far.cell.y:
				break
			y += direction
		for cell in cells:
			if not burning.has(cell):
				burning.append(cell)
		if not announced:
			_announce(sim, made, line, cells, data.value("seconds"))
			announced = true
		var goal := Vector2(column, far.cell.y + direction)
		_hit(sim, made, line, "damage_power")
		all_hit.append_array(line)
		if unit.is_alive() and not sim.finished:
			var cell := sim._free_cell(goal, unit)
			if cell != unit.cell:
				sim.place_unit(unit, cell)
			unit.target = null
		if not line.any(func(u: BattleUnit) -> bool: return not u.is_alive()):
			break
	if announced:
		_last(sim, made, &"fire", data.value("seconds"), burning)
	return all_hit


func _monsoon(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	var cells: Array[Vector2i] = []
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			if sim.layout.has_cell(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	_announce(sim, made, foes, cells, data.value("seconds"))
	_last(sim, made, &"rain", data.value("seconds"), cells)
	_wet(sim, foes)
	_hit(sim, made, foes, "hit_power")
	return foes


func _bastion(sim: BattleSim, made: Dictionary) -> void:
	var data: FusionSkillData = made["data"]
	_announce(sim, made, sim.living(BattleSim.Team.PLAYER), [], data.value("seconds"))
	_last(sim, made, &"bastion", data.value("seconds"))["hits"] = int(data.value("hits"))


func _siege(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	_announce(sim, made, [unit], [unit.cell], data.value("seconds"))
	_last(sim, made, &"siege", data.value("seconds"))


func _void_twin(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	# Only where the screen draws the copy: it takes no cell.
	var spot := unit.cell
	for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if sim.layout.has_cell(unit.cell + offset) and sim.unit_at(unit.cell + offset) == null:
			spot = unit.cell + offset
			break
	_announce(sim, made, [unit], [spot], data.value("seconds"))
	_last(sim, made, &"twin", data.value("seconds"))


# ---------------------------------------------------------------- lasting effects

func on_tick(sim: BattleSim) -> void:
	for blast in _blasts.duplicate():
		_blasts.erase(blast)
		if not sim.finished:
			_explode(sim, blast)
	for effect in _active.duplicate():
		if sim.finished:
			return
		if sim.tick >= effect["next"]:
			effect["next"] += BattleSim.TICKS_PER_SECOND
			_second(sim, effect)
		if sim.tick >= effect["until"]:
			_end(sim, effect)


## One second of an effect.
func _second(sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	match effect["kind"]:
		&"fortress":
			# The taunt on a boss is over: it chooses again.
			for foe in sim.living(BattleSim.Team.ENEMY):
				if foe.is_boss and foe.target == effect["unit"]:
					foe.target = null
		&"thorns", &"fire":
			var there := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return effect["cells"].has(u.cell))
			for foe: BattleUnit in there:
				_tick_damage(sim, made, foe, "thorns_power" if effect["kind"] == &"thorns" else "burn_power")
				if effect["kind"] == &"thorns":
					_root(sim, effect, foe)
		&"rain":
			var foes := sim.living(BattleSim.Team.ENEMY)
			_wet(sim, foes)
			for foe in foes:
				_tick_damage(sim, made, foe, "rain_power")


func _end(sim: BattleSim, effect: Dictionary) -> void:
	if not _active.has(effect):
		return
	_active.erase(effect)
	var made: Dictionary = effect["cast"]
	var unit: BattleUnit = effect["unit"]
	var data: FusionSkillData = made["data"]
	var heroes := sim.living(BattleSim.Team.PLAYER)
	var previous := sim._source
	sim._source = made["source"]
	match effect["kind"]:
		&"dawn":
			for hero in heroes:
				sim.heal(hero, HeroSkill.amount(made["power"], data.value("heal_power"), 1.0), unit)
		&"fortress":
			var total: float = effect["taken"] * data.value("share") / 100.0
			if total >= 1.0:
				for hero in heroes:
					sim.heal(hero, maxi(int(round(total / heroes.size())), 1), unit)
			for foe in sim.living(BattleSim.Team.ENEMY):
				if foe.target == unit:
					foe.target = null
		&"siege":
			unit.target = null
	sim._source = previous
	if effect.has("zone"):
		sim._emit("zone_end", {"id": effect["zone"]})
	sim._emit("fusion_end", {"unit": unit.id, "id": String(data.id)})


## Starts an effect; a second cast of the same hero replaces the first.
func _last(sim: BattleSim, made: Dictionary, kind: StringName, seconds: float, cells: Array[Vector2i] = []) -> Dictionary:
	var unit: BattleUnit = made["unit"]
	for old in _active.duplicate():
		if old["unit"] == unit and old["kind"] == kind:
			_end(sim, old)
	var effect := {"kind": kind, "unit": unit, "cast": made, "until": sim.tick + int(round(seconds * BattleSim.TICKS_PER_SECOND)),
		"next": sim.tick + BattleSim.TICKS_PER_SECOND, "cells": cells, "start": sim.tick}
	if kind in [&"thorns", &"fire", &"rain"]:
		_zones += 1
		effect["zone"] = "zone_%d" % _zones
		sim._emit("zone", {"id": effect["zone"], "kind": String(kind), "cells": cells, "seconds": seconds,
			"team": unit.team})
	_active.append(effect)
	return effect


func _announce(sim: BattleSim, made: Dictionary, targets: Array, cells: Array, seconds: float) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var spots: Array[Vector2i] = []
	spots.assign(cells)
	sim._emit("fusion", {"unit": unit.id, "id": String(data.id), "name": data.display_name, "element": int(unit.element),
		"part_element": unit.part_element, "targets": targets.map(func(u: BattleUnit) -> String: return u.id),
		"cells": spots, "seconds": seconds})


## Half of the amount in each element of the two halves.
func _hit(sim: BattleSim, made: Dictionary, foes: Array[BattleUnit], key: String) -> void:
	var data: FusionSkillData = made["data"]
	_dual(sim, made, foes, HeroSkill.amount(made["power"], data.value(key), 1.0), made["magic"])


func _dual(sim: BattleSim, made: Dictionary, foes: Array[BattleUnit], amount: int, magic: bool) -> void:
	var unit: BattleUnit = made["unit"]
	var half := maxi(int(round(amount / 2.0)), 1)
	for foe in foes:
		for element: int in [int(unit.element), unit.part_element]:
			made["reacted"] = sim.isolated_hit(unit, foe, half, element, magic, made["source"], made["reacted"], true)


func _tick_damage(sim: BattleSim, made: Dictionary, foe: BattleUnit, key: String) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	sim.isolated_hit(unit, foe, HeroSkill.amount(made["power"], data.value(key), 1.0), int(unit.element), made["magic"],
		made["source"], true, false)


## Once per enemy and cast of the thorns; bosses at most 1 s.
func _root(sim: BattleSim, effect: Dictionary, foe: BattleUnit) -> void:
	if not foe.is_alive() or sim.finished or effect["rooted"].has(foe.id):
		return
	effect["rooted"][foe.id] = true
	var data: FusionSkillData = effect["cast"]["data"]
	var previous := [sim._caster, sim._source]
	sim._caster = effect["unit"]
	sim._source = effect["cast"]["source"]
	sim.add_status(foe, BattleUnit.Status.ROOT, 1 if foe.is_boss else int(data.value("root")))
	sim._caster = previous[0]
	sim._source = previous[1]


## Monsoon: marked with Water again, unless it reacted a moment ago.
func _wet(sim: BattleSim, foes: Array[BattleUnit]) -> void:
	for foe in foes:
		if foe.is_alive() and foe.mark != CardData.Element.WATER and sim.tick >= int(foe.flags.get("rain_ready", 0)):
			sim.set_mark(foe, CardData.Element.WATER)


func _explode(sim: BattleSim, blast: Dictionary) -> void:
	var seed_entry: Dictionary = blast["seed"]
	var made: Dictionary = seed_entry["cast"]
	var data: FusionSkillData = made["data"]
	var cell: Vector2i = blast["cell"]
	var near: Array[BattleUnit] = []
	near.assign(sim.living(BattleSim.Team.ENEMY).filter(
		func(u: BattleUnit) -> bool: return BattleSim.cells_apart(u.cell, cell) <= SEED_REACH))
	_hit(sim, made, near, "blast_power")
	if seed_entry["generation"] >= int(data.value("generations")):
		return
	var rest := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return not _seeds.has(u.id))
	for i in int(data.value("jumps")):
		if rest.is_empty():
			return
		var next: BattleUnit = rest[0]
		for foe: BattleUnit in rest:
			if BattleSim.cells_apart(foe.cell, cell) < BattleSim.cells_apart(next.cell, cell):
				next = foe
		rest.erase(next)
		_seeds[next.id] = {"cast": made, "generation": seed_entry["generation"] + 1}


# ---------------------------------------------------------------- hooks

func on_died(sim: BattleSim, unit: BattleUnit) -> void:
	if _seeds.has(unit.id):
		_blasts.append({"cell": unit.cell, "seed": _seeds[unit.id]})
		_seeds.erase(unit.id)
	for effect in _active.duplicate():
		if effect["unit"] == unit and effect["kind"] in [&"fortress", &"siege", &"twin"] and not sim.finished:
			_end(sim, effect)


func _of(unit: BattleUnit, kind: StringName) -> Dictionary:
	for effect in _active:
		if effect["unit"] == unit and effect["kind"] == kind:
			return effect
	return {}


func _any(kind: StringName) -> Dictionary:
	for effect in _active:
		if effect["kind"] == kind:
			return effect
	return {}


## Second Dawn.
func undying(unit: BattleUnit) -> bool:
	return unit.team == BattleSim.Team.PLAYER and not unit.is_commander and not _any(&"dawn").is_empty()


## The hero an enemy has to attack (Living Fortress), or null. Bosses give in for 1 s.
func taunter(sim: BattleSim, enemy: BattleUnit) -> BattleUnit:
	if enemy.team != BattleSim.Team.ENEMY:
		return null
	for effect in _active:
		if effect["kind"] == &"fortress" and effect["unit"].is_alive() \
				and (not enemy.is_boss or sim.tick - effect["start"] < BattleSim.TICKS_PER_SECOND):
			return effect["unit"]
	return null


## Siege Mode: stands still and reaches everywhere.
func sieging(unit: BattleUnit) -> bool:
	return not _of(unit, &"siege").is_empty()


func twin_active(unit: BattleUnit) -> bool:
	return not _of(unit, &"twin").is_empty()


## Strength of a repeat by the Void Twin.
func twin_share(unit: BattleUnit) -> float:
	var effect := _of(unit, &"twin")
	return 0.0 if effect.is_empty() else effect["cast"]["data"].value("percent") / 100.0


## Less damage for a Living Fortress.
func reduced(target: BattleUnit, amount: int) -> int:
	var effect := _of(target, &"fortress")
	if effect.is_empty() or amount <= 0:
		return amount
	return int(round(amount * (1.0 - effect["cast"]["data"].value("less") / 100.0)))


func note_taken(target: BattleUnit, amount: int) -> void:
	var effect := _of(target, &"fortress")
	if not effect.is_empty():
		effect["taken"] += amount


## Bastion Protocol: true when this hit on a hero is swallowed.
func swallows(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int) -> bool:
	if amount <= 0 or source.team == target.team or target.team != BattleSim.Team.PLAYER or target.is_commander:
		return false
	var effect := _any(&"bastion")
	if effect.is_empty():
		return false
	effect["hits"] -= 1
	if effect["hits"] <= 0:
		_end(sim, effect)
	return true


## Shortest time between two reactions on an enemy in the rain; 0 = no rain.
func rain_cooldown() -> int:
	var effect := _any(&"rain")
	return 0 if effect.is_empty() else int(round(effect["cast"]["data"].value("cooldown") * BattleSim.TICKS_PER_SECOND))


## After a basic attack that hit: mortar shot and the twin's attack.
func after_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit, strength: int) -> void:
	var siege := _of(unit, &"siege")
	if not siege.is_empty() and not sim.finished:
		var area: Array[BattleUnit] = []
		area.assign(sim.living(BattleSim.Team.ENEMY).filter(
			func(u: BattleUnit) -> bool: return BattleSim.cells_apart(u.cell, foe.cell) <= 1))
		_hit(sim, siege["cast"], area, "shot_power")
	var twin := _of(unit, &"twin")
	if not twin.is_empty() and foe.is_alive() and not foe.is_commander and not sim.finished:
		var share: float = twin["cast"]["data"].value("percent") / 100.0
		_dual(sim, twin["cast"], [foe] as Array[BattleUnit], maxi(int(round(strength * share)), 1), false)


## The row (`rows`) or column with most enemies; ties: nearest to the unit. `skip` is left out.
func _fullest_line(foes: Array[BattleUnit], unit: BattleUnit, rows: bool, skip: int = -1) -> int:
	var counts: Dictionary = {}
	for foe in foes:
		var line := foe.cell.y if rows else foe.cell.x
		counts[line] = counts.get(line, 0) + 1
	if counts.size() > 1:
		counts.erase(skip)
	var own := unit.cell.y if rows else unit.cell.x
	var best := -1
	for line: int in counts:
		if best < 0 or counts[line] > counts[best] or (counts[line] == counts[best] and absi(line - own) < absi(best - own)):
			best = line
	return best
