class_name MarkRules
extends RefCounted
## David in danger: at the start of each turn some enemies are marked and go for You. A marked enemy strikes
## You from where it stands, its harmful skill reaches You as well, and both do more damage (rules.mark_damage).
## Taunts and totems draw it away again; Come at Me wins over them. No rng.
## Of several random hits only every VOLLEY_STEP-th one (1st, 4th, ...) goes to You.

const VOLLEY_STEP := 3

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
	marked.clear()
	while marked.size() < count and not pool.is_empty():
		var best: BattleUnit = pool[0]
		for unit: BattleUnit in pool:
			if _rank(unit) < _rank(best):
				best = unit
		pool.erase(best)
		marked.append(best)
		_times[best] = int(_times.get(best, 0)) + 1


## Asked while `marked` still holds the turn before.
func _may_be_marked(unit: BattleUnit) -> bool:
	var sim: BattleSim = _sim.get_ref()
	if unit.summoned or unit.flags.has(TrickRules.BOMB) or unit.flags.has("wake") or unit.stun_ticks >= sim.turn_ticks():
		return false
	if unit.is_boss and sim.round_turn(sim.turn) % 2 != 0:
		return false
	return _hunts_you(unit) or not unit in marked


func _rank(unit: BattleUnit) -> Array[int]:
	return [0 if unit.is_boss else (1 if _hunts_you(unit) else 2), int(_times.get(unit, 0))]


static func _hunts_you(unit: BattleUnit) -> bool:
	return unit.data != null and unit.data.hunt == UnitData.Hunt.PLAYER


## Marked, and nothing draws it away from You now.
func goes_for_you(unit: BattleUnit) -> bool:
	var sim: BattleSim = _sim.get_ref()
	if not unit in marked or not unit.is_alive() or unit.flags.has("wake") or not sim.commander.is_alive():
		return false
	if sim.skill_rules.draws(unit):
		return true
	if sim.is_hunter(unit):
		return sim._drawn_to(unit) == null
	return (sim.fusion_rules == null or sim.fusion_rules.taunter(sim, unit) == null) \
		and (sim.totem_rules == null or sim.totem_rules.nearest_taunt(sim, unit) == null)


## Around the hits of one effect with several random hits, so they are counted together.
func begin_volley(source: BattleUnit) -> void:
	_volleys[source] = 0


func end_volley(source: BattleUnit) -> void:
	_volleys.erase(source)


## Whom an effect of `source` of this `kind` reaches: You instead of one or some targets, You as well as all
## heroes, You in place of some of random ones. Extra boss skills stay as they are, and Come at Me has already sent everything to You.
func aimed_at(source: BattleUnit, kind: Effect.Target, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	var sim: BattleSim = _sim.get_ref()
	if drawing or not kind in Effect.ENEMY_TARGETS or _boss_skill() or sim.skill_rules.draws(source) or not goes_for_you(source):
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
