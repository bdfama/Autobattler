class_name BlockRules
extends RefCounted
## Block stops skills, never basic attacks: 1 point stops everything one cast does to a unit, all its hits and
## debuffs. What hits outside a cast (an area on the ground, a relic) counts as a skill of one hit.
## Static functions on the state of BattleSim; other scripts call them through it.


## A card, skill or recipe starts to resolve. Give the result to end_skill() when it is done.
static func begin_skill(sim: BattleSim) -> Array:
	var previous := [sim._in_skill, sim._stopped]
	sim._in_skill = true
	sim._stopped = {}
	return previous


static func end_skill(sim: BattleSim, previous: Array) -> void:
	sim._in_skill = previous[0]
	sim._stopped = previous[1]


## Whether Block stops (or already stopped) the skill that resolves now, for `target`.
static func would_block(sim: BattleSim, target: BattleUnit) -> bool:
	return target.block > 0 or sim._stopped.has(target)


## Block stopped the skill that resolves now for `target`.
static func is_stopped(sim: BattleSim, target: BattleUnit) -> bool:
	return sim._stopped.has(target)


## The skill that resolves now is over for `target` (bonds that hold Block for others use this).
static func stop_skill(sim: BattleSim, target: BattleUnit) -> void:
	if sim._in_skill:
		sim._stopped[target] = true


## The skill meets the Block of `target`: the first time one point is used up. True when it is stopped.
static func use_block(sim: BattleSim, target: BattleUnit) -> bool:
	if sim._stopped.has(target):
		return true
	if sim.hero_rules != null:
		var holder := sim.hero_rules.shield_of(sim, target)
		if holder != target:
			holder.block -= 1
			stop_skill(sim, target)
			sim._emit("block", {"target": holder.id, "amount": -1, "block": holder.block})
			BuildRelics.on_blocked(sim, target)
			return true
	if target.block <= 0:
		return false
	target.block -= 1
	stop_skill(sim, target)
	if sim.hero_rules != null:
		sim.hero_rules.on_blocked(sim, sim._caster, target)
	BuildRelics.on_blocked(sim, target)
	return true


## Damage that Block stops of a hit of `total`: all but the pierced part.
static func stopped_part(total: int, pierce: int) -> int:
	return 0 if total <= 0 or pierce >= 100 else total - int(round(total * pierce / 100.0))


## A hit of a skill meets Block. Returns the damage it stopped (damage_preview, bonds and guards use it too).
static func take_block(sim: BattleSim, target: BattleUnit, total: int, pierce: int = 0) -> int:
	return stopped_part(total, pierce) if total > 0 and pierce < 100 and use_block(sim, target) else 0


## Something harmful of a skill of the other side, other than damage: true when Block stops it.
static func debuff_stopped(sim: BattleSim, target: BattleUnit) -> bool:
	if not sim._in_skill or sim._caster == null or sim._caster.team == target.team:
		return false
	if HitRules.untouchable(sim, target, sim._caster):
		return true
	var before := target.block
	var stopped := use_block(sim, target)
	if target.block < before:
		sim._emit("block", {"target": target.id, "amount": -1, "block": target.block})
	return stopped
