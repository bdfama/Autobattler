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
	FIGHTERS, ## Your heroes that stand now, totems not counted.
	OPEN_PLACES, ## Hero places on the board nobody was put on.
	SPIRITS, ## Your Spirits that live now.
	TOP_STRENGTH, ## Strength of your strongest living hero.
	CRITS_LAST_TURN, ## Crits of your side from the start of the last turn until this one.
	SKILLS_TURN, ## SKILL cards played this turn.
	SLOWED_FOES, ## Living enemies that are Slowed.
}

const FULL_TEAM := 4

## Text behind "for each" / "for every N"; one and more.
const WORDS := {
	Kind.HERO_ATTACKS: ["attack of your heroes this fight", "attacks of your heroes this fight"],
	Kind.CARDS: ["other card played this turn", "other cards played this turn"],
	Kind.DEATHS: ["unit that died this fight", "units that died this fight"],
	Kind.YOU_LOST: ["HP {you} lost this fight", "HP {you} lost this fight"], # {you} is the figure, see PlayerClassData.fill_you()
	Kind.HEALED: ["HP healed this fight", "HP healed this fight"],
	Kind.BLOCK: ["Block on your side", "Block on your side"],
	Kind.THORNS: ["Thorns on your side", "Thorns on your side"],
	Kind.BURN: ["Burn on the target", "Burn on the target"],
	Kind.HEROES: ["hero and totem you have", "heroes and totems you have"],
	Kind.EMPTY: ["hero you have fewer than 4", "heroes you have fewer than 4"],
	Kind.MULT: ["point of Mult", "points of Mult"],
	Kind.FIGHTERS: ["hero you have", "heroes you have"],
	Kind.OPEN_PLACES: ["empty hero place", "empty hero places"],
	Kind.SPIRITS: ["Spirit you have", "Spirits you have"],
	Kind.TOP_STRENGTH: ["Strength on your strongest hero", "Strength on your strongest hero"],
	Kind.CRITS_LAST_TURN: ["Crit last turn", "Crits last turn"],
	Kind.SKILLS_TURN: ["SKILL used this turn", "SKILLs used this turn"],
	Kind.SLOWED_FOES: ["Slowed enemy", "Slowed enemies"],
}

var deaths: int = 0
var enemy_deaths: int = 0
## Enemies that Dark damage finished off, or that died Poisoned (Soul Rush).
var dark_kills: int = 0
## Unit id -> element of the last damage it took.
var last_element: Dictionary = {}
## In points, like all HP in a fight.
var you_lost: int = 0
var cards_this_turn: int = 0
## Haunted Grove: the turn it works in, with the level and the fight stats source of its card.
var grove_turn: int = -1
var grove_level: int = 0
var grove_source: Dictionary = {}
var skills_this_turn: int = 0
var crits_last_turn: int = 0
## `crits` when the running turn started.
var _crits_at_start: int = 0
## Unit id -> turn its SKILL was played in (SkillCards).
var skill_turn: Dictionary = {}
## Items Sticky Fingers stole; the run hands them out after a won fight.
var stolen_items: int = 0
## Totals of your side for the unlock goals (totals()), damage in points.
var damage: int = 0
var attacks: int = 0
var magic_damage: int = 0
var crits: int = 0
var burn_damage: int = 0
var thorns_damage: int = 0
var detonate_kills: int = 0


## The next turn starts: what counts per turn moves on.
func on_turn_start() -> void:
	crits_last_turn = crits - _crits_at_start
	_crits_at_start = crits
	skills_this_turn = 0


## `any_dark`: Prism Night, every death counts as one by Dark.
func on_died(unit: BattleUnit, detonating: bool = false, any_dark: bool = false) -> void:
	deaths += 1
	if unit.team == BattleSim.Team.ENEMY:
		enemy_deaths += 1
		if any_dark or last_element.get(unit.id, -1) == CardData.Element.DARK or StatusRules.is_poisoned(unit):
			dark_kills += 1
		if detonating:
			detonate_kills += 1


## A hit of deal_damage(); `amount` includes what Block and Shield stopped.
func on_hit(source: BattleUnit, target: BattleUnit, amount: int, magic: bool, crit: bool) -> void:
	if source.team != BattleSim.Team.PLAYER or target.team != BattleSim.Team.ENEMY:
		return
	if magic:
		magic_damage += amount
	if crit:
		crits += 1


## HP loss of lose_hp(); without a source it is yours, like in the damage monitor.
func on_loss(source: BattleUnit, target: BattleUnit, removed: int, cause: String) -> void:
	if target.team != BattleSim.Team.ENEMY or (source != null and source.team != BattleSim.Team.PLAYER):
		return
	match cause:
		"Burn":
			burn_damage += removed
		"Thorns", "Thorn Armor":
			thorns_damage += removed


## The totals of BattleSim.unlock_facts(). "taken" and "stopped" count your heroes and You.
func totals(sim: BattleSim) -> Dictionary:
	var own: Array = _heroes(sim, false) + [sim.commander]
	return {"damage": damage, "attacks": attacks, "magic_damage": magic_damage, "crits": crits,
		"burn_damage": burn_damage, "thorns_damage": thorns_damage,
		"detonate_kills": detonate_kills,
		"taken": _sum(own, func(u: BattleUnit) -> int: return u.stats["taken"]),
		"stopped": _sum(own, func(u: BattleUnit) -> int: return u.stats["blocked"]),
		"healing": _sum(own + sim.companions, func(u: BattleUnit) -> int: return u.stats["healing"])}


## Cards played this turn without the skill card of `unit` itself.
func other_cards(sim: BattleSim, unit: BattleUnit) -> int:
	return cards_this_turn - (1 if skill_turn.get(unit.id, -1) == sim.turn else 0)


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
		Kind.FIGHTERS:
			return _heroes(sim, true).filter(func(u: BattleUnit) -> bool: return not u.is_totem()).size()
		Kind.OPEN_PLACES:
			var placed := _heroes(sim, false).filter(func(u: BattleUnit) -> bool: return not u.is_totem()).size()
			return maxi(sim.rules.slots_after(sim.world - 1) - placed, 0)
		Kind.SPIRITS:
			var core := sim.wisp_cards.summons(sim)
			return core.moves.spirit_count() if core != null else 0
		Kind.TOP_STRENGTH:
			return _heroes(sim, true).reduce(func(best: int, u: BattleUnit) -> int: return maxi(best, u.strength_total()), 0)
		Kind.CRITS_LAST_TURN:
			return crits_last_turn
		Kind.SKILLS_TURN:
			return skills_this_turn
		Kind.SLOWED_FOES:
			return sim.living(BattleSim.Team.ENEMY).filter(
				func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.SLOW) > 0).size()
	return 0.0


func _heroes(sim: BattleSim, only_living: bool) -> Array:
	return sim.units.filter(func(u: BattleUnit) -> bool:
		return u.team == BattleSim.Team.PLAYER and not u.summoned and (u.is_alive() or not only_living))


func _sum(units: Array, amount: Callable) -> int:
	return units.reduce(func(total: int, u: BattleUnit) -> int: return total + int(amount.call(u)), 0)
