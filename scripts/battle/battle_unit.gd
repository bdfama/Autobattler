class_name BattleUnit
extends RefCounted
## Runtime state of one unit in a BattleSim: a hero, an enemy, or the player (commander).

const MIN_HITS := 0.5
const MAX_HITS := 10.0

## Numbers are stored in data, so they never change.
enum Status {
	BURN = 0, ## When the turn ends: lose BURN_POWER HP per point, then all of it is gone.
	POISON = 1, ## Gains no HP from anything, for this many turns (at most GameRules.max_poison).
	REGEN = 2, ## When the turn ends: heal REGEN_POWER HP per point, then -1 point.
	STRENGTH = 3, ## Points of Strength (+1 damage per hit, FlatHits). Lasts the whole fight.
	WEAK = 4, ## Deal 35% less damage. -1 when a turn ends.
	THORNS = 5, ## When hit, deal THORNS_POWER damage per point back to the attacker.
	SILENCE = 6, ## The skill bar gets no progress. -1 when a turn ends.
	STUN = 8, ## Cannot move, attack or gain skill charge. Timed in ticks (stun_ticks); shown as turns left, rounded up.
	SHOCK = 10, ## Takes rules.shock_factor damage. -1 when a turn ends.
	RAGE = 11, ## +RAGE_HITS attacks per turn and +RAGE_STRENGTH Strength; its SKILL can't be cast. -1 when a turn ends.
	SLOW = 12, ## -SLOW_HITS attacks per turn (a boss: -SLOW_BOSS_HITS). -1 when a turn ends.
	BLIND = 13, ## BLIND_MISS of its attacks miss. -1 when a turn ends.
}

## HP or damage of one point of Burn, Regen and Thorns.
const BURN_POWER := 3
## Doubling Burn never takes it above this; other Burn has no cap. Firestorm goes off here too.
const BURN_DOUBLE_CAP := 50
const REGEN_POWER := 2
const THORNS_POWER := 1
const RAGE_HITS := 3.0
const RAGE_STRENGTH := 1
const SLOW_HITS := 2.0
const SLOW_BOSS_HITS := 1.0
const BLIND_MISS := 0.5
const STATUS_NAMES := {
	Status.BURN: "Burn",
	Status.POISON: "Poison",
	Status.REGEN: "Regen",
	Status.STRENGTH: "Strength",
	Status.WEAK: "Weak",
	Status.THORNS: "Thorns",
	Status.SILENCE: "Silence",
	Status.STUN: "Stun",
	Status.SHOCK: "Shock",
	Status.RAGE: "Rage",
	Status.SLOW: "Slow",
	Status.BLIND: "Blind",
}

var id: String
var team: int = 0 ## BattleSim.Team
var data: UnitData
var card: CardInstance ## Hero card (heroes only).
var is_commander: bool = false
## A helper on the board that is not a hero (FusionRules mushrooms): no relic, perk or tile rules,
## not in living(), only enemies can target it.
var summoned: bool = false
## A hero that is not on the board and only gives its skill cards on a timer (BattleSim.use_companions).
## Not in BattleSim.units; nothing can hit, heal or change it.
var companion: bool = false
var display_name: String
var element: CardData.Element = CardData.Element.NEUTRAL
var level: int = 1
var cell: Vector2i = Vector2i(-1, -1)
## BoardLayout.Spot last reported for this unit, -1 = none.
var spot: int = -1

var max_hp: int = 1
var hp: int = 1
var block: int = 0
var shield: int = 0 ## Takes damage of normal attacks until your next turn (ShieldRules).
var attack: int = 0
## Ticks between basic attacks; a fraction, so a turn holds a whole number of hits.
var attack_ticks: float = 10.0 ## Interval of the base hits, without any bonus.
var bonus_hits: float = 0.0 ## Attacks per turn from gear and perks.
var turn_ticks: float = 50.0 ## Ticks of one turn.
var move_ticks: int = 5
var attack_range: int = 1
var on_hit_effects: Array[Effect] = []
var crit_chance: int = 0 ## Percent.
## Every hit deals 1 more damage per point (may be below 0), on top of the Strength status.
var strength: int = 0
## Block the unit brings to the fight; only the whole part counts.
var start_block: float = 0.0
## MAGIC and DEFENSE: what CARDs and SKILLs are calculated from; for the older hero skills
## inputs of the skill power (HeroClassData.skill_power).
var skill_magic: int = 0
var skill_armor: int = 0
## A hero with its own CARDs and SKILLs (HeroMoveData): DEFENSE and CRIT count for everything it does.
var kit: bool = false
## Rules of worn items: CardData.gear_rule -> level (HeroRules).
var gear_rules: Dictionary = {}
var gear_amounts: Dictionary = {} ## Gear rule -> its number for this hero (GearStats).
var item_on_hit: Array[Dictionary] = [] ## {"effect": Effect, "level": int, "element": int}
var statuses: Dictionary = {} ## Status -> stacks
## Skill charge, filled at the end of each turn (BattleSim.charge_turns turns of 100 points);
## a full bar casts the ability or becomes a skill card.
var mana: int = 0
var max_mana: int = 0 ## 0 = no ability.
var charge_factor: float = 1.0 ## Of the bar's size (relics).
var charge_rate: float = 1.0 ## Of the charge per turn (relics).
var charge_carry: int = 0 ## Charge above a full bar, the start of the next one.
## What the damage of its skills is multiplied by (enemies: GameRules.enemy_skill_start / _end).
var skill_factor: float = 1.0
## Random targets of its next skill, drawn when the planning starts so that the player sees them (EnemyPlans).
var skill_aims: Array[BattleUnit] = []
var ability_name: String = ""
var ability_effects: Array[Effect] = []
## A unit with two skills: the one after the next. A cast swaps them, so ability_* is always the next one.
var other_ability_name: String = ""
var other_ability_effects: Array[Effect] = []
## Statuses its own gear and perks give; a strip of buffs (StatusRules.strip) leaves them.
var own_statuses: Dictionary = {}
## Equipped skills and fused combos, cast with the ability:
## [{"name": String, "effects": Array[Effect], "level": int, "element": int, "fx": String}]
var skill_casts: Array[Dictionary] = []

## Hit-count passives: [{"every": int, "damage": int, "stun_ticks": int, "element": int, "count": int}]
var nth_attacks: Array[Dictionary] = []
var stun_ticks: int = 0
var stun_immune_ticks: int = 0 ## After a stun, so a unit is never locked for good.
var is_boss: bool = false ## Takes half stun duration.
## PassiveData ids: the fixed ones of its data and those given for this fight (UnitPassives).
var passives: Array[StringName] = []
var is_elite: bool = false ## An Elite of a composed Eternal fight (EncounterSlot.elite).
## Fight totals. damage/taken = HP + block removed (no overkill; damage and kills count
## the other team only), blocked = damage that Block stopped, shield = Block points given.
var stats: Dictionary = {"damage": 0, "taken": 0, "healing": 0, "blocked": 0, "shield": 0, "kills": 0, "by_type": {}}
## Status -> id of the unit that applied it last (ids, so units hold no reference cycles).
var status_sources: Dictionary = {}
## Status -> FightSources source that applied it last, for BattleSim.source_stats().
var status_rows: Dictionary = {}
## Equipped skills, as {"id": StringName, "name": String}: each gets a source_stats() row.
var skill_sources: Array[Dictionary] = []
## Level-up perks with a fight rule: PerkData.rule -> perk name (PerkRules).
var perk_rules: Dictionary = {}

## Element mark left by player-side damage: a CardData.Element value, 0 (NEUTRAL) = none.
var mark: int = 0
var mark_ready_tick: int = 0 ## No new mark before this tick (after a reaction).
var mark_bonus: int = 0 ## Extra damage of the reaction of the current mark (damage spells).
## Timed stat changes of StatModEffect, kept apart from relic bonuses so both add up:
## [{"key": String, "card": String, "stats": Dictionary, "until": int (tick), "ticks": int, "when": int, "renew": bool}]
var mods: Array[Dictionary] = []
var mod: Dictionary = {} ## Totals of the mods working now.
var mod_applied: Dictionary = {} ## What of them is already in the fields above.
## Level 4 debuff spell that moves on when this unit dies: {"card": String, "statuses": Array}
var spread: Dictionary = {}
## Hybrid heroes: the merged-in hero's on-hit effects and ability.
var part_on_hit: Array[Dictionary] = [] ## {"effect": Effect, "level": int, "element": int}
var part_ability: Dictionary = {} ## {"name": String, "effects": Array[Effect], "level": int, "element": int}

## Class heroes: skills cast one after the other, one per full mana bar:
## [{"unit": UnitData, "index": int, "level": int, "power": float}] (power 0 = live from stats).
var hero_skills: Array[Dictionary] = []
var next_skill: int = 0
var base_power: float = 0.0 ## Own skill power when the fight started, to scale the part's.
var part_power: float = 0.0 ## Skill power of the merged-in hero.
var merge_bonus: float = 0.0
## Not used any more (skills charge per turn); read by fight_cards.gd until the UI is updated.
var hp_regen: float = 0.0 ## Percent of max HP healed when a turn ends.
## Timed stat changes: [{"stat": HeroSkill.Buff, "amount": int, "until": int (tick)}]
var buffs: Array[Dictionary] = []
## A merged hero and the element of its other half.
var merged: bool = false
var part_element: int = 0
## Kept by RelicRules: percentages and points per stat, what of it is already in the fields
## above, and loose facts about this unit ("wake": tick until which nothing can touch it).
var bonus: Dictionary = {}
var bonus_applied: Dictionary = {}
var flags: Dictionary = {}
var attacks_made: int = 0 ## Basic attacks this fight.
var was_below_half: bool = false ## "First time below half HP" relics are used up.
var attack_cooldown: float = 0.0
var move_cooldown: int = 0
var target: BattleUnit


## The other skill is the next one now.
func swap_abilities() -> void:
	if other_ability_effects.is_empty():
		return
	var name := ability_name
	var effects := ability_effects
	ability_name = other_ability_name
	ability_effects = other_ability_effects
	other_ability_name = name
	other_ability_effects = effects


func is_totem() -> bool:
	return data != null and data.totem


func is_merged() -> bool:
	return merged


## The element it is hit as and counts as. A merged hero is neutral; its skills keep `element`.
func defense_element() -> int:
	return CardData.Element.NEUTRAL if merged else int(element)


## Element of a hit: `current` is that of the card or skill resolving (-1 = none). Basic attacks
## of a merged hero are neutral.
func element_of_hit(current: int, basic: bool) -> int:
	if basic and merged:
		return CardData.Element.NEUTRAL
	return current if current >= 0 else int(element)


func bonus_of(stat: String) -> float:
	return bonus.get(stat, 0.0)


func mod_of(stat: String) -> float:
	return mod.get(stat, 0.0)


## Ticks between basic attacks. `extra` is attacks per turn from where the unit stands.
func attack_interval_ticks(extra: float = 0.0) -> float:
	return maxf(turn_ticks / hits_per_turn(extra), 1.0)


## Basic attacks in one turn: base hits plus every bonus; a fraction carries over to the next one.
## The one place where attack speed is added up.
func hits_per_turn(extra: float = 0.0) -> float:
	var hits := turn_ticks / attack_ticks + bonus_hits + bonus_of("speed") + mod_of("speed") + extra
	if get_status(Status.RAGE) > 0:
		hits += RAGE_HITS
	if get_status(Status.SLOW) > 0:
		hits -= SLOW_BOSS_HITS if is_boss else SLOW_HITS
	return clampf(hits, MIN_HITS, MAX_HITS)


func is_alive() -> bool:
	return hp > 0


func get_status(status: Status) -> int:
	return statuses.get(status, 0)


func change_status(status: Status, amount: int) -> void:
	var value: int = get_status(status) + amount
	if value <= 0:
		statuses.erase(status)
	else:
		statuses[status] = value


## All Strength right now, in points.
func strength_total() -> int:
	return strength + get_status(Status.STRENGTH) + (RAGE_STRENGTH if get_status(Status.RAGE) > 0 else 0)



## Adds (or with a negative amount removes) one of the timed HeroSkill.Buff stats.
func change_stat(stat: HeroSkill.Buff, amount: int) -> void:
	match stat:
		HeroSkill.Buff.STRENGTH:
			strength += amount
		HeroSkill.Buff.CRIT:
			crit_chance += amount
		HeroSkill.Buff.THORNS:
			change_status(Status.THORNS, amount)


## Power of the own or merged-in skills, including what the other half adds (capped).
func total_skill_power(rules: GameRules, of_part: bool = false) -> float:
	var power := skill_power(of_part)
	if part_power <= 0.0:
		return power
	var total := (power + skill_power(not of_part) * rules.merge_power_share) * (1.0 + merge_bonus)
	return minf(total, power * rules.merge_power_cap)


## The merged-in and own skill power right now.
func skill_power(of_part: bool) -> float:
	var own := data.hero_class.skill_power(attack, mini(crit_chance, 75), skill_magic, skill_armor, max_hp, level) if data.hero_class != null else 0.0
	if part_power <= 0.0:
		return own
	var growth := own / base_power if base_power > 0.0 else 1.0
	return part_power * growth if of_part else own


func status_text() -> String:
	var parts: PackedStringArray = []
	for s in statuses:
		parts.append("%s %d" % [STATUS_NAMES[s], statuses[s]])
	return "  ".join(parts)
