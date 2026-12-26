class_name RelicPoints
extends RefCounted
## The flat points of relics: on hits (part of FlatHits), heals, max HP and You's leech (Blood Pact).
## Values of RuleRelicEffect.per_world are already times the world (RelicRules).

const MIN_HP_SHARE := 0.4 ## A penalty on max HP never takes more than the rest.


## Points relics add to one hit. Only asked when the fight has relic rules.
static func hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, element: int, basic: bool, crit: bool) -> float:
	var rules := sim.relic_rules
	var points := source.bonus_of("hit:%d" % element) + target.bonus_of("hurt") + target.bonus_of("hurt:%d" % element)
	if basic:
		points += source.bonus_of("hit_basic")
	if sim.is_reacting():
		points += source.bonus_of("reaction_hit")
	if source.team != BattleSim.Team.PLAYER:
		return points
	points += rules.build_state.get("encore", 0.0)
	if target.get_status(BattleUnit.Status.SLOW) > 0 or target.get_status(BattleUnit.Status.BLIND) > 0:
		points += rules.val_or(&"thin_ice", "damage")
	if StatusRules.is_poisoned(target):
		points += rules.val_or(&"grave_dust", "damage")
	if element == CardData.Element.LIGHT:
		if target.element == CardData.Element.DARK:
			points += rules.val_or(&"stormglass", "shadow")
		if target.mark == CardData.Element.DARK:
			points += rules.val_or(&"verdict", "marked")
		if target.get_status(BattleUnit.Status.BURN) > 0:
			points += rules.val_or(&"superconductor", "dealt")
	if element == CardData.Element.WATER:
		points += rules.elements.rain
	if basic and source.flags.has("flank") and source.attacks_made == 1:
		points += rules.val_or(&"flanking", "first_hit")
	if basic and not crit:
		points -= rules.val_or(&"crit_dice", "cost_normal")
	if not source.is_commander and source.data != null and source.data.unit_class == UnitData.UnitClass.ASSASSIN \
			and target.hp > target.max_hp * 0.7:
		points -= rules.val_or(&"bounty", "cost_healthy")
	if sim.tick < int(source.flags.get("thief_until", 0)) and source.flags.get("thief_foe", "") == target.id:
		points += rules.val_or(&"thief", "dealt")
	if not sim.is_reacting():
		points -= rules.val_or(&"chain", "cost_dealt")
	points -= rules.val_or(&"wild_deck", "cost_dealt")
	return points


## A heal of `amount` with the stat mods "heal_out" (of the healer) and "extra_heal" (of the healed).
## A leech is no heal that is given: it takes no penalty, or the leech relics would cancel themselves.
static func heal(rules: RelicRules, source: BattleUnit, target: BattleUnit, amount: int) -> int:
	if amount <= 0:
		return amount
	var points := target.bonus_of("extra_heal")
	points = maxf(points, 0.0) if rules.leeching else points + source.bonus_of("heal_out")
	return maxi(amount + roundi(points), 0)


## Max HP with the "hp" points of relics.
static func max_hp(unit: BattleUnit) -> int:
	return maxi(maxi(unit.max_hp + roundi(unit.bonus_of("hp")), ceili(unit.max_hp * MIN_HP_SHARE)), 1)


## Relics that heal You with every hit you deal.
static func you_leech(sim: BattleSim) -> void:
	var points := 0
	var from: RelicData = null
	for relic in sim.relics:
		for effect in relic.effects:
			if effect != null and effect.you_leech(sim.world) > 0:
				points += effect.you_leech(sim.world)
				from = relic
	var you := sim.commander
	if points <= 0 or not you.is_alive() or (you.hp >= you.max_hp and not BuildRelics.takes_overheal(sim, you)):
		return
	var reacting := sim._reacting
	sim._reacting = false
	var previous := sim.use_relic(from)
	if sim.relic_rules != null:
		sim.relic_rules.leeching = true
	sim.heal(you, points, you)
	if sim.relic_rules != null:
		sim.relic_rules.leeching = false
	sim.restore_source(previous)
	sim._reacting = reacting
