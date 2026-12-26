class_name SpiritRules
extends RefCounted
## How many Spirits fit, and what a skill of a boss does to them: one that hits all your heroes or a
## whole row reaches Spirits too, and random hits can land on one. An ordinary Spirit dies of any hit,
## an Elder Spirit or a returned enemy takes it like a hero. No rng, no state.

## Ordinary Spirits at once, and how many more each Spirit relic allows.
const BASE := 3
const PER_RELIC := 2
const RELICS: Array[StringName] = [&"spirit_bell", &"restless_soil", &"last_whisper"]
## Spirits and returned enemies together.
const MOST := 8
## Unit flag: a unit that came back (Spirit Kin, Army of the Fallen); it does not count for limit().
const RETURNED := "returned"


static func limit(sim: BattleSim) -> int:
	var most := BASE
	if sim.relic_rules != null:
		for id in RELICS:
			if sim.relic_rules.has(id):
				most += PER_RELIC
	return mini(most, MOST)


## `spirits`: HeroMoves entries of the living ones. Those one of which has to fade before one more
## comes; empty when there is room.
static func crowd(sim: BattleSim, spirits: Array[Dictionary], returned: bool) -> Array[Dictionary]:
	if not returned:
		var counted := spirits.filter(func(s: Dictionary) -> bool: return not s["unit"].flags.has(RETURNED))
		if counted.size() >= limit(sim):
			return counted
	return spirits if spirits.size() >= MOST else ([] as Array[Dictionary])


static func is_boss(sim: BattleSim, unit: BattleUnit) -> bool:
	return (sim.boss_rules != null and sim.boss_rules.boss == unit) \
		or (sim.boss_skills != null and sim.boss_skills.boss == unit)


## The Spirits an area skill of `boss` reaches now: none when it was drawn to You or is mirrored.
static func reached(sim: BattleSim, boss: BattleUnit) -> Array[BattleUnit]:
	var spirits: Array[BattleUnit] = []
	if not sim.skill_rules.draws(boss) and not sim.skill_rules.stops_skill():
		spirits.assign(sim.units.filter(func(u: BattleUnit) -> bool: return u.is_alive() and u.flags.has(HeroMoves.SPIRIT)))
	return spirits


## The `foes` an effect of the boss can pick: no Spirits for one that hits all while it is mirrored.
static func pickable(sim: BattleSim, source: BattleUnit, target: Effect.Target, foes: Array[BattleUnit]) -> Array[BattleUnit]:
	if target != Effect.Target.ALL_ENEMIES or not is_boss(sim, source) or not sim.skill_rules.stops_skill():
		return foes
	return foes.filter(func(u: BattleUnit) -> bool: return not u.flags.has(HeroMoves.SPIRIT))


## A hit of a skill on a Spirit. True when a boss deals it, which is then done here.
static func boss_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float) -> bool:
	if not target.flags.has(HeroMoves.SPIRIT) or not sim._in_skill or sim._caster != source or not is_boss(sim, source):
		return false
	var summons := sim.wisp_cards.summons(sim)
	if target.flags.has(HeroMoves.DRAWS_ALL) or target.flags.has(RETURNED):
		summons.hurt_summon(sim, source, target, EnemyPlans.hit(sim, source, target, amount, false))
	else:
		var own_skill := sim.boss_skills != null and sim.boss_skills.casting
		summons.hurt_summon(sim, source, target, target.hp, sim.boss_skills.casting_name if own_skill else source.ability_name)
	return true
