class_name BondRules
extends RefCounted
## The hearts between you and your heroes (CardInstance.bond, BondData), one per sim; null
## without hearts. Trust: half a mana bar. Close: catches one heavy hit meant for You.
## Love: the bond card casts a shared skill. No rng here, and no sim reference is held.

const HEAVY_PERCENT := 12
const RAIN_TARGETS := 3
const DANCE_TURNS := 0.4

## True while a hit of Out of the Dark resolves.
var sure_crit: bool = false
## High Tide (BondMore): unit -> [[tick, hp]] once per second, `record_size` = 0 without it.
var record: Dictionary = {}
var record_size: int = 0
## Lasting effects: {"kind", "unit", "cast", "until", "next", ...}.
var _active: Array[Dictionary] = []
var _used: Dictionary = {} ## Bond id -> true: cast this fight.
var _caught: Dictionary = {} ## Unit id -> true: has caught its hit.
var _zones: int = 0


static func create(sim: BattleSim) -> BondRules:
	if not sim.rules.hearts_enabled:
		return null
	var found := false
	var record_size := 0
	for unit in sim.units:
		if unit.team != BattleSim.Team.PLAYER or unit.card == null or unit.card.bond < BondData.TRUST:
			continue
		found = true
		var data := unit.card.bond_skill()
		if data != null and data.id == &"tidebloom":
			record_size = int(ceil(data.value("turns") * sim.rules.turn_seconds)) + 1
		if unit.max_mana > 0:
			unit.mana = maxi(unit.mana, mini(unit.max_mana / 2, unit.max_mana - 1))
	if not found:
		return null
	var rules := BondRules.new()
	rules.record_size = record_size
	return rules


# ---------------------------------------------------------------- casting

func ready(sim: BattleSim, bond_id: StringName = &"") -> bool:
	return _caster_of(sim, bond_id) != null


## The living hero that can cast this skill now; "" = any bond skill.
func _caster_of(sim: BattleSim, bond_id: StringName) -> BattleUnit:
	if sim.finished:
		return null
	for unit in sim.living(BattleSim.Team.PLAYER):
		var data: BondData = unit.card.bond_skill() if unit.card != null else null
		if data != null and (bond_id == &"" or data.id == bond_id) and not _used.has(data.id) \
				and unit.data.hero_class != null:
			return unit
	return null


func cast(sim: BattleSim, bond_id: StringName) -> void:
	var unit := _caster_of(sim, bond_id)
	if unit == null or bond_id == &"":
		return
	_used[bond_id] = true
	var data := unit.card.bond_skill()
	var hero_class := unit.data.hero_class
	var power := sim._merged_power(unit, false) * sim._timing_factor(hero_class)
	if sim.relic_rules != null:
		power *= sim.relic_rules.skill_factor()
	var made := {"data": data, "unit": unit, "power": power, "magic": hero_class.magic_damage, "reacted": false,
		"source": sim._cast_source(unit, &"bond", data.id, data.skill_name)}
	var previous := _enter(sim, made)
	match data.id:
		&"emberroot":
			_shared_flame(sim, made)
		&"briarwyn":
			_two_arrows(sim, made)
		&"mosswarden":
			_announce(sim, made, [unit, sim.commander], [unit.cell], data.value("turns"))
			_last(sim, made, &"shield", data.value("turns"))["pool"] = int(data.value("block"))
		&"pyroclast":
			_announce(sim, made, [unit, sim.commander], [unit.cell], data.value("turns"))
			_last(sim, made, &"ride", data.value("turns"))
		&"raincaller":
			_eye_of_the_storm(sim, made)
		&"aegis_01":
			_announce(sim, made, [unit], [unit.cell], data.value("turns"))
			_last(sim, made, &"guard", data.value("turns"))["taken"] = 0
		&"nullwing":
			_vanish(sim, made)
		&"wildspark":
			_dance(sim, made)
		&"solpetal":
			_sunrise(sim, made)
		_:
			BondMore.cast(self, sim, made)
	_leave(sim, previous)


func _shared_flame(sim: BattleSim, made: Dictionary) -> void:
	var turns: float = made["data"].value("turns")
	var foes := _strongest(sim, 1)
	_announce(sim, made, foes, _cells(foes), turns)
	_last(sim, made, &"flame", turns)
	_hit(sim, made, foes, _amount(made, "damage_power"))


func _two_arrows(sim: BattleSim, made: Dictionary) -> void:
	var foes := _strongest(sim, 1)
	_announce(sim, made, foes, _cells(foes), 0.0)
	if foes.is_empty():
		return
	var amount := _amount(made, "damage_power")
	_hit(sim, made, [foes[0], foes[0]], amount)
	if foes[0].is_alive() or sim.finished:
		return
	var others := _strongest(sim, int(made["data"].value("jumps")))
	if others.is_empty():
		return
	_strike(sim, made, others, _cells(others))
	for foe in others:
		_hit(sim, made, [foe, foe], amount)


func _eye_of_the_storm(sim: BattleSim, made: Dictionary) -> void:
	var turns: float = made["data"].value("turns")
	var rest := _open_foes(sim)
	var lifted: Array[BattleUnit] = []
	while not rest.is_empty() and lifted.size() < RAIN_TARGETS:
		var front := rest[0].cell.y
		for foe in rest:
			front = maxi(front, foe.cell.y)
		for foe in rest.duplicate():
			if foe.cell.y == front:
				lifted.append(foe)
				rest.erase(foe)
	_announce(sim, made, lifted, _cells(lifted), turns)
	var effect := _last(sim, made, &"storm", turns)
	effect["lifted"] = lifted
	for foe in lifted:
		sim.stun(foe, sim.ticks(turns))
		# Bosses are only stunned (half as long): they stay in the fight.
		if not foe.is_boss:
			foe.flags["wake"] = effect["until"]


func _vanish(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var turns: float = made["data"].value("turns")
	_announce(sim, made, [unit, sim.commander], [unit.cell], turns)
	unit.flags["wake"] = _last(sim, made, &"hidden", turns)["until"]
	unit.target = null


func _dance(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var jumps := int(made["data"].value("jumps"))
	_announce(sim, made, [], [unit.cell], DANCE_TURNS)
	var effect := _last(sim, made, &"dance", DANCE_TURNS * 2.0)
	effect["left"] = jumps
	effect["step"] = maxi(int(round(sim.ticks(DANCE_TURNS) / float(maxi(jumps, 1)))), 1)
	effect["hit"] = {}
	effect["at"] = unit.cell
	_jump(sim, effect)


func _jump(sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	effect["next"] = sim.tick + int(effect["step"])
	effect["left"] -= 1
	var foes := _open_foes(sim)
	if foes.is_empty():
		return
	var fresh := foes.filter(func(u: BattleUnit) -> bool: return not effect["hit"].has(u.id))
	if fresh.is_empty():
		effect["hit"].clear()
		fresh = foes
	var next: BattleUnit = fresh[0]
	for foe: BattleUnit in fresh:
		if BattleSim.cells_apart(foe.cell, effect["at"]) < BattleSim.cells_apart(next.cell, effect["at"]):
			next = foe
	effect["hit"][next.id] = true
	effect["at"] = next.cell
	var cell := next.cell
	_strike(sim, made, [next], [cell])
	_hit(sim, made, [next], _amount(made, "damage_power"))
	_burn_cell(sim, made, cell)


## A burning cell like Phoenix Rush; landing there again renews it.
func _burn_cell(sim: BattleSim, made: Dictionary, cell: Vector2i) -> void:
	if sim.finished:
		return
	var turns: float = made["data"].value("turns")
	var until := sim.tick + sim.ticks(turns)
	for effect in _active:
		if effect["kind"] == &"fire" and effect["cell"] == cell:
			effect["until"] = until
			return
	_zones += 1
	var effect := _last(sim, made, &"fire", turns)
	effect["cell"] = cell
	effect["zone"] = "bond_zone_%d" % _zones
	var cells: Array[Vector2i] = [cell]
	sim._emit("zone", {"id": effect["zone"], "kind": "fire", "cells": cells, "seconds": turns * sim.rules.turn_seconds,
		"team": made["unit"].team})


func _sunrise(sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var percent: float = made["data"].value("revive")
	var foes := _open_foes(sim)
	_announce(sim, made, foes, _cells(foes), 0.0)
	# The revive path takes the first of the list: put the latest fallen there.
	for i in range(sim._fallen.size() - 1, -1, -1):
		var fallen: BattleUnit = sim._fallen[i]
		if not fallen.is_alive():
			sim._fallen.remove_at(i)
			sim._fallen.push_front(fallen)
			break
	if sim.revive(BattleSim.Team.PLAYER, int(percent)) == null:
		var weakest := unit
		for hero in sim.living(BattleSim.Team.PLAYER):
			if float(hero.hp) / hero.max_hp < float(weakest.hp) / weakest.max_hp:
				weakest = hero
		sim.heal(weakest, maxi(int(round(weakest.max_hp * percent / 100.0)), 1), unit)
	_hit(sim, made, foes, _amount(made, "damage_power"))


# ---------------------------------------------------------------- lasting effects

func on_tick(sim: BattleSim) -> void:
	if record_size > 0 and (sim.tick == 1 or sim.tick % BattleSim.TICKS_PER_SECOND == 0):
		BondMore.note(self, sim)
	for effect in _active.duplicate():
		if sim.finished:
			return
		var kind: StringName = effect["kind"]
		if kind != &"fire" and not effect["unit"].is_alive():
			_end(sim, effect)
		elif kind in BondMore.KINDS:
			BondMore.tick(self, sim, effect)
		elif kind == &"dance":
			if sim.tick >= effect["next"] and effect["left"] > 0:
				var previous := _enter(sim, effect["cast"])
				_jump(sim, effect)
				_leave(sim, previous)
			if effect["left"] <= 0:
				_end(sim, effect)
		else:
			if kind == &"fire" and sim.tick % sim.turn_ticks() == 0:
				_burn(sim, effect)
			if sim.tick >= effect["until"]:
				_end(sim, effect)


func _burn(sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var unit: BattleUnit = made["unit"]
	for foe in _open_foes(sim):
		if foe.cell == effect["cell"]:
			sim.isolated_hit(unit, foe, _amount(made, "burn_power"), int(unit.element), made["magic"], made["source"],
				true, false)


func _end(sim: BattleSim, effect: Dictionary) -> void:
	if not _active.has(effect):
		return
	_active.erase(effect)
	var kind: StringName = effect["kind"]
	if kind == &"fire":
		sim._emit("zone_end", {"id": effect["zone"]})
		return
	var made: Dictionary = effect["cast"]
	var unit: BattleUnit = effect["unit"]
	var previous := _enter(sim, made)
	match kind:
		&"storm":
			_crash(sim, effect)
		&"guard":
			if unit.is_alive():
				_beam(sim, effect)
		&"hidden":
			if int(unit.flags.get("wake", 0)) <= effect["until"]:
				unit.flags.erase("wake")
			if unit.is_alive():
				_ambush(sim, made)
		_:
			BondMore.end(self, sim, effect)
	_leave(sim, previous)
	sim._emit("bond_end", {"unit": unit.id, "id": String(made["data"].id)})


func _crash(sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var foes: Array[BattleUnit] = []
	for foe: BattleUnit in effect["lifted"]:
		if not foe.is_alive():
			continue
		if not foe.is_boss:
			if int(foe.flags.get("wake", 0)) <= effect["until"]:
				foe.flags.erase("wake")
			if foe.stun_ticks > 0:
				foe.stun_ticks = 0
				sim._end_stun(foe)
		foes.append(foe)
	_strike(sim, made, foes, _cells(foes))
	_hit(sim, made, foes, _amount(made, "damage_power"))


func _beam(sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var data: BondData = made["data"]
	var foes := _open_foes(sim)
	if foes.is_empty():
		return
	var counts: Dictionary = {}
	var column := foes[0].cell.x
	for foe in foes:
		counts[foe.cell.x] = counts.get(foe.cell.x, 0) + 1
		if counts[foe.cell.x] > counts.get(column, 0):
			column = foe.cell.x
	var line: Array[BattleUnit] = []
	line.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.x == column))
	var cells: Array[Vector2i] = []
	for y in BattleSim.BOARD_HEIGHT:
		if sim.layout.has_cell(Vector2i(column, y)):
			cells.append(Vector2i(column, y))
	_strike(sim, made, line, cells)
	_hit(sim, made, line, maxi(int(round(effect["taken"] * data.value("share") / 100.0)), _amount(made, "minimum_power")))


func _ambush(sim: BattleSim, made: Dictionary) -> void:
	for i in 2:
		var foes := _strongest(sim, 1)
		if foes.is_empty() or sim.finished:
			return
		_strike(sim, made, foes, _cells(foes))
		sure_crit = true
		_hit(sim, made, foes, _amount(made, "damage_power"))
		sure_crit = false


func _last(sim: BattleSim, made: Dictionary, kind: StringName, turns: float) -> Dictionary:
	var effect := {"kind": kind, "unit": made["unit"], "cast": made,
		"until": sim.tick + sim.ticks(turns), "next": sim.tick + BattleSim.TICKS_PER_SECOND}
	_active.append(effect)
	return effect


## The effect of this kind of a living hero, or {}.
func _of(kind: StringName) -> Dictionary:
	for effect in _active:
		if effect["kind"] == kind and effect["unit"].is_alive():
			return effect
	return {}


# ---------------------------------------------------------------- hooks

func on_card_played(sim: BattleSim, card: CardInstance) -> void:
	var flame := _of(&"flame")
	if flame.is_empty() or sim.finished or card.data.effects.any(func(e: Effect) -> bool: return e is BondEffect):
		return
	var made: Dictionary = flame["cast"]
	var foes := _strongest(sim, 1)
	if foes.is_empty():
		return
	var previous := _enter(sim, made)
	_strike(sim, made, foes, _cells(foes))
	_hit(sim, made, foes, _amount(made, "damage_power"))
	_leave(sim, previous)


## Climb On: the hero hits more than once. The other attack skills live in BondMore.
func after_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit, strength: int) -> void:
	BondMore.after_attack(self, sim, unit, foe, strength)
	var ride := _of(&"ride")
	if ride.is_empty() or ride["unit"] != unit:
		return
	for i in int(ride["cast"]["data"].value("attacks")) - 1:
		if sim.finished or not foe.is_alive() or not unit.is_alive():
			return
		sim._emit("attack", {"unit": unit.id, "target": foe.id})
		sim.deal_damage(unit, foe, strength, true)


## A hero is away (Out of the Dark, Last Waltz): enemies without a hero to attack wait.
func hidden() -> bool:
	return not _of(&"hidden").is_empty() or not _of(&"waltz").is_empty()


## Two Minds: this enemy leaves your side alone.
func entranced(sim: BattleSim, unit: BattleUnit) -> bool:
	return BondMore.entranced(self, sim, unit)


## Whether this attack is a sure crit: Out of the Dark, Cover My Blind Side.
func crits(source: BattleUnit, basic_attack: bool) -> bool:
	return sure_crit or (basic_attack and BondMore.crits(self, source))


## The hero of Priority: You cannot fall.
func holds(unit: BattleUnit) -> bool:
	var guard := _of(&"guard")
	return not guard.is_empty() and guard["unit"] == unit


## What is left of a hit on your side, before block.
func incoming(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int, basic: bool) -> int:
	if target.team != BattleSim.Team.PLAYER or amount <= 0:
		return amount
	if _untouchable(target):
		return 0
	var from_enemy := source.team == BattleSim.Team.ENEMY
	if from_enemy:
		BondMore.struck(self, sim, source)
	var guard := _of(&"guard")
	if from_enemy and not guard.is_empty():
		var hero: BattleUnit = guard["unit"]
		var data: BondData = guard["cast"]["data"]
		var less := int(round(amount * (1.0 - data.value("less") / 100.0)))
		if target == hero:
			guard["taken"] += less if not basic and sim.would_block(hero) else mini(less, hero.hp - 1)
			return less
		guard["taken"] += _take(sim, source, hero, less, not basic)
		return 0
	if not basic:
		amount = _shielded(sim, source if from_enemy else null, target, amount)
	if from_enemy and target.is_commander:
		amount = _catch(sim, source, target, amount, basic)
	return amount


## What is left of HP loss that ignores block (damage over time, thorns).
func loss(sim: BattleSim, target: BattleUnit, amount: int) -> int:
	if target.team != BattleSim.Team.PLAYER or amount <= 0:
		return amount
	if _untouchable(target):
		return 0
	var guard := _of(&"guard")
	if not guard.is_empty() and guard["unit"] == target:
		guard["taken"] += mini(amount, target.hp - 1)
	return amount


## Climb On and Out of the Dark keep You safe (the hidden hero is already untouchable).
func _untouchable(target: BattleUnit) -> bool:
	return target.is_commander and (not _of(&"ride").is_empty() or not _of(&"hidden").is_empty())


## Shoulder to Shoulder. `attacker` null = nothing goes back.
func _shielded(sim: BattleSim, attacker: BattleUnit, target: BattleUnit, amount: int) -> int:
	var shield := _of(&"shield")
	if shield.is_empty() or (target != shield["unit"] and not target.is_commander):
		return amount
	if amount <= 0 or (shield["pool"] <= 0 and not sim.is_stopped(target)):
		return amount
	# The shared Block: one point stops the whole skill.
	var absorbed := amount
	if not sim.is_stopped(target):
		shield["pool"] -= 1
		sim.stop_skill(target)
	if shield["pool"] <= 0:
		shield["until"] = sim.tick
	var made: Dictionary = shield["cast"]
	var unit: BattleUnit = shield["unit"]
	var previous := _enter(sim, made)
	unit.stats["shield"] += 1
	sim._booked(unit)["shield"] += 1
	target.stats["blocked"] += absorbed
	var back := int(round(absorbed * made["data"].value("share") / 100.0))
	if attacker != null and back > 0 and attacker.is_alive():
		sim.lose_hp(attacker, back, "Reflect", unit)
	_leave(sim, previous)
	return amount - absorbed


## Close: a hero takes a heavy hit meant for You. A fallen one makes it disappear.
func _catch(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int, basic: bool) -> int:
	var hit := 0 if not basic and sim.would_block(target) else amount
	if hit <= 0 or (hit * 100 < target.max_hp * HEAVY_PERCENT and hit < target.hp):
		return amount
	var catcher: BattleUnit = null
	for unit in sim.units:
		if unit.team != BattleSim.Team.PLAYER or unit.card == null or unit.card.bond < BondData.CLOSE \
				or _caught.has(unit.id) or (unit.is_alive() and unit.flags.has("wake")):
			continue
		# A living hero first, the one with most HP; else a fallen one.
		if catcher == null or unit.hp > catcher.hp:
			catcher = unit
	if catcher == null:
		return amount
	_caught[catcher.id] = true
	sim._emit("bond_catch", {"unit": catcher.id, "amount": hit})
	if catcher.is_alive():
		_take(sim, source, catcher, hit, false)
	return amount - hit


## A hit moved onto a hero, which it never takes below 1 HP. Returns what it lost.
func _take(sim: BattleSim, source: BattleUnit, hero: BattleUnit, amount: int, use_block: bool) -> int:
	var blocked := sim.take_block(hero, amount) if use_block else 0
	var before := hero.hp
	hero.hp = maxi(hero.hp - (amount - blocked), mini(before, 1))
	var removed := before - hero.hp
	hero.stats["blocked"] += blocked
	sim._record_damage(source, hero, blocked + removed, BattleSim.damage_type(int(source.element), sim.is_magic()))
	sim._emit("damage", {"source": source.id, "target": hero.id, "amount": removed, "blocked": blocked,
		"hp": hero.hp, "block": hero.block, "element": int(source.element), "crit": false, "effect": 0})
	sim._check_half_hp(hero)
	return blocked + removed


# ---------------------------------------------------------------- helpers

## Credits what follows to the hero; returns what to give back to `_leave`.
func _enter(sim: BattleSim, made: Dictionary) -> Array:
	var previous := [sim._caster, sim._source, sim._spell, sim._current_element, sim._magic]
	sim._caster = made["unit"]
	sim._source = made["source"]
	sim._spell = {}
	sim._current_element = int(made["unit"].element)
	sim._magic = true
	return previous


func _leave(sim: BattleSim, previous: Array) -> void:
	sim._caster = previous[0]
	sim._source = previous[1]
	sim._spell = previous[2]
	sim._current_element = previous[3]
	sim._magic = previous[4]


func _amount(made: Dictionary, key: String) -> int:
	return HeroSkill.amount(made["power"], made["data"].value(key), 1.0)


## One hit per entry, in the hero's element; one reaction per cast.
func _hit(sim: BattleSim, made: Dictionary, foes: Array, amount: int) -> void:
	var unit: BattleUnit = made["unit"]
	for foe: BattleUnit in foes:
		made["reacted"] = sim.isolated_hit(unit, foe, amount, int(unit.element), made["magic"], made["source"],
			made["reacted"], true)


func _open_foes(sim: BattleSim) -> Array[BattleUnit]:
	var foes: Array[BattleUnit] = []
	foes.assign(sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return not u.flags.has("wake")))
	return foes


## The enemies with the highest attack ("strongest" on every card), first one first.
func _strongest(sim: BattleSim, count: int) -> Array[BattleUnit]:
	var rest := _open_foes(sim)
	var result: Array[BattleUnit] = []
	while result.size() < count and not rest.is_empty():
		var best := sim._ranked(rest, Effect.Target.STRONGEST_ENEMY)
		result.append(best)
		rest.erase(best)
	return result


func _cells(units: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for unit: BattleUnit in units:
		cells.append(unit.cell)
	return cells


func _announce(sim: BattleSim, made: Dictionary, targets: Array, cells: Array, turns: float) -> void:
	var unit: BattleUnit = made["unit"]
	var data: BondData = made["data"]
	var spots: Array[Vector2i] = []
	spots.assign(cells)
	sim._emit("bond", {"unit": unit.id, "id": String(data.id), "name": data.skill_name, "element": int(unit.element),
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id), "cells": spots, "seconds": turns * sim.rules.turn_seconds})


## A later hit of the skill, for the screen.
func _strike(sim: BattleSim, made: Dictionary, targets: Array, cells: Array) -> void:
	var spots: Array[Vector2i] = []
	spots.assign(cells)
	sim._emit("bond_hit", {"unit": made["unit"].id, "id": String(made["data"].id),
		"targets": targets.map(func(u: BattleUnit) -> String: return u.id), "cells": spots})
