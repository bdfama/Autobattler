class_name GoldRules
extends RefCounted
## Gold that heroes and cards earn during a fight (`BattleSim.gold_rules`, always there). Bounty:
## kills by a hero of a class with kill_gold. Plunder: every Nth basic attack of a class with
## attack_gold. Recipes: the Player's recipe gold and the cards in the slot. Cards: kills by the
## card's own damage. It only counts: no rng, nothing of the fight changes. Event "gold".

const KILL := &"kill"
const ATTACKS := &"attacks"
const RECIPE := &"recipe"
const CARD := &"card"
const BENCH := &"bench" ## MoneyRules; the row also has the "name" of the benched hero.
const RELIC := &"relic" ## Frozen Assets and Sticky Fingers, one row on You.

## False: nobody earns anything (to compare fights).
var enabled: bool = true
## The card whose own effects are resolving (play_spell), else null.
var casting: CardInstance = null

## Weak, so that the sim and its rules don't keep each other alive.
var _sim_ref: WeakRef
## The enemy that leads a champion fight, else null.
var _champion: UnitData = null
var _recipe_gold: int = 0
var _recipe_gold_per_right: int = 0
var _total: int = 0
## Dead enemies that count for Bounty, whoever killed them.
var _dead: int = 0
## "kind|unit id" -> {"kind", "unit", "amount"}.
var _rows: Dictionary = {}
## Unit id -> basic attacks so far and Plunder payouts so far.
var _attacks: Dictionary = {}
var _payouts: Dictionary = {}


func _init(sim: BattleSim, encounter: EncounterData) -> void:
	_sim_ref = weakref(sim)
	if encounter.champion and not encounter.enemies.is_empty() and encounter.enemies[0] != null:
		_champion = encounter.enemies[0].unit


func use_gold(recipe_gold: int, recipe_gold_per_right: int) -> void:
	_recipe_gold = recipe_gold
	_recipe_gold_per_right = recipe_gold_per_right


func earned() -> int:
	return _total


## Summed per kind and unit, in the order they first paid.
func rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in _rows.values():
		result.append(row.duplicate())
	return result


func on_died(unit: BattleUnit, killer: BattleUnit) -> void:
	if not pays(unit):
		return
	_dead += 1
	var sim := _sim()
	if casting != null and not sim._spell.is_empty():
		_pay(CARD, sim.commander.id, unit.id,
				casting.data.gold_on_kill + casting.data.gold_on_kill_per_level * (casting.effect_level() - 1))
	if killer == null or not _earns(killer):
		return
	if sim.hero_rules != null and sim.hero_rules.kill_gold(killer) > 0:
		_pay(KILL, killer.id, unit.id, sim.hero_rules.kill_gold(killer))
	var amount := 0
	for data in _classes(killer):
		if data.kill_gold > 0:
			amount += data.kill_gold + data.kill_gold_per_level * (killer.level - 1)
	if unit.is_boss or unit.is_elite or (_champion != null and unit.data == _champion):
		amount *= sim.rules.gold_boss_factor
	_pay(KILL, killer.id, unit.id, amount)


## Whether gold can be got from `unit`: an enemy that is not summoned, called or a bomb.
static func pays(unit: BattleUnit) -> bool:
	return unit.team == BattleSim.Team.ENEMY and not unit.summoned and not unit.flags.has(TrickRules.BOMB) \
			and not unit.flags.has(CallRules.CALLED)


## Gold a relic takes from the enemy `at`; its cap is the relic's.
func pay_relic(at: String, amount: int) -> void:
	_pay(RELIC, _sim().commander.id, at, amount)


func dead_enemies() -> int:
	return _dead


## Gold of a benched hero; `id` keeps two heroes apart, it is no unit of the fight.
func pay_bench(id: String, hero_name: String, amount: int) -> void:
	_pay(BENCH, id, "", amount)
	var key := "%s|%s" % [BENCH, id]
	if _rows.has(key):
		_rows[key]["name"] = hero_name


## A basic attack that did not miss.
func on_attack(unit: BattleUnit) -> void:
	if not _earns(unit):
		return
	var count: int = _attacks.get(unit.id, 0) + 1
	_attacks[unit.id] = count
	for data in _classes(unit):
		var paid: int = _payouts.get(unit.id, 0)
		if data.attacks_per_gold <= 0 or count % data.attacks_per_gold != 0 or paid >= _sim().rules.gold_attack_payouts:
			continue
		_payouts[unit.id] = paid + 1
		_pay(ATTACKS, unit.id, "", data.attack_gold + data.attack_gold_per_level * (unit.level - 1))


## A brew of the recipe slot: `plan` and the entries that were in the slot.
func on_brew(plan: Dictionary, entries: Array[Dictionary]) -> void:
	if plan["recipe"] == null:
		return
	var you := _sim().commander.id
	if _recipe_gold + _recipe_gold_per_right > 0:
		_pay(RECIPE, you, "", _recipe_gold + _recipe_gold_per_right * int(plan["right"]))
	for entry in entries:
		var card: CardInstance = entry["card"]
		if card == null:
			continue
		var amount := card.data.gold_in_recipe + card.data.gold_in_recipe_per_level * (card.effect_level() - 1)
		_pay(CARD, you, "", amount)


func _sim() -> BattleSim:
	return _sim_ref.get_ref()


## Heroes on your side, companions too; not You, summoned or taken-over units.
func _earns(unit: BattleUnit) -> bool:
	return unit.team == BattleSim.Team.PLAYER and not unit.is_commander and not unit.summoned \
			and not unit.flags.has("taken")


## The hero's class and that of a merged-in half, each once.
func _classes(unit: BattleUnit) -> Array[HeroClassData]:
	var result: Array[HeroClassData] = []
	if unit.data.hero_class != null:
		result.append(unit.data.hero_class)
	var part: CardData = unit.card.part if unit.card != null else null
	if part != null and part.unit != null:
		var other := part.unit.hero_class
		if other != null and not result.any(func(c: HeroClassData) -> bool: return c.id == other.id):
			result.append(other)
	return result


func _pay(kind: StringName, unit: String, at: String, amount: int) -> void:
	if not enabled or amount <= 0:
		return
	_total += amount
	var key := "%s|%s" % [kind, unit]
	if not _rows.has(key):
		_rows[key] = {"kind": kind, "unit": unit, "amount": 0}
	_rows[key]["amount"] += amount
	_sim()._emit("gold", {"unit": unit, "at": at, "amount": amount, "kind": kind})
