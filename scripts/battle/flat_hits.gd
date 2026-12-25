class_name FlatHits
extends RefCounted
## The flat points of the stat mods "hit" / "hit:N" (the hitter, N = element) and "hurt" (the one hit).
## Once per hit, after all factors and before the Mult: BattleSim.deal_damage, DamagePreview, EnemyPlans.


static func add(damage: float, source: BattleUnit, target: BattleUnit, element: int) -> float:
	var points := source.mod_of("hit") + source.mod_of("hit:%d" % element) + target.mod_of("hurt")
	# No damage stays none; a hit that did damage always does at least 1.
	return damage if damage <= 0.0 or points == 0.0 else maxf(damage + points, 1.0)
