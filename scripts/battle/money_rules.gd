class_name MoneyRules
extends RefCounted
## The money PASSIVEs (PerkData.rule, David). Bench: Side Job, Moneylender and Bookmaker pay through
## GoldRules when a won fight ends; War Chest gives the heroes on the field Strength from the purse.
## Field: Golden Edge (edge_points, FlatHits). `BattleSim.money_rules` holds the bench, null without
## set_bench. Numbers are per level of the hero. Holds no sim reference.

const BENCH_TEXT := "On the bench:" ## How the text of a bench PASSIVE starts.
const SIDE_JOB_GOLD := 18
const LENDER_PER_GOLD := 8 ## 1 gold for every so many held.
const LENDER_MAX := 15
const BOOKMAKER_GOLD := 3 ## Per dead enemy.
const EDGE_PER_GOLD := 20 ## +1 damage per hit for every so many held.
const EDGE_MAX := 6
const CHEST_PER_GOLD := 25 ## 1 Strength for every so many held.
const CHEST_MAX := 4

var _bench: Array[CardInstance] = []
## Unit -> the Strength War Chest gave it.
var _added: Dictionary = {}


## Golden Edge: flat points on every hit of the hero, with the gold held now.
static func edge_points(sim: BattleSim, source: BattleUnit) -> int:
	if not source.perk_rules.has(&"golden_edge"):
		return 0
	return mini(sim.purse / EDGE_PER_GOLD, EDGE_MAX * source.level)


## The same heroes as BenchRules counts. Replaces the earlier bench.
func set_bench(sim: BattleSim, heroes: Array[CardInstance]) -> void:
	_bench = []
	for card in heroes:
		if _bench.size() >= sim.rules.bench_places:
			break
		if card != null and card.data != null and card.data.unit != null and not card.data.is_totem():
			_bench.append(card)
	refresh(sim)


## War Chest from the purse as it is now: before the fight only (the bench or the purse changed).
func refresh(sim: BattleSim) -> void:
	for unit: BattleUnit in _added:
		unit.strength -= _added[unit]
	_added = {}
	var points := 0
	for card in _bench:
		if _has(card, &"war_chest"):
			points += mini(sim.purse / CHEST_PER_GOLD, CHEST_MAX * card.level)
	if points <= 0:
		return
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and not unit.is_totem() and not unit.summoned:
			unit.strength += points
			_added[unit] = points


## A won fight: what the bench earned.
func on_won(sim: BattleSim) -> void:
	for i in _bench.size():
		var card := _bench[i]
		var amount := 0
		if _has(card, &"side_job"):
			amount += SIDE_JOB_GOLD * card.level
		if _has(card, &"moneylender"):
			amount += mini(sim.purse / LENDER_PER_GOLD, LENDER_MAX * card.level)
		if _has(card, &"bookmaker"):
			amount += BOOKMAKER_GOLD * card.level * sim.gold_rules.dead_enemies()
		sim.gold_rules.pay_bench("bench%d" % i, card.data.display_name, amount)


## Only the card's own perks, also on a merged hero.
static func _has(card: CardInstance, rule: StringName) -> bool:
	return card.perks.any(func(p: PerkData) -> bool: return p.rule == rule)
