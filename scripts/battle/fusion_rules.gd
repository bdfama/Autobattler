class_name FusionRules
extends RefCounted
## The fusion skills of merged heroes (FusionSkillData), one per sim; null without them.
## A damaging cast hits with the element of both halves, one after the other, and sets off
## one reaction at most. Damage over time uses the own element and leaves no marks.
## Holds no sim reference, so nothing keeps the fight alive.
##
## The first 9 skills are in this file. The others live in a FusionSet per batch (FusionNature);
## add the next batch the same way and list it in `_sets`. The shared helpers at the bottom
## (absorb, redirect, hide, move, summon, step) are for every set.

const SEED_REACH := 1

## Lasting effects: {"kind", "unit", "cast", "until", "next", ...}.
var _active: Array[Dictionary] = []
## Seeded enemy id -> {"cast", "generation"}.
var _seeds: Dictionary = {}
## Explosions of dead seeded enemies, resolved on the next tick: {"cell", "seed"}.
var _blasts: Array[Dictionary] = []
var _zones: int = 0
## The CARDs, ULTIMATEs and new SKILLs of David's heroes; the first set, so that it goes before the old ones.
var moves := HeroMoves.new()
var _sets: Array[FusionSet] = [moves, FusionNature.new(), FusionMech.new()]
## The hero that takes redirected damage right now: it stays at 1 HP.
var _floored: BattleUnit = null
var _summons: int = 0
## The cast of a SKILL that hits with basic attacks now (Whirlwind); their SkillLines extra.
var line_cast: Dictionary = {}


static func create(sim: BattleSim) -> FusionRules:
	if sim.relic_rules != null and ElementRelics.needs_moves(sim.relic_rules):
		return FusionRules.new()
	for unit in sim.units:
		if unit.kit or unit.hero_skills.any(func(s: Dictionary) -> bool: return s.has("fusion")):
			return FusionRules.new()
	return null


## Skills that take the enemy the player clicked: it is hit, or the line or jump goes through it.
const PICKS: Array[StringName] = [&"briarwyn", &"emberroot", &"wildspark", &"vesperthorn", &"frostfern", &"gloomorchid",
	&"rootquake", &"thornmaw", &"prismroot", &"titan_relay", &"hellcoil", &"gravemind_unit", &"voltstrider"]


## The enemy the player clicked, else the one the hero fights.
static func front_foe(sim: BattleSim, unit: BattleUnit, foes: Array[BattleUnit]) -> BattleUnit:
	if sim.chosen_foe() != null:
		return sim.chosen_foe()
	return unit.target if unit.target != null and unit.target.is_alive() and unit.target.team == BattleSim.Team.ENEMY \
		else sim._closest_to_source(unit, foes)


# ---------------------------------------------------------------- casting

func cast(sim: BattleSim, unit: BattleUnit, entry: Dictionary, strength: float) -> void:
	var data: FusionSkillData = entry["fusion"]
	var hero_class := unit.data.hero_class
	if data is HeroMoveData:
		_cast_move(sim, unit, entry, strength)
		return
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
		_:
			foes = _set_cast(sim, made)
	if sim.relic_rules != null and not sim.finished:
		RelicCasts.on_cast(sim.relic_rules, sim, unit, entry, foes, power)


## A CARD, SKILL or ULTIMATE: its amounts are a stat of the hero times the values of the move.
func _cast_move(sim: BattleSim, unit: BattleUnit, entry: Dictionary, strength: float) -> void:
	var data: HeroMoveData = entry["fusion"]
	var stats := HeroMoveData.stats_of(unit)
	var element := sim.element_override if sim.element_override >= 0 else data.element_for(unit.element)
	var power: float = float(stats.get(data.stat, 0)) * strength
	if sim.relic_rules != null and data.slot == HeroMoveData.Slot.SKILL:
		power *= sim.relic_rules.skill_factor()
	var made := {"data": data, "unit": unit, "power": power, "magic": data.stat == HeroMoveData.MAGIC, "reacted": false,
		"source": sim._cast_source(unit, &"fusion", data.id, data.display_name),
		"element": element}
	var foes := _set_cast(sim, made)
	if sim.finished or data.slot != HeroMoveData.Slot.SKILL:
		return
	if sim.relic_rules != null:
		RelicCasts.on_cast(sim.relic_rules, sim, unit, entry, foes, power)
	if sim.hero_rules != null:
		sim.hero_rules.on_skill(sim, unit)


## Lasting effects of a move of HeroMoves; the older skills keep their own rules.
func _is_move(effect: Dictionary) -> bool:
	return effect["cast"].get("set") == moves and effect["kind"] != &"twin"


func _set_cast(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var unit: BattleUnit = made["unit"]
	for skills in _sets:
		if (skills == moves and data is not HeroMoveData) or not skills.handles(data.id): # Some share an id, not the effect.
			continue
		made["set"] = skills
		var previous := [sim._caster, sim._source]
		sim._caster = unit
		sim._source = made["source"]
		var foes := skills.cast(self, sim, made)
		sim._caster = previous[0]
		sim._source = previous[1]
		return foes
	return []


func _thornline(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var row := _fullest_line(sim, foes, unit, true)
	var hit: Array[BattleUnit] = []
	hit.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.y == row))
	var cells: Array[Vector2i] = []
	for x in BattleSim.BOARD_WIDTH:
		if sim.layout.has_cell(Vector2i(x, row)):
			cells.append(Vector2i(x, row))
	var data: FusionSkillData = made["data"]
	_announce(sim, made, hit, cells, data.value("turns"))
	_hit(sim, made, hit, "damage_power")
	var effect := _last(sim, made, &"thorns", data.value("turns"), cells)
	effect["stunned"] = {}
	for foe in hit:
		_stun(sim, effect, foe)
	return hit


func _wildfire_seed(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	var hit: Array[BattleUnit] = []
	if foes.is_empty():
		return hit
	var target := front_foe(sim, unit, foes)
	hit.append(target)
	_announce(sim, made, hit, [target.cell], 0.0)
	# Before the damage, so a kill by the cast itself explodes too.
	_seeds[target.id] = {"cast": made, "generation": 0, "burn": 0}
	_hit(sim, made, hit, "damage_power")
	return hit


func _second_dawn(sim: BattleSim, made: Dictionary) -> void:
	var data: FusionSkillData = made["data"]
	_announce(sim, made, sim.living(BattleSim.Team.PLAYER), [], data.value("turns"))
	_last(sim, made, &"dawn", data.value("turns"))


func _living_fortress(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	_announce(sim, made, [unit], [unit.cell], data.value("turns"))
	_last(sim, made, &"fortress", data.value("turns"), [], {"taken": 0, "less": data.value("less"), "dies_with": true})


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
		var column := _fullest_line(sim, foes, unit, false, last_column)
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
			_announce(sim, made, line, cells, data.value("turns"))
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
		_last(sim, made, &"fire", data.value("turns"), burning)
	return all_hit


func _monsoon(sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	var cells: Array[Vector2i] = []
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			if sim.layout.has_cell(Vector2i(x, y)):
				cells.append(Vector2i(x, y))
	_announce(sim, made, foes, cells, data.value("turns"))
	_last(sim, made, &"rain", data.value("turns"), cells)
	_wet(sim, foes)
	_hit(sim, made, foes, "hit_power")
	return foes


func _bastion(sim: BattleSim, made: Dictionary) -> void:
	var data: FusionSkillData = made["data"]
	_announce(sim, made, sim.living(BattleSim.Team.PLAYER), [], data.value("turns"))
	_last(sim, made, &"bastion", data.value("turns"))["hits"] = int(data.value("hits"))


func _siege(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	_announce(sim, made, [unit], [unit.cell], data.value("turns"))
	_last(sim, made, &"siege", data.value("turns"), [], {"dies_with": true})


func _void_twin(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	# Only where the screen draws the copy: it takes no cell.
	var spot := unit.cell
	for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if sim.layout.has_cell(unit.cell + offset) and sim.unit_at(unit.cell + offset) == null:
			spot = unit.cell + offset
			break
	_announce(sim, made, [unit], [spot], data.value("turns"))
	_last(sim, made, &"twin", data.value("turns"), [], {"dies_with": true})


## Prism Split: the whole cast once more, without the rules that count casts.
func split_repeat(sim: BattleSim, unit: BattleUnit, echo: Dictionary) -> void:
	for skills in _sets:
		skills.on_split(self, sim, unit)
	sim.cast_all(unit, echo)


# ---------------------------------------------------------------- lasting effects

func on_tick(sim: BattleSim) -> void:
	for skills in _sets:
		skills.on_tick(self, sim)
	for blast in _blasts.duplicate():
		_blasts.erase(blast)
		if not sim.finished:
			_explode(sim, blast)
	for effect in _active.duplicate():
		if sim.finished:
			return
		if effect["kind"] == &"fortress" and sim.tick == effect["start"] + BattleSim.TICKS_PER_SECOND:
			_release_bosses(sim, effect)
		if sim.tick % sim.turn_ticks() == 0:
			_turn(sim, effect)
		if sim.tick >= effect["until"]:
			_end(sim, effect)


## The taunt on a boss is over: it chooses again.
func _release_bosses(sim: BattleSim, effect: Dictionary) -> void:
	for foe in sim.living(BattleSim.Team.ENEMY):
		if foe.is_boss and foe.target == effect["unit"]:
			foe.target = null


## What an effect does when a turn ends.
func _turn(sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	if _is_move(effect):
		moves.turn_end(self, sim, effect)
		return
	match effect["kind"]:
		&"thorns", &"fire":
			var there := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return effect["cells"].has(u.cell))
			for foe: BattleUnit in there:
				_tick_damage(sim, made, foe, "thorns_power" if effect["kind"] == &"thorns" else "burn_power")
				if effect["kind"] == &"thorns":
					_stun(sim, effect, foe)
		&"rain":
			var foes := sim.living(BattleSim.Team.ENEMY)
			_wet(sim, foes)
			for foe in foes:
				_tick_damage(sim, made, foe, "rain_power")
		_:
			if made.has("set"):
				(made["set"] as FusionSet).turn_end(self, sim, effect)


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
	match &"move" if _is_move(effect) else effect["kind"]:
		&"move":
			moves.finish(self, sim, effect)
		&"dawn":
			for hero in HealRules.with_you(sim, heroes):
				sim.heal(hero, HeroSkill.amount(made["power"], data.value("heal_power"), 1.0), unit)
		&"fortress":
			var total: float = effect["taken"] * data.value("share") / 100.0
			if total >= 1.0:
				for hero in HealRules.with_you(sim, heroes):
					sim.heal(hero, maxi(int(round(total / heroes.size())), 1), unit)
			for foe in sim.living(BattleSim.Team.ENEMY):
				if foe.target == unit:
					foe.target = null
		&"siege":
			unit.target = null
		_:
			if made.has("set"):
				(made["set"] as FusionSet).finish(self, sim, effect)
	sim._source = previous
	if effect.has("zone"):
		sim._emit("zone_end", {"id": effect["zone"]})
	sim._emit("fusion_end", {"unit": unit.id, "id": String(data.id)})


## Starts an effect; a second cast of the same hero replaces the first.
func _last(sim: BattleSim, made: Dictionary, kind: StringName, turns: float, cells: Array[Vector2i] = [],
		extra: Dictionary = {}) -> Dictionary:
	var unit: BattleUnit = made["unit"]
	for old in _active.duplicate():
		if old["unit"] == unit and old["kind"] == kind:
			_end(sim, old)
	var effect := {"kind": kind, "unit": unit, "cast": made, "until": sim.tick + sim.ticks(turns),
		"cells": cells, "start": sim.tick}
	effect.merge(extra)
	if kind in [&"thorns", &"fire", &"rain", &"flowers"] and not cells.is_empty():
		_zones += 1
		effect["zone"] = "zone_%d" % _zones
		sim._emit("zone", {"id": effect["zone"], "kind": String(kind), "cells": cells, "seconds": turns * sim.rules.turn_seconds,
			"team": unit.team})
	_active.append(effect)
	return effect


func _announce(sim: BattleSim, made: Dictionary, targets: Array, cells: Array, turns: float) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var spots: Array[Vector2i] = []
	spots.assign(cells)
	sim._emit("fusion", {"unit": unit.id, "id": String(data.id), "name": data.display_name, "element": int(unit.element),
		"part_element": unit.part_element, "targets": targets.map(func(u: BattleUnit) -> String: return u.id),
		"cells": spots, "seconds": turns * sim.rules.turn_seconds})


## Half of the amount in each element of the two halves.
func _hit(sim: BattleSim, made: Dictionary, foes: Array[BattleUnit], key: String) -> void:
	var data: FusionSkillData = made["data"]
	_dual(sim, made, foes, HeroSkill.amount(made["power"], data.value(key), 1.0), made["magic"])


func _dual(sim: BattleSim, made: Dictionary, foes: Array[BattleUnit], amount: int, magic: bool) -> void:
	var unit: BattleUnit = made["unit"]
	if made["data"] is HeroMoveData: # One hit, in the element of the hero.
		for foe in foes:
			made["reacted"] = sim.isolated_hit(unit, foe, maxi(amount, 1) + SkillLines.extra(sim, made, foe),
				made["element"], magic, made["source"], made["reacted"], true)
		return
	var half := maxi(int(round(amount / 2.0)), 1)
	for foe in foes:
		for element: int in [int(unit.element), unit.part_element]:
			made["reacted"] = sim.isolated_hit(unit, foe, half, element, magic, made["source"], made["reacted"], true)


func _tick_damage(sim: BattleSim, made: Dictionary, foe: BattleUnit, key: String) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	sim.isolated_hit(unit, foe, HeroSkill.amount(made["power"], data.value(key), 1.0), int(unit.element), made["magic"],
		made["source"], true, false)


## Flat points of a basic attack that a SKILL makes (FlatHits).
func line_points(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> int:
	return 0 if line_cast.is_empty() or line_cast["unit"] != source else SkillLines.extra(sim, line_cast, target)


## Once per enemy and cast of the thorns; bosses at most 1 s.
func _stun(sim: BattleSim, effect: Dictionary, foe: BattleUnit) -> void:
	if not foe.is_alive() or sim.finished or effect["stunned"].has(foe.id):
		return
	effect["stunned"][foe.id] = true
	var data: FusionSkillData = effect["cast"]["data"]
	var previous := [sim._caster, sim._source]
	sim._caster = effect["unit"]
	sim._source = effect["cast"]["source"]
	sim.add_status(foe, BattleUnit.Status.STUN, GameRules.stun_units(HeroSkill.STUN_TURNS))
	sim._caster = previous[0]
	sim._source = previous[1]


## Monsoon: marked with Water again, unless it reacted a moment ago.
func _wet(sim: BattleSim, foes: Array[BattleUnit]) -> void:
	if not BattleSim.hero_pairs:
		return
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
		_seeds[next.id] = {"cast": made, "generation": seed_entry["generation"] + 1, "burn": 0}
		if made["data"] is HeroMoveData and int(seed_entry["burn"]) > 0: # The seed takes all Burn along.
			var previous := [sim._caster, sim._source]
			sim._caster = made["unit"]
			sim._source = made["source"]
			sim.add_status(next, BattleUnit.Status.BURN, seed_entry["burn"])
			sim._caster = previous[0]
			sim._source = previous[1]


# ---------------------------------------------------------------- hooks

func on_died(sim: BattleSim, unit: BattleUnit) -> void:
	if _seeds.has(unit.id):
		_seeds[unit.id]["burn"] = unit.get_status(BattleUnit.Status.BURN)
		_blasts.append({"cell": unit.cell, "seed": _seeds[unit.id]})
		_seeds.erase(unit.id)
	for effect in _active.duplicate():
		if effect["unit"] == unit and effect.get("dies_with", false) and not sim.finished:
			_end(sim, effect)
	for skills in _sets:
		skills.on_died(self, sim, unit)


## After a hit that reached its target.
func after_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> void:
	for skills in _sets:
		skills.after_hit(self, sim, source, target)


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


## Second Dawn, and a hero that takes another's damage (Moon Bond).
func undying(unit: BattleUnit) -> bool:
	if unit.kit and _of(unit, &"overheat").get("undying", false):
		return true
	return unit == _floored or unit.team == BattleSim.Team.PLAYER and not unit.is_commander and not _any(&"dawn").is_empty()


## The hero an enemy has to attack (Living Fortress), or null. Bosses give in for 1 s.
func taunter(sim: BattleSim, enemy: BattleUnit) -> BattleUnit:
	if enemy.team != BattleSim.Team.ENEMY:
		return null
	var drawn := moves.taunted_by(sim, enemy)
	if drawn != null:
		return drawn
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


## Less damage for effects with "less" (Living Fortress, Ember Shell).
func reduced(target: BattleUnit, amount: int) -> int:
	for effect in _active:
		if effect["unit"] == target and effect.has("less") and amount > 0:
			amount = int(round(amount * (1.0 - effect["less"] / 100.0)))
	return amount


## Points less on every hit on `target` (the Ember Shell of a hero SKILL); added in FlatHits.
func hurt_points(target: BattleUnit) -> int:
	var points := 0
	for effect in _active:
		if effect["unit"] == target:
			points += int(effect.get("hurt", 0))
	return points


## Adds to effects that count damage ("taken"): of their own hero, or of their "victim".
func note_taken(target: BattleUnit, amount: int) -> void:
	for effect in _active:
		if effect.has("taken") and effect.get("victim", effect["unit"]) == target:
			effect["taken"] += amount


## A hit about to land: swallowed, reduced or taken over by another hero. Returns what is left.
func incoming(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int, basic: bool) -> int:
	if swallows(sim, source, target, amount):
		return 0
	return redirected(sim, source, target, reduced(target, amount), not basic)


## Moon Bond: the bonded hero takes it (a skill meets its Block) and never dies of it.
func redirected(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int, skill: bool = false) -> int:
	if _floored != null or amount <= 0:
		return amount
	for effect in _active:
		var guards: bool = effect["kind"] == &"guard_all" and target != effect["unit"] and target.team == BattleSim.Team.PLAYER \
				and not target.is_commander
		if effect.get("friend") != target and not guards:
			continue
		var taker: BattleUnit = effect["unit"]
		if not taker.is_alive() or is_hidden(taker):
			continue
		var blocked := sim.take_block(taker, amount) if skill else 0
		note_taken(taker, blocked)
		step(sim, effect["cast"], "redirect", [target], [target.cell])
		if amount > blocked:
			_floored = taker
			sim.lose_hp(taker, amount - blocked, "Guard", source)
			_floored = null
		return 0
	return amount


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
func rain_cooldown(turn_ticks: int) -> int:
	var effect := _any(&"rain")
	return 0 if effect.is_empty() or not BattleSim.hero_pairs else roundi(effect["cast"]["data"].value("cooldown") * turn_ticks)


## After a basic attack that hit: mortar shot and the twin's attack.
func after_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit, strength: int) -> void:
	moves.after_attack(self, sim, unit, foe, strength)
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
func _fullest_line(sim: BattleSim, foes: Array[BattleUnit], unit: BattleUnit, rows: bool, skip: int = -1) -> int:
	var chosen := sim.chosen_foe()
	if chosen != null and skip < 0:
		return chosen.cell.y if rows else chosen.cell.x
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


# ---------------------------------------------------------------- shared helpers

## A later visible moment of a fusion skill, for the screen.
func step(sim: BattleSim, made: Dictionary, step_name: String, targets: Array, cells: Array) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var spots: Array[Vector2i] = []
	spots.assign(cells)
	sim._emit("fusion_step", {"unit": unit.id, "id": String(data.id), "step": step_name,
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id), "cells": spots})


## Untargetable: nothing hits it, nothing targets it and it does nothing until reveal().
func hide_unit(sim: BattleSim, unit: BattleUnit) -> void:
	unit.flags["wake"] = 1 << 30
	unit.flags["ashes"] = true
	for foe in sim.living(BattleSim.Team.ENEMY):
		if foe.target == unit:
			foe.target = null


func reveal(unit: BattleUnit) -> void:
	unit.flags.erase("wake")
	unit.flags.erase("ashes")


func is_hidden(unit: BattleUnit) -> bool:
	return unit.flags.has("ashes")


## Whether a hero is only gone for a moment, so enemies wait instead of going for You.
func any_hidden(sim: BattleSim) -> bool:
	return sim.living(BattleSim.Team.PLAYER).any(is_hidden)


## The units an enemy's ability can pick: no hidden heroes, but the summoned ones.
func seen_by_enemies(sim: BattleSim, heroes: Array[BattleUnit]) -> Array[BattleUnit]:
	var seen: Array[BattleUnit] = []
	seen.assign(heroes.filter(func(u: BattleUnit) -> bool: return not is_hidden(u)))
	for unit in sim.units:
		if unit.summoned and unit.is_alive():
			seen.append(unit)
	return seen


## Moves a unit to the free cell nearest `center`.
func move_near(sim: BattleSim, unit: BattleUnit, center: Vector2) -> void:
	var cell := sim._free_cell(center, unit)
	if cell != unit.cell:
		sim.place_unit(unit, cell)


## Puts a small helper of the player's side on the free cell nearest `center`; null when none is.
func summon(sim: BattleSim, unit_name: String, element: CardData.Element, center: Vector2, hp: int, attack: int) -> BattleUnit:
	var data := UnitData.new()
	data.display_name = unit_name
	data.element = element
	data.board_scale = 0.6
	var made := BattleUnit.new()
	made.summoned = true
	made.data = data
	made.display_name = unit_name
	made.element = element
	made.team = BattleSim.Team.PLAYER
	made.max_hp = hp
	made.hp = hp
	made.attack = attack
	made.attack_ticks = 15
	made.attack_range = 1
	made.cell = sim._free_cell(center, made)
	if not sim.layout.has_cell(made.cell):
		return null
	_summons += 1
	made.id = "summon_%d" % _summons
	sim.units.append(made)
	return made


## Damage and HP loss on a summoned unit: none of the rules for heroes apply.
func hurt_summon(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int, cause: String = "",
		basic: bool = false) -> void:
	var blocked := sim.take_block(target, amount) if cause == "" and not basic else 0
	var lost := mini(amount - blocked, target.hp)
	target.hp -= lost
	# What heroes still do to a taken-over enemy (Burn, Poison) stays credited to them.
	var side := target.team
	if target.flags.has("taken") and (source == null or source.team == BattleSim.Team.PLAYER):
		target.team = BattleSim.Team.ENEMY
	sim._record_damage(source, target, blocked + lost, &"physical")
	target.team = side
	if cause == "":
		sim._emit("damage", {"source": source.id, "target": target.id, "amount": lost, "blocked": blocked,
			"hp": target.hp, "block": target.block, "element": int(source.element), "crit": false, "effect": 0})
	else:
		sim._emit("lose_hp", {"target": target.id, "amount": lost, "cause": cause, "hp": target.hp})
	if not target.is_alive():
		var killer := source
		if target.flags.has("taken"):
			# Its death counts as that of an enemy; the owner gets the kill.
			if source != null and source.team != BattleSim.Team.PLAYER:
				killer = target.flags["taken"]["unit"]
				killer.stats["kills"] += 1
			give_back(sim, target)
		sim._on_died(target, killer)


## A summoned unit attacks: the hit counts as its owner's fusion skill and leaves no mark.
func summon_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> void:
	var made: Dictionary = unit.flags["cast"]
	sim._emit("attack", {"unit": unit.id, "target": foe.id})
	var owner: BattleUnit = made["unit"]
	owner.flags[UnitPassives.SUMMON_HIT] = true
	sim.isolated_hit(owner, foe, unit.attack, int(unit.element), made["magic"], made["source"], true, false)
	owner.flags.erase(UnitPassives.SUMMON_HIT)


## Hostile Takeover: the enemy counts as a summoned helper, so no hero rules touch it, it is
## no longer a living enemy (the fight can end) and its attacks are those of the caster.
func take_over(sim: BattleSim, made: Dictionary, unit: BattleUnit, share: float) -> void:
	unit.flags["taken"] = made
	unit.flags["cast"] = made
	unit.flags["own_attack"] = unit.attack
	unit.attack = maxi(int(round(unit.attack * share)), 1)
	unit.summoned = true
	unit.team = BattleSim.Team.PLAYER
	unit.mark = CardData.Element.NEUTRAL
	_forget(sim, unit)


func give_back(sim: BattleSim, unit: BattleUnit) -> void:
	unit.attack = unit.flags["own_attack"]
	for flag: String in ["taken", "cast", "own_attack"]:
		unit.flags.erase(flag)
	unit.summoned = false
	unit.team = BattleSim.Team.ENEMY
	_forget(sim, unit)


## A unit changed sides: nobody keeps aiming at it, and it chooses anew.
func _forget(sim: BattleSim, unit: BattleUnit) -> void:
	unit.target = null
	for other in sim.units:
		if other.target == unit:
			other.target = null
	if sim.commander.target == unit:
		sim.commander.target = null


## Overheat: attacks come faster.
func hasted(unit: BattleUnit, ticks: float) -> float:
	var effect := _of(unit, &"overheat")
	return ticks if effect.is_empty() else maxi(int(round(ticks / effect["haste"])), 1)


## Repair Swarm on a hero (or You) right now, or empty.
func swarm(unit: BattleUnit) -> Dictionary:
	if unit.team != BattleSim.Team.PLAYER or unit.summoned or not unit.is_alive():
		return {}
	return _any(&"swarm")


## A heal that did not fit during Repair Swarm becomes 1 Block, once per turn per unit.
func overheal_block(sim: BattleSim, effect: Dictionary, target: BattleUnit) -> void:
	if target.flags.has("overheal_block") or target.block >= sim.rules.max_block:
		return
	target.flags["overheal_block"] = true
	target.block += 1
	var owner: BattleUnit = effect["unit"]
	owner.stats["shield"] += 1
	var previous := sim._source
	sim._source = effect["cast"]["source"]
	sim._booked(owner)["shield"] += 1
	sim._source = previous
	sim._emit("block", {"target": target.id, "amount": 1, "block": target.block})
	sim.legends.shared.on_block(sim, target)
	if sim.tick >= int(target.flags.get("swarm_step", 0)):
		target.flags["swarm_step"] = sim.tick + BattleSim.TICKS_PER_SECOND
		step(sim, effect["cast"], "overheal", [target], [target.cell])
