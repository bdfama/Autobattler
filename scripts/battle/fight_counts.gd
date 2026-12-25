class_name FightCounts
extends RefCounted
## What happened in a fight so far, for cards that grow with a build (CountDamageEffect,
## KillBonusEffect). One per BattleSim, as `sim.counts`. No rng.

enum Kind {
	HERO_ATTACKS, ## Basic attacks of your heroes this fight.
	CARDS, ## Cards played this turn before this one, own skills too.
	DEATHS, ## Units of both sides that died this fight.
	YOU_LOST, ## HP You lost this fight.
	HEALED, ## HP your side healed this fight.
	BLOCK, ## Block on your side now.
	THORNS, ## Thorns on your side now.
	BURN, ## Burn on the target now.
	HEROES, ## Your heroes and totems that stand now.
	EMPTY, ## Heroes you have fewer than FULL_TEAM.
	MULT, ## The Mult now, without the extra of a Detonate.
}

const FULL_TEAM := 4

## Text behind "for each" / "for every N"; one and more.
const WORDS := {
	Kind.HERO_ATTACKS: ["attack of your heroes this fight", "attacks of your heroes this fight"],
	Kind.CARDS: ["other card played this turn", "other cards played this turn"],
	Kind.DEATHS: ["unit that died this fight", "units that died this fight"],
	Kind.YOU_LOST: ["HP You lost this fight", "HP You lost this fight"],
	Kind.HEALED: ["HP healed this fight", "HP healed this fight"],
	Kind.BLOCK: ["Block on your side", "Block on your side"],
	Kind.THORNS: ["Thorns on your side", "Thorns on your side"],
	Kind.BURN: ["Burn on the target", "Burn on the target"],
	Kind.HEROES: ["hero and totem you have", "heroes and totems you have"],
	Kind.EMPTY: ["hero you have fewer than 4", "heroes you have fewer than 4"],
	Kind.MULT: ["point of Mult", "points of Mult"],
}

var deaths: int = 0
var enemy_deaths: int = 0
## In points, like all HP in a fight.
var you_lost: int = 0
var cards_this_turn: int = 0


func on_died(unit: BattleUnit) -> void:
	deaths += 1
	if unit.team == BattleSim.Team.ENEMY:
		enemy_deaths += 1


## `target` is only used by the kinds that look at it.
func of(kind: Kind, sim: BattleSim, target: BattleUnit) -> float:
	match kind:
		Kind.CARDS:
			return cards_this_turn
		Kind.DEATHS:
			return deaths
		Kind.YOU_LOST:
			return PlayerHp.to_hp(you_lost)
		Kind.HERO_ATTACKS:
			return _sum(_heroes(sim, false), func(u: BattleUnit) -> int: return u.attacks_made)
		Kind.HEALED:
			return _sum(_heroes(sim, false) + sim.companions + [sim.commander], func(u: BattleUnit) -> int: return u.stats["healing"])
		Kind.BLOCK:
			return _sum(_heroes(sim, true) + [sim.commander], func(u: BattleUnit) -> int: return u.block)
		Kind.THORNS:
			return _sum(_heroes(sim, true) + [sim.commander],
				func(u: BattleUnit) -> int: return u.get_status(BattleUnit.Status.THORNS))
		Kind.BURN:
			return target.get_status(BattleUnit.Status.BURN) if target != null else 0
		Kind.HEROES:
			return _heroes(sim, true).size()
		Kind.EMPTY:
			return maxi(FULL_TEAM - _heroes(sim, true).size(), 0)
		Kind.MULT:
			return sim.mult.value()
	return 0.0


func _heroes(sim: BattleSim, only_living: bool) -> Array:
	return sim.units.filter(func(u: BattleUnit) -> bool:
		return u.team == BattleSim.Team.PLAYER and not u.summoned and (u.is_alive() or not only_living))


func _sum(units: Array, amount: Callable) -> int:
	return units.reduce(func(total: int, u: BattleUnit) -> int: return total + int(amount.call(u)), 0)
