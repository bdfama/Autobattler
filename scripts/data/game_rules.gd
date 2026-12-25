class_name GameRules
extends Resource
## All tunable numbers of a run in one place: data/rules.tres.

## Seconds one turn of a fight runs after End turn.
const TURN_SECONDS := 5.0
## Charge a unit's skill bar gets at the end of a turn; a bar holds charge_turns times this.
const CHARGE_PER_TURN := 100
## Charge per point of the old mana numbers in data: a full bar of about 50 is worth one turn.
const CHARGE_PER_MANA := 2
## Worlds with content of their own: cards and enemies go up to this `min_act`.
const CONTENT_WORLDS := 3
## In a shorter run the content of the missing worlds joins from this floor of the last world.
const LATE_CONTENT_FLOOR := 2

@export_group("Player")
@export var energy_per_round: int = 3
## During a fight you get +1 energy every this many turns. 0 = off: energy comes with a new hand.
@export var energy_regen_turns: int = 0
@export var max_energy: int = 10

@export_group("Unlocks")
## The only heroes open from the start; every other hero card has to be found (UnlockRules).
@export var start_heroes: Array[StringName] = [&"wildspark", &"cryo_frame"]
## Spells of these rarities are locked from the start.
@export var locked_spell_rarities: Array[CardData.Rarity] = [CardData.Rarity.RARE, CardData.Rarity.LEGENDARY,
		CardData.Rarity.EPIC]

@export_group("Cards")
@export var max_spell_copies: int = 3
@export var base_hand_size: int = 5
## You never hold more cards than this; extra draws stay in the deck.
@export var max_hand_size: int = 8

## Hero slots on the board at the start; bosses give more (`boss_slots`), up to `max_slots`.
@export var start_slots: int = 1
@export var max_slots: int = 6
## Hero slots the boss of each world gives; every world of Eternal gives one. The run plan fills it.
@export var boss_slots: Array[int] = []
## Spells to pick after a boss (classes that merge spells).
@export var boss_spells: int = 1
## Gold for skipping the free level after a world boss (CardRaise).
@export var card_raise_skip_gold: int = 100
## Merged spells such a class can have: this many at the start, one more per beaten boss.
@export var start_spell_merges: int = 2
@export var max_spell_merges: int = 6
## Different totems you can own.
@export var max_totems: int = 3
## Level of a hero you pick or recruit, per world: a level 1 hero does nothing against world 2.
@export var hero_join_levels: Array[int] = [1]
## Most heroes you can own in a run.
@export var roster_size: int = 7
## Heroes you can own on top of your board slots; they wait on the bench. A class that places no heroes has roster_size.
@export var bench_places: int = 2
## Rewards shown after a win; you take one of them.
@export var reward_options: int = 4

@export_group("Levels")
@export var max_level: int = 4
## HP and attack multiplier per level (index 0 = level 1).
@export var level_multipliers: Array[float] = [1.0, 1.6, 2.4, 3.4]
## Extra damage for heroes standing in their preferred zone (0.2 = +20%).
@export var zone_bonus: float = 0.2

@export_group("Map")
## Places of a world, in one line: fights, then the elite, then the boss.
@export var map_floors: int = 3
## Enemy HP factor per world: on its first and on its boss floor, a straight line in between. On top of the
## factor per encounter kind, of the class and of the level.
@export var enemy_hp_start: Array[float] = [1.0]
@export var enemy_hp_end: Array[float] = [1.0]
## The same for enemy attack.
@export var enemy_attack_start: Array[float] = [1.0]
@export var enemy_attack_end: Array[float] = [1.0]
## What the damage in the texts of enemy skills is multiplied by. Basic attacks take 5 to 10% of the HP of a hero,
## a skill is the big hit that Block is for.
@export var enemy_skill_start: Array[float] = [1.0]
@export var enemy_skill_end: Array[float] = [1.0]
## Eternal: enemy HP and attack grow by this factor per floor, from the end of the last world on.
@export var eternal_hp_growth: float = 1.1
@export var eternal_attack_growth: float = 1.05
## Extra enemies per act after act 1 in normal and elite fights.
@export var reinforcements_per_act: float = 0.5
## Totems that fall come back at this fraction of HP missing (0.5 = half HP). Heroes die for good.
@export var fallen_wound: float = 0.5
## Shop: heal all heroes and the player for gold, this share of their max HP.
@export var heal_price: int = 30
@export var heal_percent: int = 50
## You start a run with 1 of 3 strong relics (RelicData.start_choice).
@export var start_relic_enabled: bool = true
## Well: a blessing (temporary buff) for gold, lasting this many fights.
@export var well_blessing_price: int = 60
@export var well_blessing_fights: int = 3
## Worlds in a run; after the boss of the last one the run is won and goes on as Eternal. The only
## setting for the length: use_worlds() fills the per-world numbers from the RunPlan of this length
## (RunPlan.FIELDS; their defaults here are neutral, for GameRules.new()).
@export_range(1, 3) var worlds_per_run: int = 2
@export var act_names: Array[String] = []
## Gems for clearing all acts (on top of the per-floor gems).
@export var victory_gems: int = 25

@export_group("Bans and tricks")
## Bans per world (1st entry = world 1; the last one also counts for Eternal).
@export var bans_per_world: Array[int] = []
## Swapping the boss of a world (and its bans) in the shop, and how much more every next swap in that world costs.
@export var boss_swap_price: int = 50
@export var boss_swap_price_step: int = 25
## The Ban Breaker, once per world in the shop: the bans do nothing in the first turns of the boss fight.
@export var ban_breaker_price: int = 60
@export var ban_breaker_turns: int = 2
## HP factor of the enemy that does the trick of an Epic fight. Former bosses (`champion`) keep their own HP.
@export var trick_leader_hp: float = 1.5
## Gold on top for a won Epic.
@export var epic_bonus_gold: int = 30

@export_group("Battle")
## Tempo: every unit's attack interval is multiplied by this (both sides; higher = slower fights).
@export var attack_tempo: float = 2.2
## Damage factor of marked enemies on You (MarkRules), per world; the last entry also for later worlds.
@export var mark_damage: Array[float] = [1.0]
## The part of it in a boss fight, where a marked boss hits hard by itself.
@export var mark_boss_share: float = 1.0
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
## A fight goes in turns: the player plays while the clock stands still, then it runs this long.
@export var turn_seconds: float = TURN_SECONDS
## An enemy ability (UnitData.ability_mana) from this much on is heavy: 2 turns instead of 1.
@export var heavy_ability_mana: int = 60
## From this much on 3 turns: the enemies of normal fights, so that a group casts one or two skills a turn.
@export var slow_ability_mana: int = 90
## Enemy abilities add at most this many curse cards to your deck per fight
## (long fights would otherwise fill it, since curses stay).
@export var max_curses_per_fight: int = 2
## Damage factor of a critical hit.
@export var crit_multiplier: float = 1.5
## Most Block a unit can hold. Each point stops one whole skill; basic attacks go through it.
@export var max_block: int = 3
## WISPHALO: at the end of this turn everyone on both sides and the Player lose a share of their max
## HP, and again at the end of every later turn (the last share stays). Nothing softens it.
@export var world_end_turn: int = 10
@export var world_end_steps: Array[float] = [0.25, 0.5, 0.75, 1.0]

@export_group("Floor spots")
## Numbers of the BoardLayout spots: attacks per turn lost in Mire,
## and HP lost at the end of a turn in percent of max HP.
@export var spot_mire_attacks: float = 0.5
@export var spot_ember_percent: int = 10

@export_group("Elements")
## Along the wheel Water > Fire > Earth > Lightning > Water, and Light and Dark against each other (ElementWheel).
@export var element_strong: float = 1.5
## Against the wheel.
@export var element_weak: float = 0.5
## An element against its own element. Everything else is 1.
@export var element_same: float = 0.8
## Damage a Weak unit still deals.
@export var weak_factor: float = 0.65
## Extra damage a shocked unit takes.
@export var shock_factor: float = 1.25
## Share of extra damage a poisoned unit takes per point of Poison, and the most of it.
@export var poison_damage_taken: float = 0.03
@export var poison_damage_cap: float = 0.45
## Part of a combo's effects that a reaction on a marked enemy deals.
@export var reaction_power: float = 0.5
## Element pairs through heroes: two skills on one hero become a combo, loose skills fuse, and a hero's
## skill card sets off the skill of the two elements it links, and hits of heroes mark enemies and react. Off: only merged spells (the Mage) mix
## elements; hero skill cards still build, keep and break the Mult.
@export var hero_element_pairs: bool = false
## Turns before the same enemy can be marked again after a reaction.
@export var reaction_cooldown_turns: float = 0.6

@export_group("Mult")
## All damage of your side to enemies is multiplied by the Mult; a fight starts at x1.
## Gain of a card of the same element as the one before it, and of the first card.
@export var mult_same: float = 0.2
## Gain of a Chain card of a new element after a Bridge, or through a charm that links elements.
@export var mult_bridge: float = 0.4
## Gain of playing a Bridge card itself; low, but never nothing.
@export var mult_bridge_card: float = 0.1
## Gain of a card of the opposite element.
@export var mult_opposite: float = 0.5
## A Detonate hits with the Mult times this.
@export var detonate_factor: float = 2.0
## Charms are off since the secret recipes took their place. Everything of them is kept: true
## (with recipes_enabled = false) brings them back.
@export var charms_enabled: bool = false
@export var charm_seats: int = 5
## Shortest time of one round of the charms; after the last one they rest until then.
@export var charm_lap_turns: float = 3.0
## Gold for skipping a choice of charms while all seats are full.
@export var charm_skip_gold: int = 30

@export_group("Growth")
## The Mult that cards add, per world: 1.5 = half more.
@export var mult_gain_per_act: Array[float] = [1.0]

@export_group("Recipes")
@export var recipes_enabled: bool = true
## What a card without damage (shield, buff, curse) is worth in the recipe slot, and more per level:
## as much as a basic strike.
@export var recipe_card_worth: int = 22
@export var recipe_card_worth_per_level: int = 12
## Damage of recipes per world (every recipe has one fixed strength); the last value goes for all later worlds.
@export var recipe_act_power: Array[float] = [1.0]
## From this Mult on a curse may go in the slot; brewing burns it out of the deck for good.
@export var recipe_burn_mult: float = 2.0
## Four elements that are no recipe do this share of their cards together, on one enemy.
@export var recipe_miss_share: float = 0.5
## Mult that a recipe adds for its own hit.
@export var recipe_mult: float = 4.0
## Damage that is left of a recipe with the right elements in the wrong order.
@export var recipe_wrong_order: float = 0.5
## The wheel per Mult: from `recipe_wheel_mults[i]` on, the eight parts of `recipe_wheels[i]`.
@export var recipe_wheel_mults: Array[float] = [1.0, 2.0, 3.5]
@export var recipe_wheels: Array[PackedFloat32Array] = [
	PackedFloat32Array([1.0, 1.2, 1.0, 1.5, 1.0, 1.2, 1.0, 1.2]),
	PackedFloat32Array([1.2, 1.5, 1.2, 2.0, 1.2, 1.5, 1.2, 1.5]),
	PackedFloat32Array([1.5, 2.0, 1.5, 3.0, 1.5, 2.0, 1.5, 2.0])]

@export_group("You")
## Turns of charge your own skills have at the start of a fight.
@export var player_skill_start_turns: int = 1
## Most the meter of your ultimate (0..100) gains in one turn, so that a big late team doesn't fill it in every fight.
@export var ultimate_turn_cap: float = 18.0
## What a recipe that readies your own skills adds to that meter.
@export var ultimate_recipe_charge: float = 25.0
## Gear slots of the player in act 1; one more per act, up to the maximum.
@export var you_slots: int = 2
@export var you_max_slots: int = 5
## Basic attack of the player (only with at least one skill equipped), plus growth per floor.
@export var you_attack: int = 16
@export var you_attack_per_floor: float = 0.12
@export var you_attack_interval: float = 1.0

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
@export var chest_gold: Array[int] = [0, 15, 25, 50]
## Relics offered (you take one).
@export var chest_relic_options: Array[int] = [3, 3, 4, 4]
## How many of the offered relics are Legendary; the others are Epic (RunState.chest_relics).
@export var chest_legendary_relics: Array[int] = [0, 0, 0, 1]
## Card rewards offered (C matches reward_options) and how many you take.
@export var chest_card_options: Array[int] = [4, 4, 5, 5]
@export var chest_card_picks: Array[int] = [1, 1, 1, 2]

@export_group("Fight rating")
## Every won fight is rated like the boss chest (RunState.fight_rating) and the card reward
## follows it. The lists below are per class: C, B, A, S.
## Chance per rarity tier of a found card (a card new to you). Common and Uncommon are one tier.
@export var rating_rarity_weights: Array[Dictionary] = [
	{CardData.Rarity.COMMON: 45, CardData.Rarity.UNCOMMON: 45, CardData.Rarity.RARE: 35,
			CardData.Rarity.EPIC: 15, CardData.Rarity.LEGENDARY: 5},
	{CardData.Rarity.COMMON: 35, CardData.Rarity.UNCOMMON: 35, CardData.Rarity.RARE: 38,
			CardData.Rarity.EPIC: 20, CardData.Rarity.LEGENDARY: 7},
	{CardData.Rarity.COMMON: 22, CardData.Rarity.UNCOMMON: 22, CardData.Rarity.RARE: 40,
			CardData.Rarity.EPIC: 28, CardData.Rarity.LEGENDARY: 10},
	{CardData.Rarity.COMMON: 10, CardData.Rarity.UNCOMMON: 10, CardData.Rarity.RARE: 38,
			CardData.Rarity.EPIC: 36, CardData.Rarity.LEGENDARY: 16},
]
## Reward places drawn as a found card. Those above class C's number are extra, outside the quota.
@export var rating_found_cards: Array[int] = [1, 1, 2, 2]
## Per class: chance that another found place is extra too (drawn by rating_rarity_weights).
@export var rating_bonus_chance: Array[float] = [0.0, 0.25, 0.5, 0.75]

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
## Chance per rarity tier of a combat card drawn outside the quota (the rest of the Legendary pack).
## Common and Uncommon are one tier.
@export var card_rarity_weights: Dictionary = {
	CardData.Rarity.COMMON: 45,
	CardData.Rarity.UNCOMMON: 45,
	CardData.Rarity.RARE: 35,
	CardData.Rarity.EPIC: 15,
	CardData.Rarity.LEGENDARY: 5,
}
## Fair rarity (RarityQuota): Rare, Epic and Legendary offers per world of cards, items and relics
## together; the last value goes for all later worlds.
@export var quota_rare: Array[int] = []
@export var quota_epic: Array[int] = []
@export var quota_legendary: Array[int] = []
## Free rarity draws a fight normally brings: what is owed is spread over them.
@export var quota_draws_per_fight: int = 8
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

## The gold an encounter rolls is multiplied by this.
@export var gold_factor: float = 1.0
## A won fight pays fast_win_gold per turn finished under fast_win_turns (by encounter kind:
## normal, elite, boss), see RunState.fast_gold().
@export var fast_win_gold: int = 7
@export var fast_win_turns: Array[int] = [6, 8, 10]

@export_group("Services")
## Options at a campfire besides resting, picked at random.
@export var rest_extra_options: int = 2
## Energy of the card you share with your love (RunState.bond_card).
@export var bond_card_cost: int = 1
## Hearts, love and bond skills are off for now (too much work); true brings them back. Saves keep
## their hearts either way.
@export var hearts_enabled: bool = false
@export var remove_price: int = 40
## Shop service: swap a SKILL or PASSIVE of a hero for another (Retrain).
@export var retrain_price: int = 20
## Shop price to cleanse one affliction (curse from an elite).
@export var cleanse_price: int = 60
## Shop price to upgrade one spell (all copies) from level 1, 2, 3; the last one goes for all later levels.
@export var upgrade_spell_prices: Array[int] = [50, 70, 90]
@export var rest_heal_percent: int = 30
## Price of a relic in the shop, per rarity.
@export var relic_prices: Dictionary = {
	CardData.Rarity.COMMON: 50,
	CardData.Rarity.UNCOMMON: 50,
	CardData.Rarity.RARE: 80,
	CardData.Rarity.EPIC: 120,
	CardData.Rarity.LEGENDARY: 150,
}
## Offers per shop section.
@export var shop_heroes: int = 2
## A fallen hero costs its card price plus this per level above 1 (RunState.buy_back).
@export var buy_back_level_price: int = 20
## Items and skills; the first is one of your own deck while the reserve has one.
@export var shop_gear: int = 2
@export var shop_cards: int = 2
@export var shop_relics: int = 2
## Surprise packs per shop, each of another kind.
@export var shop_packs: int = 2
## Shop price to draw new offers; each reroll in the same shop costs one step more.
@export var reroll_price: int = 15
@export var reroll_price_step: int = 5
## Gold held per 1 gold of interest after a won fight, and the most interest per fight.
@export var interest_step: int = 10
@export var interest_max: int = 10
## Surprise pack of the shop: its price and how many cards you pick one of.
@export var pack_price: int = 60
@export var pack_options: int = 3
## How often the element pack takes one of your build's elements.
@export var element_pack_build_share: float = 0.75
## The Legendary pack, once per run: the first and last fight whose shop can bring it,
## its price and how often one of its cards is Legendary.
@export var legendary_pack_first: int = 0
@export var legendary_pack_last: int = 0
@export var legendary_pack_price: int = 130
@export var legendary_pack_chance: float = 1.0 / 3.0


## Makes this a run of `count` worlds with the numbers of its plan.
func use_worlds(count: int) -> void:
	var path := RunPlan.path_of(count)
	if not ResourceLoader.exists(path):
		push_error("No run plan for %d worlds: %s" % [count, path])
		return
	worlds_per_run = count
	var plan: RunPlan = load(path)
	for field in RunPlan.FIELDS:
		var value: Variant = plan.get(field)
		set(field, value.duplicate() if value is Array else value)


## The `min_act` that cards and encounters may have on this floor of this world.
func content_world(act: int, floor_in_world: int) -> int:
	var late := act > worlds_per_run or (act == worlds_per_run and floor_in_world >= LATE_CONTENT_FLOOR)
	return maxi(act, CONTENT_WORLDS) if worlds_per_run < CONTENT_WORLDS and late else act

## Hero slots after beating the bosses of this many worlds.
func slots_after(worlds: int) -> int:
	var slots := start_slots
	for i in worlds:
		slots += boss_slots[i] if i < boss_slots.size() else 1
	return mini(slots, mini(max_slots, roster_size))


func quota_of(world: int, tier: CardData.Rarity) -> int:
	var list := quota_rare if tier == CardData.Rarity.RARE \
			else quota_epic if tier == CardData.Rarity.EPIC else quota_legendary
	return 0 if list.is_empty() else list[clampi(world - 1, 0, list.size() - 1)]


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


## Attack speed is counted in APT, attacks per turn, in steps of a quarter: "+0.5 APT".
static func attacks_text(amount: float) -> String:
	return ("%+.2f" % (roundf(amount * 4.0) / 4.0)).rstrip("0").trim_suffix(".") + " APT"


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


## A duration as whole turns for card and rule texts: "1 turn", "6 turns".
static func turns_text(turns: float) -> String:
	var whole := maxi(roundi(turns), 1)
	return "%d turn%s" % [whole, "" if whole == 1 else "s"]


## Like turns_text(), but in half turns, for durations that may be shorter than a turn.
static func duration_text(turns: float) -> String:
	var halves := maxi(roundi(turns * 2.0), 1)
	if halves == 1:
		return "half a turn"
	return "%s turn%s" % [str(halves / 2.0).trim_suffix(".0"), "" if halves == 2 else "s"]


## Stun is counted in half turns (BattleSim.add_status).
static func stun_units(turns: float) -> int:
	return maxi(roundi(turns * 2.0), 1)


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
	if turns <= 0:
		return "Ready when its meter is full"
	return "Ready every turn" if turns == 1 else "Ready every %d turns" % turns


func companions_in(act: int) -> int:
	return mini(companion_slots + maxi(act - 1, 0), companion_slots_max)
