class_name FlatHits
extends RefCounted
## The flat points of a hit and of a heal. Hits: Strength (BattleUnit.strength_total, may be negative), the stat
## mods "hit" / "hit:N" (the hitter, N = element) and "hurt" (the one hit), the points of relics (RelicPoints),
## reaction points, Rising Tide, Lone Hunter, Golden Edge and Ember Shell. Once per hit,
## after all factors and before the Mult: BattleSim.deal_damage, DamagePreview, EnemyPlans.

## Stat mods of a card that grow with the world like Shield does (BattleSim.card_power).
const GROWS: Array[String] = ["hurt", "hit", "reaction_hit", "strength"]


static func add(sim: BattleSim, damage: float, source: BattleUnit, target: BattleUnit, element: int,
		basic: bool = false, crit: bool = false) -> float:
	var points := source.strength_total() + source.mod_of("hit") + source.mod_of("hit:%d" % element) + target.mod_of("hurt")
	if sim._reacting:
		points += sim._reaction_damage
	else:
		points += MoneyRules.edge_points(sim, source)
		if source.kit and sim.hero_rules != null:
			points += sim.hero_rules.lone_points(sim, source)
	if sim.fusion_rules != null:
		points -= sim.fusion_rules.hurt_points(target)
		if basic:
			points += sim.fusion_rules.line_points(sim, source, target)
	if sim.relic_rules != null:
		points += RelicPoints.hit(sim, source, target, element, basic, crit)
	points += _card_points(sim, source)
	# No damage stays none; a hit that did damage always does at least 1.
	return damage if damage <= 0.0 or points == 0.0 else maxf(damage + points, 1.0)


## Rising Tide on the hits of the card that resolves now ("tide", set when the card was played).
static func _card_points(sim: BattleSim, source: BattleUnit) -> int:
	if sim._spell.is_empty() or sim._reacting or sim._no_marks or source.team != BattleSim.Team.PLAYER \
			or not (source.is_commander or source == sim._spell.get("hero")):
		return 0
	return sim._spell.get("tide", 0)


## Multiplies the card amounts of GROWS by the world's card power.
static func grow(stats: Dictionary, card_power: float) -> Dictionary:
	for stat: String in stats:
		if stat.get_slice(":", 0) in GROWS:
			stats[stat] = roundf(stats[stat] * card_power)
	return stats


## What of a heal arrives: the stat mods "extra_heal" (HP) and "no_heal".
static func healed(target: BattleUnit, amount: int) -> int:
	if target.mod_of("no_heal") > 0.0:
		return 0
	return maxi(amount + int(target.mod_of("extra_heal")), 0) if amount > 0 else amount
