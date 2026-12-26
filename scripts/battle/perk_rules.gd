class_name PerkRules
extends RefCounted
## Level-up perks with a fight rule (PerkData.rule), one per sim; null without them.
## BattleUnit.perk_rules holds rule -> perk name. Holds no sim reference.

const ECHO_EVERY := 2
const STAND_TURNS := 1
const EXECUTE_BELOW := 16
const RICOCHET_SHARE := 0.5
const GIANT_DAMAGE := 135 ## Per hero level: 1.5% of a world 2 boss, halved.
const SLOW_BURN_STACKS := 2 ## Burn added per hit on a burning enemy.
const FIRST_STUN_TURNS := 0.5
const PHASE_TURNS := 2
const THIEF_MANA := 6
const CORE_DAMAGE := 65 ## Per hero level.
const REAPER_HEAL := 18 ## Per hero level.

## Heroes that fight on (Last Stand).
var _standing: Array[BattleUnit] = []
## Heroes whose Reaper filled the bar; they cast on the next tick.
var _reaped: Array[BattleUnit] = []
## Unstable Core explosions, resolved on the next tick: {"unit", "cell"}.
var _blasts: Array[Dictionary] = []


static func create(sim: BattleSim) -> PerkRules:
	for unit in sim.units:
		if not unit.perk_rules.is_empty():
			var made := PerkRules.new()
			for other in sim.units:
				made.register(sim, other)
			return made
	return null


func register(sim: BattleSim, unit: BattleUnit) -> void:
	for rule: StringName in unit.perk_rules:
		sim._row(_source(unit, rule))


func _source(unit: BattleUnit, rule: StringName) -> Dictionary:
	return FightSources.source(&"perk", rule, unit.perk_rules[rule], unit)


static func _has(unit: BattleUnit, rule: StringName) -> bool:
	return unit != null and unit.perk_rules.has(rule)


## Reports that a rule did something.
func _fire(sim: BattleSim, unit: BattleUnit, rule: StringName) -> void:
	sim._row(_source(unit, rule))["uses"] += 1
	sim._emit("perk", {"unit": unit.id, "rule": String(rule)})


func on_tick(sim: BattleSim) -> void:
	for blast in _blasts.duplicate():
		_blasts.erase(blast)
		_explode(sim, blast)
	for unit in _standing.duplicate():
		if sim.tick >= unit.flags["p_stand"]:
			_fall(sim, unit)
	for unit in _reaped.duplicate():
		if not unit.is_alive():
			_reaped.erase(unit)
		elif not sim.finished and sim.can_act(unit):
			_reaped.erase(unit)
			sim.gain_mana(unit, unit.max_mana)


# ---------------------------------------------------------------- damage

## First Blood.
func forced_crit(source: BattleUnit, basic: bool) -> bool:
	return basic and source.attacks_made == 1 and _has(source, &"first_blood")


## Phase Step: true when the hit misses; the hero is then behind the attacker.
func dodges(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> bool:
	if not _has(target, &"phase_step") or source.team == target.team or source.is_commander or not source.is_alive() \
			or not sim.can_act(target) or sim.tick < int(target.flags.get("p_phase", 0)):
		return false
	target.flags["p_phase"] = sim.tick + sim.ticks(PHASE_TURNS)
	_fire(sim, target, &"phase_step")
	sim.place_behind(target, source)
	return true


## Guardian: another hero takes the whole blow that would kill. True when it did.
func guard(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int) -> bool:
	if target.team != BattleSim.Team.PLAYER or target.is_commander or amount < target.hp or sim._hp_floor(target) > 0:
		return false
	for hero in sim.living(BattleSim.Team.PLAYER):
		if hero == target or not _has(hero, &"guardian") or hero.flags.has("p_guarded") or hero.flags.has("wake"):
			continue
		hero.flags["p_guarded"] = true
		_fire(sim, hero, &"guardian")
		sim.lose_hp(hero, amount, "Guard", source)
		if hero.is_alive() and not sim.finished:
			_with_source(sim, hero, &"guardian", func() -> void:
				sim.gain_block(hero))
		return true
	return false


## Runs `work` with the perk's own row as the source of what it does.
func _with_source(sim: BattleSim, unit: BattleUnit, rule: StringName, work: Callable) -> void:
	var previous := sim._source
	sim._source = _source(unit, rule)
	work.call()
	sim._source = previous


## Slow Burn: a hit on a burning enemy adds Burn. A reaction is no hit of the hero.
func _slow_burn(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> void:
	if sim.finished or sim._reacting or not _has(source, &"slow_burn") or target.team == source.team \
			or not target.is_alive() or target.get_status(BattleUnit.Status.BURN) <= 0:
		return
	_fire(sim, source, &"slow_burn")
	var caster := sim._caster
	sim._caster = source
	_with_source(sim, source, &"slow_burn", func() -> void:
		sim.add_status(target, BattleUnit.Status.BURN, SLOW_BURN_STACKS))
	sim._caster = caster


## Slow Burn, then Executioner.
func after_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> void:
	_slow_burn(sim, source, target)
	if sim.finished or not _has(source, &"executioner") or target.team == source.team or target.is_commander \
			or target.is_boss or not target.is_alive() or target.hp * 100 >= target.max_hp * EXECUTE_BELOW:
		return
	_fire(sim, source, &"executioner")
	var previous := sim._source
	sim._source = _source(source, &"executioner")
	sim.lose_hp(target, target.hp, "Execute", source)
	sim._source = previous


## After a basic attack that hit. `strength` is the attack's damage before resists.
func after_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit, strength: int) -> void:
	if unit.team != BattleSim.Team.PLAYER or unit.perk_rules.is_empty() or foe.is_commander:
		return
	if _has(unit, &"first_blood") and unit.attacks_made == 1 and foe.is_alive():
		_fire(sim, unit, &"first_blood")
		sim.stun(foe, sim.ticks(FIRST_STUN_TURNS))
	if _has(unit, &"mana_thief") and foe.is_alive() and foe.mana > 0 and unit.max_mana > 0:
		var stolen := mini(foe.mana, GameRules.charge_share(THIEF_MANA))
		_fire(sim, unit, &"mana_thief")
		sim.drain_mana(foe, stolen)
		sim.add_mana(unit, stolen)
	if _has(unit, &"giant_slayer") and foe.is_alive() and not sim.finished \
			and (foe.is_boss or foe.is_elite or sim._encounter_kind == EncounterData.Kind.ELITE):
		_fire(sim, unit, &"giant_slayer")
		var previous := sim._source
		sim._source = _source(unit, &"giant_slayer")
		sim.lose_hp(foe, GIANT_DAMAGE * unit.level, "Giant Slayer", unit)
		sim._source = previous
	if _has(unit, &"ricochet") and not sim.finished:
		var next: BattleUnit = null
		for other in sim.living(BattleSim.Team.ENEMY):
			if other != foe and (next == null or BattleSim.cells_apart(other.cell, foe.cell) < BattleSim.cells_apart(next.cell, foe.cell)):
				next = other
		if next != null:
			_fire(sim, unit, &"ricochet")
			var previous := sim._source
			sim._source = _source(unit, &"ricochet")
			sim.deal_damage(unit, next, maxi(int(round(strength * RICOCHET_SHARE)), 1))
			sim._source = previous


# ---------------------------------------------------------------- Last Stand

## The first time it would die it stays at 1 HP for a while; after every other save.
func save(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.is_alive() or not _has(unit, &"last_stand") or unit.flags.has("p_stood"):
		return
	unit.flags["p_stood"] = true
	unit.flags["p_stand"] = sim.tick + sim.ticks(STAND_TURNS)
	unit.hp = 1
	unit.attack_cooldown /= 2
	unit.move_cooldown /= 2
	_standing.append(unit)
	_fire(sim, unit, &"last_stand")


func standing(unit: BattleUnit) -> bool:
	return _standing.has(unit)


## A fight that ends during a Last Stand: the hero still dies.
func on_finish(sim: BattleSim) -> void:
	for unit in _standing:
		sim._emit("lose_hp", {"target": unit.id, "amount": unit.hp, "cause": "Last Stand", "hp": 0})
		unit.hp = 0
	_standing.clear()


## The end of a Last Stand: nothing saves it now.
func _fall(sim: BattleSim, unit: BattleUnit) -> void:
	_standing.erase(unit)
	if sim.finished or not unit.is_alive():
		return
	var lost := unit.hp
	DeathRules.note_blow(unit, null, "Last Stand", lost)
	unit.hp = 0
	unit.stats["taken"] += lost
	sim._emit("lose_hp", {"target": unit.id, "amount": lost, "cause": "Last Stand", "hp": 0})
	sim._on_died(unit, null)


# ---------------------------------------------------------------- deaths and casts

func on_died(sim: BattleSim, unit: BattleUnit, killer: BattleUnit) -> void:
	_standing.erase(unit)
	_reaped.erase(unit)
	if _has(unit, &"unstable_core"):
		_blasts.append({"unit": unit, "cell": unit.cell})
	if unit.team == BattleSim.Team.ENEMY and _has(killer, &"reaper") and not killer.companion and killer.is_alive() and killer.max_mana > 0 \
			and not sim.finished and not sim.is_silenced(killer):
		killer.mana = killer.max_mana
		sim._emit("mana", {"unit": killer.id, "mana": killer.mana, "max_mana": killer.max_mana})
		_fire(sim, killer, &"reaper")
		_with_source(sim, killer, &"reaper", func() -> void:
			sim.heal(killer, REAPER_HEAL * killer.level, killer))
		if not _reaped.has(killer):
			_reaped.append(killer)


func _explode(sim: BattleSim, blast: Dictionary) -> void:
	var unit: BattleUnit = blast["unit"]
	if sim.finished:
		return
	_fire(sim, unit, &"unstable_core")
	var amount := CORE_DAMAGE * unit.level
	for foe in sim.living(BattleSim.Team.ENEMY):
		if BattleSim.cells_apart(foe.cell, blast["cell"]) <= 1:
			var previous := sim._source
			sim._source = _source(unit, &"unstable_core")
			sim.relic_damage(unit, foe, amount, CardData.Element.NEUTRAL)
			sim._source = previous


## A cast uses the bar a Reaper filled.
func on_cast_start(unit: BattleUnit) -> void:
	_reaped.erase(unit)


## Echo: every ECHO_EVERY-th skill once more. The repeat itself does not count.
func after_cast(sim: BattleSim, unit: BattleUnit, echo: Dictionary, skill: int) -> void:
	if not echo.is_empty() or not _has(unit, &"echo") or sim.finished or not unit.is_alive():
		return
	var casts := int(unit.flags.get("p_casts", 0)) + 1
	unit.flags["p_casts"] = casts
	if casts % ECHO_EVERY == 0:
		_fire(sim, unit, &"echo")
		sim.cast_all(unit, {"skill": skill, "perk": true})
