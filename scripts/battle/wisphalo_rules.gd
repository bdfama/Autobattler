class_name WisphaloRules
extends RefCounted
## WISPHALO (code name: world end). From `rules.world_end_turn` on, at every turn end everyone alive
## on both sides loses `rules.world_end_steps` of max HP at once: no Block, resists, Mult, thorns or
## reflect. Bosses take half. Relic rules: `doomsday` and `halo_shard` start it sooner (`early`),
## `doomsday` spares your side the first `spared` hits, `falling_halo` lets each Detonate pull it
## `closer`, `wisps_blessing` turns the first hit on your side into healing.
## Holds no reference to the sim.

const CAUSE := "WISPHALO"
const BOSS_SHARE := 0.5

## The percent of the step being resolved; 0 = none. The result is decided after all of it.
var ending: int = 0
## Turns Detonates have pulled it closer in this fight.
var _pulled: int = 0
## Turns it starts later: those of the round before.
var _shift: int = 0


## A new round: it counts from `turn` on.
func restart(turn: int) -> void:
	_shift = turn - 1
	_pulled = 0


## The turn at whose end it first strikes.
func start(sim: BattleSim) -> int:
	var early := _val(sim, &"doomsday", "early") + _val(sim, &"halo_shard", "early")
	return sim.rules.world_end_turn + _shift - int(early) - _pulled


## Percent of max HP everyone loses at the end of `p_turn`; 0 before the first step.
func percent(sim: BattleSim, p_turn: int) -> int:
	var steps := sim.rules.world_end_steps
	var index := p_turn - start(sim)
	if index < 0 or steps.is_empty():
		return 0
	return roundi(steps[mini(index, steps.size() - 1)] * 100.0)


## Whether the hit at the end of `p_turn` passes your side by.
func spares(sim: BattleSim, p_turn: int) -> bool:
	var index := p_turn - start(sim)
	return index >= 0 and index < int(_val(sim, &"doomsday", "spared"))


## A Detonate is done: never earlier than the end of this turn, nothing once it has struck.
func on_detonate(sim: BattleSim) -> void:
	var pull := mini(int(_val(sim, &"falling_halo", "closer")), start(sim) - sim.turn)
	if pull > 0:
		_pulled += pull
		sim.relic_rules._flash(sim, &"falling_halo")


## The turn end. Below 100% saves still work; at the last step nothing survives (bosses lose half of
## it). The win is checked first.
func strike(sim: BattleSim) -> void:
	var amount := percent(sim, sim.turn)
	if amount <= 0:
		return
	var spared := spares(sim, sim.turn)
	var blessed := sim.turn == start(sim) and sim.relic_rules != null and sim.relic_rules.has(&"wisps_blessing")
	var last := amount >= 100
	sim._emit("world_end", {"turn": sim.turn, "percent": amount, "spared": spared, "blessed": blessed})
	if blessed:
		sim.relic_rules._flash(sim, &"wisps_blessing")
	var hit: Array[BattleUnit] = []
	var lost: Dictionary = {}
	var healed: Dictionary = {}
	for unit in sim._all_living():
		# A taken-over enemy is still an enemy here.
		var yours := unit.team == BattleSim.Team.PLAYER and not unit.flags.has("taken")
		var before := unit.hp
		if yours and blessed and not StatusRules.is_poisoned(unit):
			unit.hp = mini(unit.hp + _share(unit, amount), unit.max_hp)
			healed[unit] = unit.hp - before
			continue
		if yours and (spared or blessed):
			continue
		if unit.is_boss:
			sim._drop_hp(unit, _share(unit, amount * BOSS_SHARE))
		elif last:
			unit.hp = 0
		else:
			sim._drop_hp(unit, _share(unit, amount))
		if not last:
			sim._cheat_death(unit)
		hit.append(unit)
		lost[unit] = maxi(before - unit.hp, 0)
		unit.stats["taken"] += lost[unit]
	ending = amount
	if not sim._enemies_left() and (sim.round_rules == null or not sim.round_rules.pending()):
		sim.commander.hp = maxi(sim.commander.hp, 1)
	for unit: BattleUnit in healed:
		sim.report_hp(unit, CAUSE, healed[unit])
	for unit in hit:
		sim._emit("lose_hp", {"target": unit.id, "amount": lost[unit], "cause": CAUSE, "hp": unit.hp})
	for unit in hit:
		if unit.is_alive():
			sim._check_half_hp(unit)
			continue
		unit.flags.erase("wake")
		if unit.flags.has("taken"):
			sim.wisp_cards.summons(sim).give_back(sim, unit)
		sim._on_died(unit)
	ending = 0
	var won := not sim._enemies_left() and (sim.round_rules == null or not sim.round_rules.pending())
	if won:
		sim.commander.hp = maxi(sim.commander.hp, 1)
		sim._finish("player")
	elif last or not sim.commander.is_alive():
		sim.commander.hp = 0
		sim.lost_to_world_end = true
		sim._finish("enemies")


func _share(unit: BattleUnit, amount: float) -> int:
	return maxi(roundi(unit.max_hp * amount / 100.0), 1)


func _val(sim: BattleSim, rule: StringName, key: String) -> float:
	return sim.relic_rules.val_or(rule, key) if sim.relic_rules != null else 0.0
