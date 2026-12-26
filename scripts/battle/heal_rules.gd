class_name HealRules
extends RefCounted
## Every heal for all heroes also heals You, once and in full; Regen is a heal too. A heal for
## one hero, or for heroes in a zone or near an aim, stays as it is.


## Whether `effect` heals all heroes, so You with them.
static func reaches_you(effect: Effect) -> bool:
	if effect.target != Effect.Target.ALL_ALLIES:
		return false
	return effect is HealEffect or effect is ApplyStatusEffect and (effect as ApplyStatusEffect).status == BattleUnit.Status.REGEN


## How much larger `effect` lands from `source`: an enemy's growing heal or Shield keeps up with its HP.
static func growth(effect: Effect, source: BattleUnit) -> float:
	if not effect.get("grows") or source.team != BattleSim.Team.ENEMY or source.data == null or source.data.max_hp <= 0:
		return 1.0
	return float(source.max_hp) / source.data.max_hp


## `heroes` plus You, for a heal that reaches all heroes.
static func with_you(sim: BattleSim, heroes: Array) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	result.assign(heroes)
	if sim.commander.is_alive() and not result.has(sim.commander):
		result.append(sim.commander)
	return result


## Whether a hero skill of this class heals all heroes (its Heal and its Regen).
static func skill_reaches_you(hero_class: HeroClassData) -> bool:
	return hero_class.support_reach == HeroClassData.Reach.ALL_ALLIES


## " and David", for texts.
static func and_you() -> String:
	var who := PlayerClassData.you_name()
	return " and " + ("you" if who == "You" else who)
