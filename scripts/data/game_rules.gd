class_name GameRules
extends Resource
## All tunable numbers of a run in one place: data/rules.tres.

## Seconds one turn of a fight runs after End turn.
const TURN_SECONDS := 5.0
## Charge a unit's skill bar gets at the end of a turn; a bar holds charge_turns times this.
const CHARGE_PER_TURN := 100
## Charge per point of the old mana numbers in data: a full bar of about 50 is worth one turn.
const CHARGE_PER_MANA := 2
## Worlds of the longest run; cards and enemies go up to this `min_act`.
const MAX_WORLDS := 3
## In a shorter run the content of the missing worlds joins from this floor of the last world.
const LATE_CONTENT_FLOOR := 6

@export_group("Player")
@export var energy_per_round: int = 3
## During a fight you get +1 energy every this many seconds. 0 = off: energy comes with a new hand.
@export var energy_regen_seconds: int = 0
@export var max_energy: int = 10

@export_group("Cards")
@export var max_spell_copies: int = 3
@export var base_hand_size: int = 5
## You never hold more cards than this; extra draws stay in the deck.
@export var max_hand_size: int = 8

## Heroes on the board at most, per world (act); the last one holds for all later worlds.
@export var hero_places: Array[int] = [3, 4, 5, 5, 5, 5, 6]
## From this floor of the last world on, one more hero may stand on the board: a run of two worlds
## still ends with 5. 0 = never.
@export var last_world_place_floor: int = 6
## Level of a hero you pick or recruit, per world: a level 1 hero does nothing against world 2.
@export var hero_join_levels: Array[int] = [1, 2, 2]
## Heroes you can own in a run.
@export var roster_size: int = 7
## Every this many places of a world (fights, shops, anything) you pick a hero from your deck.
@export var hero_pick_places: int = 3
## Rewards shown after a win; you take one of them.
@export var reward_options: int = 4
## Elites show more rewards and let you take more of them (on top of the relic).
@export var elite_reward_options: int = 5
@export var elite_reward_picks: int = 2

@export_group("Levels")
@export var max_level: int = 4
## HP and attack multiplier per level (index 0 = level 1).
@export var level_multipliers: Array[float] = [1.0, 1.6, 2.4, 3.4]
## Extra damage for heroes standing in their preferred zone (0.2 = +20%).
@export var zone_bonus: float = 0.2

@export_group("Map")
## Floors per act before the boss floors (the last of these is the boss floor in act 1).
@export var map_floors: int = 10
## Enemy HP and attack grow by this much per floor (0.08 = +8%).
@export var enemy_scaling_per_floor: float = 0.08
## Extra enemy HP and attack per act (3.0 = +300% in act 2, +600% in act 3...).
## Keeps acts 2 and 3 up with levelled heroes; keep it above 9 floors of per-floor scaling.
@export var enemy_scaling_per_act: float = 3.5
## Eternal acts multiply enemy stats again by this, per Eternal act (1.25 = +25% each).
@export var eternal_scaling: float = 1.25
## Extra enemies per act after act 1 in normal and elite fights.
@export var reinforcements_per_act: int = 1
## Totems that fall come back at this fraction of HP missing (0.5 = half HP). Heroes die for good.
@export var fallen_wound: float = 0.5
## Well: heal all heroes and the player for gold.
@export var well_heal_price: int = 40
@export var well_heal_percent: int = 50
## Well: a blessing (temporary buff) for gold, lasting this many fights.
@export var well_blessing_price: int = 60
@export var well_blessing_fights: int = 3
## Worlds in a run; after the boss of the last one the run is won and goes on as Eternal.
## 2 since Davy found 3 too long (2026-12-24). 3 brings back the third world; its numbers in the
## per-world lists are then due for a new balance round.
@export_range(1, MAX_WORLDS) var worlds_per_run: int = 2
## Boss fights at the end of each world.
@export var bosses_per_act: Array[int] = [1, 2, 3]
## Boss fights per Eternal act (endless, scaling keeps growing).
@export var eternal_bosses: int = 3
@export var act_names: Array[String] = ["The Verdant Vale", "The Ashen Wastes", "The Shadow Spire"]
## Gems for clearing all acts (on top of the per-floor gems).
@export var victory_gems: int = 25

@export_group("Battle")
## Tempo: every unit's attack interval is multiplied by this (both sides; higher = slower fights).
@export var attack_tempo: float = 2.2
## Same for the time per step when walking.
@export var move_tempo: float = 1.4
## Walking shares the clock of the attacks: one step costs one attack, but never more than a turn
## divided by this, so slow units still arrive.
@export var min_steps_per_turn: float = 2.0
## Enemy HP multiplier per encounter kind, on top of the floor/act scaling (longer fights).
@export var enemy_hp_factor: float = 3.2
@export var elite_hp_factor: float = 2.7
@export var boss_hp_factor: float = 1.8
## Enemy attack multiplier per encounter kind, on top of the floor/act scaling.
## Below 1 keeps long fights survivable.
@export var enemy_attack_factor: float = 0.55
@export var elite_attack_factor: float = 0.6
@export var boss_attack_factor: float = 0.55
## Enemy attack factor per world (the last one holds in Eternal), on top of the scaling per floor and act.
@export var enemy_attack_per_act: Array[float] = []
## Enemy attack also grows by this part per floor of a world, so a world starts gently and ends dangerous.
@export var enemy_attack_per_floor: float = 0.0
## A fight goes in turns: the player plays while the clock stands still, then it runs this long.
@export var turn_seconds: float = TURN_SECONDS
## An enemy ability (UnitData.ability_mana) from this much on is heavy: 2 turns instead of 1.
@export var heavy_ability_mana: int = 60
## Enemy abilities add at most this many curse cards to your deck per fight
## (long fights would otherwise fill it, since curses stay).
@export var max_curses_per_fight: int = 2
## Turns the elite leader needs before it curses you.
@export var elite_curse_turns: int = 4
## Damage factor of a critical hit.
@export var crit_multiplier: float = 1.5
## Enemies hitting you directly deal this part of their attack (0.25 = 25%).
@export var player_damage_factor: float = 0.25
## The same when you start the fight without heroes.
@export var solo_damage_factor: float = 0.3
## Long fights speed up: after this many seconds every hit of both sides grows by
## `fury_per_second` each second (0.04 = +4%).
@export var fury_seconds: int = 45
@export var fury_per_second: float = 0.04
## Overtime: from this turn on the player loses HP at the end of every turn, so a slow (tank) team
## pays for it. In percent of max HP: `overtime_loss` the first time and that much more every turn.
@export var overtime_turn: int = 6
@export var boss_overtime_turn: int = 8
@export var overtime_loss: float = 3.0
## The fight is lost when this turn ends and an enemy still stands.
@export var max_turns: int = 14

@export_group("Floor spots")
## Numbers of the BoardLayout spots: attacks per turn lost in Mire,
## and HP lost per second in percent of max HP.
@export var spot_mire_attacks: float = 0.5
@export var spot_ember_percent: int = 2

@export_group("Elements")
## Fire beats Earth, Earth beats Lightning, Lightning beats Water, Water beats Fire. Light and Dark beat each other.
@export var element_strong: float = 1.5
@export var element_weak: float = 0.75
## An element against its own element.
@export var element_same: float = 0.8
## Damage a Weak unit still deals.
@export var weak_factor: float = 0.65
## Extra damage a shocked unit takes.
@export var shock_factor: float = 1.25
## Part of a combo's effects that a reaction on a marked enemy deals.
@export var reaction_power: float = 0.5
## Seconds before the same enemy can be marked again after a reaction.
@export var reaction_cooldown: float = 3.0

@export_group("Mult")
## All damage of your side to enemies is multiplied by the Mult; a fight starts at x1.
## Gain of a card of the same element as the one before it, and of the first card.
@export var mult_same: float = 0.2
## Gain of a Chain card of a new element after a Bridge, or through a charm that links elements.
@export var mult_bridge: float = 0.4
## Gain of a card of the opposite element.
@export var mult_opposite: float = 0.5
## A Detonate hits with the Mult times this.
@export var detonate_factor: float = 2.0
## Extra enemy HP factor per act, to answer the Mult.
@export var mult_hp_per_act: Array[float] = [1.6, 3.8, 13.0]
## Eternal: every further act multiplies the last entry by this.
@export var mult_hp_eternal: float = 1.25
## Charms are off since the secret recipes took their place. Everything of them is kept: true
## (with recipes_enabled = false) brings them back.
@export var charms_enabled: bool = false
@export var charm_seats: int = 5
## Shortest time of one round of the charms; after the last one they rest until then.
@export var charm_lap_seconds: float = 15.0
## Gold for skipping a choice of charms while all seats are full.
@export var charm_skip_gold: int = 30

@export_group("Growth")
## Enemy HP grows by this part per floor of a world on top of enemy_scaling; the step to the next world is in mult_hp_per_act.
@export var enemy_hp_per_floor: float = 0.0
## Share of their HP that enemies have on the first floors of world 1 (floor 1 first), so the first
## cards take a visible bite and a Detonate kills. Full HP on the floors after the list.
@export var early_hp: Array[float] = []
## The Mult that cards add, per world: 1.5 = half more.
@export var mult_gain_per_act: Array[float] = [1.0]

@export_group("Recipes")
@export var recipes_enabled: bool = true
## What a card without damage (shield, buff, curse) is worth in the recipe slot, and more per level:
## as much as a basic strike.
@export var recipe_card_worth: int = 110
@export var recipe_card_worth_per_level: int = 60
## Damage of recipes (also partial ones) per world; the last value goes for all later worlds.
@export var recipe_act_power: Array[float] = [1.0, 1.5, 1.8]
## From this Mult on a curse may go in the slot; brewing burns it out of the deck for good.
@export var recipe_burn_mult: float = 2.0
## Four elements that are no recipe do this share of their cards together, on one enemy.
@export var recipe_miss_share: float = 0.5
## Extra damage of a recipe per level it was upgraded this run.
@export var recipe_level_bonus: float = 1.0
## Upgrades of one recipe stop here.
@export var recipe_max_level: int = 2
## Extra damage of a recipe per upgrade page of an element that is in it.
@export var recipe_element_bonus: float = 0.5
## Four elements that are no recipe but start with 2 / 3 cards of one in the right order do this
## share of its damage, each right card still gives +1 Mult.
@export var recipe_partial_shares: Array[float] = [0.5, 0.75]
## The wheel per Mult: from `recipe_wheel_mults[i]` on, the eight parts of `recipe_wheels[i]`.
@export var recipe_wheel_mults: Array[float] = [1.0, 2.0, 3.5]
@export var recipe_wheels: Array[PackedFloat32Array] = [
	PackedFloat32Array([1.0, 1.2, 1.0, 1.5, 1.0, 1.2, 1.0, 1.2]),
	PackedFloat32Array([1.2, 1.5, 1.2, 2.0, 1.2, 1.5, 1.2, 1.5]),
	PackedFloat32Array([1.5, 2.0, 1.5, 3.0, 1.5, 2.0, 1.5, 2.0])]

@export_group("You")
## Turns of charge your own skills have at the start of a fight.
@export var player_skill_start_turns: int = 1
## Gear slots of the player in act 1; one more per act, up to the maximum.
@export var you_slots: int = 2
@export var you_max_slots: int = 5
## Basic attack of the player (only with at least one skill equipped), plus growth per floor.
@export var you_attack: int = 80
@export var you_attack_per_floor: float = 0.12
@export var you_attack_interval: float = 1.0
## Lone Wolf: every hero fewer than this many on the board makes you stronger.
@export var lone_wolf_spots: int = 4
@export var lone_wolf_hp: float = 0.55
## Strength of You per empty spot.
@export var lone_wolf_strength: int = 50

@export_group("Relics")
## Chance per rarity tier of an offered relic. Common and Uncommon are one tier (the Common entry).
@export var relic_rarity_weights: Dictionary = {
	CardData.Rarity.COMMON: 45,
	CardData.Rarity.UNCOMMON: 45,
	CardData.Rarity.RARE: 35,
	CardData.Rarity.EPIC: 15,
	CardData.Rarity.LEGENDARY: 5,
}

@export_group("Boss chest")
## Every won boss gives a treasure chest of class C, B, A or S (ChestRating), from the turns and
## the real play time of the won fights since the previous chest.
## Par turns a fight adds, by EncounterData.Kind: normal, elite, boss.
@export var chest_par_turns: Array[int] = [3, 5, 7]
## Real seconds of play per par turn (not scaled by the speed setting).
@export var chest_par_seconds_per_turn: float = 35.0
## Most turns (or seconds) as a share of par that still give B, A and S.
@export var chest_limits: Array[float] = [1.3, 0.95, 0.8]
## The lists below are per class: C, B, A, S. Class C is a plain boss reward, so nobody gets less.
@export var chest_gold: Array[int] = [0, 20, 40, 75]
## Relics offered (you take one).
@export var chest_relic_options: Array[int] = [3, 3, 4, 4]
## How many of the offered relics are Rare or better.
@export var chest_sure_relics: Array[int] = [0, 1, 2, 4]
## Card rewards offered (C matches reward_options) and how many you take.
@export var chest_card_options: Array[int] = [4, 4, 5, 5]
@export var chest_card_picks: Array[int] = [1, 1, 1, 2]

@export_group("Merging")
## Merges of two heroes or two spells after every won fight, unused ones are not kept; none before
## the first fight of a run.
@export var merges_per_fight: int = 1
## Part of the stats of the merged-in hero that the kept hero gains.
@export var hybrid_stat_share: float = 0.25
## Part of the other half's skill power that the skills of each half gain.
@export var merge_power_share: float = 0.15
## Part of random card offers that is a hero, and part of those that levels one you have.
@export var hero_offer_share: float = 0.3
@export var known_hero_share: float = 0.4
## Of the other offers, the part that is a combat card (spell or player card); the rest is gear.
@export var spell_offer_share: float = 0.46
## Part of combat card offers that levels one you have, when there is one.
@export var known_spell_share: float = 0.5
## Chance per rarity tier of an offered combat card. Common and Uncommon are one tier.
@export var card_rarity_weights: Dictionary = {
	CardData.Rarity.COMMON: 45,
	CardData.Rarity.UNCOMMON: 45,
	CardData.Rarity.RARE: 35,
	CardData.Rarity.EPIC: 15,
	CardData.Rarity.LEGENDARY: 5,
}
## Extra skill power for a merge of two heroes of the same element (they can't set off
## reactions on their own).
@export var pure_merge_bonus: float = 0.15
## Extra skill power for Rush classes in the first 10 s and Stall classes after it.
@export var timing_bonus: float = 0.15
## A merge never multiplies the power of a skill by more than this.
@export var merge_power_cap: float = 1.5
## Crit chance of heroes stops here.
@export var max_crit: int = 75

@export_group("Fight gold")
## Bounty for a boss or elite champion is this many times the normal one.
@export var gold_boss_factor: int = 3
## Plunder payouts per hero per fight, so that stalling never farms gold.
@export var gold_attack_payouts: int = 5

@export_group("Services")
## Options at a campfire besides resting, picked at random.
@export var rest_extra_options: int = 2
## Energy of the card you share with your love (RunState.bond_card).
@export var bond_card_cost: int = 1
## Hearts, love and bond skills are off for now (too much work); true brings them back. Saves keep
## their hearts either way.
@export var hearts_enabled: bool = false
@export var remove_price: int = 50
## Shop price to cleanse one affliction (curse from an elite).
@export var cleanse_price: int = 60
## Shop price to upgrade one spell (all copies).
@export var upgrade_spell_price: int = 70
@export var rest_heal_percent: int = 30
@export var relic_price: int = 120
## Offers per shop section.
@export var shop_heroes: int = 2
## A fallen hero costs its card price plus this per level above 1 (RunState.buy_back).
@export var buy_back_level_price: int = 20
@export var shop_gear: int = 1
@export var shop_cards: int = 2
@export var shop_relics: int = 2
## Shop price to draw new offers; each reroll in the same shop costs one step more.
@export var reroll_price: int = 20
@export var reroll_price_step: int = 10
## Gold held per 1 gold of interest after a won fight, and the most interest per fight.
@export var interest_step: int = 10
@export var interest_max: int = 10
## Surprise pack of the shop: its price and how many cards you pick one of.
@export var pack_price: int = 60
@export var pack_options: int = 3


## The `min_act` that cards and encounters may have on this floor of this world.
func content_world(act: int, floor_in_world: int) -> int:
	var late := act > worlds_per_run or (act == worlds_per_run and floor_in_world >= LATE_CONTENT_FLOOR)
	return maxi(act, MAX_WORLDS) if worlds_per_run < MAX_WORLDS and late else act

func mult_gain_factor(act: int) -> float:
	return 1.0 if mult_gain_per_act.is_empty() else mult_gain_per_act[clampi(act - 1, 0, mult_gain_per_act.size() - 1)]


func level_multiplier(level: int) -> float:
	return level_multipliers[clampi(level - 1, 0, level_multipliers.size() - 1)]


@export_group("Mage")
## Extra damage in percent of a merged spell whose halves have the same element.
const SAME_ELEMENT_MERGE_BONUS := 50
## Heroes that give their skill cards per fight in world 1; one more in every later world.
@export var companion_slots: int = 3
@export var companion_slots_max: int = 5
## Chance that a hero offer is a totem instead (classes that place no heroes).
@export var totem_offer_share: float = 0.4
## Totem HP and damage grow by this factor per world after the first.
@export var totem_hp_per_act: float = 1.6


## Entry of a list per world (act counts from 1); the last one holds after that, an empty list is x1.
static func per_act(list: Array[float], act: int) -> float:
	return 1.0 if list.is_empty() else list[clampi(act - 1, 0, list.size() - 1)]


## Attack speed is counted in attacks per turn, in steps of a quarter: "+1 attack every 2 turns".
static func attacks_text(amount: float) -> String:
	var quarters := roundi(absf(amount) * 4.0)
	var turns := 1 if quarters % 4 == 0 else (2 if quarters % 2 == 0 else 4)
	@warning_ignore("integer_division")
	var count := quarters / (4 / turns)
	return "%s%d attack%s %s" % ["-" if amount < 0.0 and quarters > 0 else "+", count, "" if count == 1 else "s",
		"per turn" if turns == 1 else "every %d turns" % turns]


## Fills `shown` for data texts: every key of `values` with "attacks" in it reads as {key} and,
## for a drawback, as {-key}.
static func attack_placeholders(shown: Dictionary, values: Dictionary) -> Dictionary:
	for key: String in values:
		if key.contains("attacks"):
			shown[key] = attacks_text(float(values[key]))
			shown["-" + key] = attacks_text(-float(values[key]))
	return shown


## Old mana numbers (effects, relics) as charge points.
static func charge_share(mana: int) -> int:
	return mana * CHARGE_PER_MANA


## A duration in seconds as whole turns for card and rule texts: "1 turn", "6 turns".
static func turns_text(seconds: float, per_turn: float = TURN_SECONDS) -> String:
	var turns := maxi(roundi(seconds / per_turn), 1)
	return "%d turn%s" % [turns, "" if turns == 1 else "s"]


## Like turns_text(), but in half turns, for durations that may be shorter than a turn.
static func duration_text(seconds: float) -> String:
	var halves := roundi(seconds / TURN_SECONDS * 2.0)
	if halves <= 0:
		return "a moment"
	if halves == 1:
		return "half a turn"
	return "%s turn%s" % [str(halves / 2.0).trim_suffix(".0"), "" if halves == 2 else "s"]


## Charge points as turns: "half a turn", "0.3 turns", "1 turn".
static func charge_text(points: int) -> String:
	var turns := snappedf(points / float(CHARGE_PER_TURN), 0.1)
	if is_equal_approx(turns, 0.5):
		return "half a turn"
	return "%s turn%s" % [String.num(turns, 1).trim_suffix(".0"), "" if is_equal_approx(turns, 1.0) else "s"]


## "After 2 turns"
static func after_text(turns: int) -> String:
	return "After %d turn%s" % [turns, "" if turns == 1 else "s"]


## "Ready every 2 turns": how often a skill comes back.
static func ready_every_text(turns: int) -> String:
	return "Ready every turn" if turns == 1 else "Ready every %d turns" % turns


func companions_in(act: int) -> int:
	return mini(companion_slots + maxi(act - 1, 0), companion_slots_max)
