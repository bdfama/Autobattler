class_name MarkRules
extends RefCounted
## David in danger: at the start of each turn some enemies are marked and go for You. How a marked one gets
## there depends on its Kind (act()): a boss and a ranged enemy strike from where they stand, a flyer flies over
## first, a walker runs and strikes within REACH of BattleSim.PLAYER_CELL. Harmful skills reach You as well (a
## walker's only from within REACH) and both do more damage (rules.mark_damage). Taunts and totems draw a
## marked enemy away again; Come at Me wins over them. A walker or flyer in melee with a hero is held there
## (held_by()): it fights that hero and is not marked. No rng.
## Of several random hits only every VOLLEY_STEP-th one (1st, 4th, ...) goes to You.

enum Kind { BOSS, RANGED, FLYER, WALKER }

const VOLLEY_STEP := 3
const RANGED_FROM := 3 ## Attack range from which an enemy shoots.
const REACH := 2 ## Cells from PLAYER_CELL from which a walker strikes You.
const RUN := 1.0 / 3.0 ## A running step's share of a normal one.

var count: int
var share: float ## Of rules.mark_damage, in this fight.
var marked: Array[BattleUnit] = [] ## This turn's.
## On while EnemyPlans fixes random targets: those are stored as drawn, and redirected only when used.
var drawing: bool = false
var _times: Dictionary = {} ## BattleUnit -> turns it was marked.
var _volleys: Dictionary = {} ## BattleUnit -> random hits so far of the effect that hits several times.
var _sim: WeakRef ## The sim owns this.


func _init(sim: BattleSim, p_count: int, p_share: float = 1.0) -> void:
	_sim = weakref(sim)
	count = p_count
	share = p_share


## The turn that is about to be planned (sim.turn).
func draw() -> void:
	var sim: BattleSim = _sim.get_ref()
	var pool := sim.living(BattleSim.Team.ENEMY).filter(_may_be_marked)
	var before := marked.duplicate()
	marked.clear()
	while marked.size() < count and not pool.is_empty():
		var best: BattleUnit = pool[0]
		for unit: BattleUnit in pool:
			if _rank(unit, before) < _rank(best, before):
				best = unit
		pool.erase(best)
		marked.append(best)
		_times[best] = int(_times.get(best, 0)) + 1


func _may_be_marked(unit: BattleUnit) -> bool:
	var sim: BattleSim = _sim.get_ref()
	if unit.summoned or unit.flags.has(TrickRules.BOMB) or unit.flags.has("wake") \
			or unit.flags.has(CallRules.CALLED) or unit.stun_ticks >= sim.turn_ticks() or _melee_hero(unit) != null:
		return false
	return not unit.is_boss or sim.round_turn(sim.turn) % 2 == 0


## Lower goes first: boss, ranged, flyer, walker on its way (marked the turn `before`, there, or hunting You),
## other melee, tank; within one, hunters of You, then who was marked least.
func _rank(unit: BattleUnit, before: Array) -> Array[int]:
	var group := 4
	if unit.is_boss:
		group = 0
	elif unit.data != null and unit.data.unit_class == UnitData.UnitClass.SENTINEL:
		group = 5
	elif kind_of(unit) == Kind.RANGED:
		group = 1
	elif kind_of(unit) == Kind.FLYER:
		group = 2
	elif unit in before or _hunts_you(unit) or _near(unit):
		group = 3
	return [group, 0 if _hunts_you(unit) else 1, int(_times.get(unit, 0))]


static func _hunts_you(unit: BattleUnit) -> bool:
	return unit.data != null and unit.data.hunt == UnitData.Hunt.PLAYER


static func kind_of(unit: BattleUnit) -> Kind:
	if unit.is_boss:
		return Kind.BOSS
	if unit.attack_range >= RANGED_FROM:
		return Kind.RANGED
	return Kind.FLYER if unit.data != null and unit.data.flies else Kind.WALKER


static func _near(unit: BattleUnit) -> bool:
	return BattleSim.cells_apart(unit.cell, BattleSim.PLAYER_CELL) <= REACH


## A marked walker that is not at You yet.
func is_running(unit: BattleUnit) -> bool:
	var sim: BattleSim = _sim.get_ref()
	return goes_for_you(unit) and kind_of(unit) == Kind.WALKER and not _near(unit) and not sim.skill_rules.draws(unit)


## The tick of an enemy that goes_for_you().
func act(unit: BattleUnit) -> void:
	var sim: BattleSim = _sim.get_ref()
	var kind := kind_of(unit)
	if kind == Kind.FLYER and unit.flags.get("flew", 0) != sim.turn:
		unit.flags["flew"] = sim.turn
		_fly(sim, unit)
	if kind == Kind.WALKER:
		if not _near(unit):
			unit.flags.erase("at_player")
			MoveRules.run_to_you(sim, unit)
			return
		unit.flags["at_player"] = true
	MoveRules.strike_you(sim, unit)


## To the free cell nearest PLAYER_CELL, past everything in the way.
func _fly(sim: BattleSim, unit: BattleUnit) -> void:
	var best := unit.cell
	var score: Array[int] = [BattleSim.cells_apart(best, BattleSim.PLAYER_CELL), BattleSim._distance_sq(best, BattleSim.PLAYER_CELL)]
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var cell := Vector2i(x, y)
			var other: Array[int] = [BattleSim.cells_apart(cell, BattleSim.PLAYER_CELL), BattleSim._distance_sq(cell, BattleSim.PLAYER_CELL)]
			if other < score and sim.layout.has_cell(cell) and sim.unit_at(cell) == null:
				best = cell
				score = other
	if best == unit.cell:
		return
	var from := unit.cell
	MoveRules.place_unit(sim, unit, best)
	sim._emit("jump", {"unit": unit.id, "from": from, "to": best, "target": sim.commander.id})


## Whom EnemyPlans announces for an enemy that goes_for_you(): You, but the hero a walker hits when its way is closed.
func plan_target(unit: BattleUnit) -> BattleUnit:
	var sim: BattleSim = _sim.get_ref()
	if is_running(unit) and MoveRules.way_closed(sim, unit):
		var hero := MoveRules.hero_in_reach(sim, unit)
		if hero != null:
			return hero
	return sim.commander


## Attacks a running walker has left on You after the run: the turn's ticks played through its one clock.
func hits_after_run(unit: BattleUnit) -> int:
	var sim: BattleSim = _sim.get_ref()
	if MoveRules.way_closed(sim, unit):
		return 0
	var steps := BattleSim.cells_apart(unit.cell, BattleSim.PLAYER_CELL) - REACH
	var interval := MoveRules._attack_interval(sim, unit)
	var step_time := MoveRules.step_time(sim, unit, RUN)
	var cooldown := unit.attack_cooldown
	var hits := 0
	for tick in sim.turn_ticks() - unit.stun_ticks:
		cooldown -= 1
		if cooldown <= BattleSim.COOLDOWN_EPSILON:
			var carry := cooldown if cooldown > -1.0 + BattleSim.COOLDOWN_EPSILON else 0.0
			cooldown = carry + (step_time if steps > 0 else interval)
			if steps > 0:
				steps -= 1
			else:
				hits += 1
	return hits


## Marked, and nothing draws it away from You now.
func goes_for_you(unit: BattleUnit) -> bool:
	var sim: BattleSim = _sim.get_ref()
	if not unit in marked or not unit.is_alive() or unit.flags.has("wake") or not sim.commander.is_alive():
		return false
	if sim.skill_rules.draws(unit):
		return true
	return not _drawn_away(sim, unit) and _melee_hero(unit) == null


## The hero that keeps a marked enemy, or one that hunts You, in melee; null when nothing holds it. Taunts, totems
## and Come at Me go first.
func held_by(unit: BattleUnit) -> BattleUnit:
	var sim: BattleSim = _sim.get_ref()
	if not (unit in marked or _hunts_you(unit)) or sim.skill_rules.draws(unit) or _drawn_away(sim, unit):
		return null
	return _melee_hero(unit)


static func _drawn_away(sim: BattleSim, unit: BattleUnit) -> bool:
	if sim.is_hunter(unit):
		return sim._drawn_to(unit) != null
	return (sim.fusion_rules != null and sim.fusion_rules.taunter(sim, unit) != null) \
		or (sim.totem_rules != null and sim.totem_rules.nearest_taunt(sim, unit) != null)


## The hero next to a walker or flyer that it has as target (first choice) or that has it as target, or picks it
## when the turn runs: so an enemy that is about to be held is never announced as going for You.
func _melee_hero(unit: BattleUnit) -> BattleUnit:
	var sim: BattleSim = _sim.get_ref()
	if unit.team != BattleSim.Team.ENEMY or not unit.is_alive() or unit.flags.has("wake") \
			or not kind_of(unit) in [Kind.WALKER, Kind.FLYER]:
		return null
	var found: BattleUnit = null
	for hero in sim.living(BattleSim.Team.PLAYER):
		if hero.is_totem() or hero.summoned or hero.flags.has("wake") or BattleSim.cells_apart(unit.cell, hero.cell) > 1:
			continue
		if hero == unit.target:
			return hero
		if found == null and MoveRules.next_target(sim, hero) == unit:
			found = hero
	return found


## Around the hits of one effect with several random hits, so they are counted together.
func begin_volley(source: BattleUnit) -> void:
	_volleys[source] = 0


func end_volley(source: BattleUnit) -> void:
	_volleys.erase(source)


## Whom an effect of `source` of this `kind` reaches: You instead of one or some targets, You as well as all
## heroes, You in place of some of random ones. Extra boss skills stay as they are, and Come at Me has already sent everything to You.
func aimed_at(source: BattleUnit, kind: Effect.Target, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	var sim: BattleSim = _sim.get_ref()
	if drawing or not kind in Effect.ENEMY_TARGETS or _boss_skill() or sim.skill_rules.draws(source) or not goes_for_you(source) \
			or (kind_of(source) == Kind.WALKER and not _near(source)):
		return targets
	if kind == Effect.Target.RANDOM_ENEMY:
		return _spread(source, targets)
	if kind != Effect.Target.ALL_ENEMIES:
		return [sim.commander] as Array[BattleUnit]
	var result := targets.duplicate()
	if not sim.commander in result:
		result.append(sim.commander)
	return result


## `targets` as drawn from the heroes; empty when none is left.
func _spread(source: BattleUnit, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	var sim: BattleSim = _sim.get_ref()
	if targets.is_empty():
		return [sim.commander] as Array[BattleUnit]
	var before: int = _volleys.get(source, 0)
	var result := targets.duplicate()
	for i in result.size():
		if (before + i) % VOLLEY_STEP == 0:
			result[i] = sim.commander
	if _volleys.has(source):
		_volleys[source] = before + result.size()
	return result


## Factor on an attack or own skill of `source` that hits You.
func damage_factor(source: BattleUnit) -> float:
	var sim: BattleSim = _sim.get_ref()
	if _boss_skill() or not goes_for_you(source):
		return 1.0
	var list := sim.rules.mark_damage
	return share * (1.0 if list.is_empty() else list[clampi(sim.world - 1, 0, list.size() - 1)])


func _boss_skill() -> bool:
	var sim: BattleSim = _sim.get_ref()
	return sim.boss_skills != null and sim.boss_skills.casting
