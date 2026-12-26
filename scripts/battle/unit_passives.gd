class_name UnitPassives
extends RefCounted
## Passives of enemies (PassiveData): the fixed ones of UnitData and those given per fight with
## BattleSim.use_passives(). Static; what a unit has is in BattleUnit.passives.
## Event `passive` {id, unit} when one visibly does something.

## Unit flags: its index in EncounterData.enemies, the turn its Thick Hide took a hit, Second Wind is
## used, and a hit of its summon is resolving.
const SLOT := "slot"
const HIDE := "hide_turn"
const WINDED := "winded"
const SUMMON_HIT := "summon_hit"
## Status -> the passive that refuses it.
const REFUSALS := {
	BattleUnit.Status.STUN: &"timeless",
	BattleUnit.Status.SILENCE: &"clear_mind",
	BattleUnit.Status.BLIND: &"sharp_eyes",
	BattleUnit.Status.SLOW: &"unshaken",
	BattleUnit.Status.POISON: &"sealed_wounds",
}

## StringName -> PassiveData, set by ContentLibrary.
static var pool: Dictionary = {}


static func has(unit: BattleUnit, id: StringName) -> bool:
	return unit != null and unit.passives.has(id)


## {id, name, text} per passive of `unit`, for the screen.
static func rows(unit: BattleUnit) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in unit.passives:
		var data: PassiveData = pool.get(id)
		if data != null:
			result.append({"id": id, "name": data.display_name, "text": data.text()})
	return result


## `count` different passives from the pool for `unit`, never one it has fixed.
static func draw(unit: UnitData, count: int, rng: RandomNumberGenerator) -> Array[StringName]:
	var open: Array[StringName] = []
	open.assign(pool.keys())
	# The same order whatever order the files loaded in.
	open.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id in unit.passives:
		_close(open, id)
	var result: Array[StringName] = []
	while result.size() < count and not open.is_empty():
		var id := open[rng.randi_range(0, open.size() - 1)]
		result.append(id)
		_close(open, id)
	return result


## Takes `id`, what it covers and what covers it out of `open`.
static func _close(open: Array[StringName], id: StringName) -> void:
	open.erase(id)
	var data: PassiveData = pool.get(id)
	for other in open.duplicate():
		if (data != null and data.covers.has(other)) or (pool[other] as PassiveData).covers.has(id):
			open.erase(other)


## `enemies` in the order they were built: the slots of `encounter` first, reinforcements after them.
static func number_slots(enemies: Array, encounter: EncounterData) -> void:
	var next := 0
	for i in encounter.enemies.size():
		var slot := encounter.enemies[i]
		if slot != null and slot.unit != null and next < enemies.size():
			enemies[next].flags[SLOT] = i
			next += 1


## `given`: index in EncounterData.enemies -> Array of passive ids.
static func give(enemies: Array, given: Dictionary) -> void:
	for unit: BattleUnit in enemies:
		if unit.team != BattleSim.Team.ENEMY or not unit.flags.has(SLOT):
			continue
		for id: StringName in given.get(unit.flags[SLOT], []):
			if not unit.passives.has(id):
				unit.passives.append(id)


static func show(sim: BattleSim, unit: BattleUnit, id: StringName) -> void:
	sim._emit("passive", {"id": id, "unit": unit.id})


## Whether a passive keeps `status` off `unit`; changes nothing.
static func stops(unit: BattleUnit, status: BattleUnit.Status) -> bool:
	return REFUSALS.has(status) and has(unit, REFUSALS[status])


## The same for a status that is about to land: says so.
static func refuse(sim: BattleSim, unit: BattleUnit, status: BattleUnit.Status) -> bool:
	if not stops(unit, status):
		return false
	show(sim, unit, REFUSALS[status])
	return true


## Burn that neither ticks nor goes (Fireproof).
static func holds_burn(sim: BattleSim, unit: BattleUnit) -> bool:
	if not has(unit, &"fireproof"):
		return false
	show(sim, unit, &"fireproof")
	return true


## Stolen Hour starts: who stays in it says so.
static func on_stolen_hour(sim: BattleSim) -> void:
	for unit in sim.living(BattleSim.Team.ENEMY):
		if has(unit, &"timeless"):
			show(sim, unit, &"timeless")


## Whether Thick Hide takes the next hit of `source`; changes nothing.
static func hide_up(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> bool:
	return has(target, &"thick_hide") and source.team != target.team and target.flags.get(HIDE, -1) != sim.turn


## True when Thick Hide takes this hit.
static func hide_takes(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float) -> bool:
	if amount <= 0.0 or not hide_up(sim, source, target):
		return false
	target.flags[HIDE] = sim.turn
	show(sim, target, &"thick_hide")
	return true


## Spirit Ward: the factor on a hit of `source`.
static func ward_factor(source: BattleUnit, target: BattleUnit) -> float:
	if not has(target, &"spirit_ward") or source.team != BattleSim.Team.PLAYER \
			or not (source.summoned or source.flags.has(SUMMON_HIT)):
		return 1.0
	return (pool[&"spirit_ward"] as PassiveData).value("share") / 100.0


## Second Wind: called after HP was lost.
static func on_hurt(sim: BattleSim, unit: BattleUnit) -> void:
	if not has(unit, &"second_wind") or unit.flags.has(WINDED) or not unit.is_alive() \
			or unit.hp * 100 > unit.max_hp * (pool[&"second_wind"] as PassiveData).value("hp"):
		return
	unit.flags[WINDED] = true
	show(sim, unit, &"second_wind")
	for status: BattleUnit.Status in BattleSim.DEBUFF_STATUSES:
		var stacks := unit.get_status(status)
		if stacks <= 0:
			continue
		if status == BattleUnit.Status.STUN:
			unit.stun_ticks = 0
			sim._end_stun(unit)
		else:
			unit.change_status(status, -stacks)
			_emit_status(sim, unit, status, -stacks)
	unit.flags.erase(StatusRules.DARK_SILENCE)


## Grudge.
static func on_detonate(sim: BattleSim) -> void:
	for unit in sim.living(BattleSim.Team.ENEMY):
		if not has(unit, &"grudge"):
			continue
		var amount := int((pool[&"grudge"] as PassiveData).value("strength"))
		show(sim, unit, &"grudge")
		unit.change_status(BattleUnit.Status.STRENGTH, amount)
		_emit_status(sim, unit, BattleUnit.Status.STRENGTH, amount)


## Hungry: `dead` is not a summon (nor a Spirit); bombs and totems do not count either.
static func on_died(sim: BattleSim, dead: BattleUnit) -> void:
	if dead.is_commander or dead.is_totem() or dead.flags.has(TrickRules.BOMB):
		return
	for unit in sim.units:
		if unit == dead or not unit.is_alive() or not has(unit, &"hungry") or not sim.wants_heal(unit):
			continue
		show(sim, unit, &"hungry")
		# Not part of what killed: a reaction or an echo would scale it.
		var previous := [sim._reacting, sim._repeat_factor, sim._source]
		sim._reacting = false
		sim._repeat_factor = 1.0
		sim._source = {}
		sim.heal(unit, maxi(roundi(unit.max_hp * (pool[&"hungry"] as PassiveData).value("heal") / 100.0), 1), unit)
		sim._reacting = previous[0]
		sim._repeat_factor = previous[1]
		sim._source = previous[2]


## For the bot: a card that only puts statuses on enemies which all of them refuse.
static func wasted(sim: BattleSim, card: CardData) -> bool:
	var foes := sim.living(BattleSim.Team.ENEMY)
	if card.effects.is_empty() or foes.is_empty():
		return false
	return card.effects.all(func(effect: Effect) -> bool:
		var status := effect as ApplyStatusEffect
		return status != null and status.targets_enemies() \
			and foes.all(func(foe: BattleUnit) -> bool: return stops(foe, status.status)))


static func _emit_status(sim: BattleSim, unit: BattleUnit, status: BattleUnit.Status, stacks: int) -> void:
	sim._emit("status", {"target": unit.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": stacks,
		"text": unit.status_text()})
