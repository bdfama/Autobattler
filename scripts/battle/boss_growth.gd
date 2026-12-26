class_name BossGrowth
extends RefCounted
## A boss that grows (BossRuleData values `thorns`, `regen`, `strength` per turn, `burn` on David with its skill).
## Static functions on BossRules; a new round has a new boss and so starts over. No rng.

const GAINS := {"thorns": BattleUnit.Status.THORNS, "regen": BattleUnit.Status.REGEN, "strength": BattleUnit.Status.STRENGTH}


## A turn starts to be planned; from the second turn of the round on.
static func on_turn(rules: BossRules, sim: BattleSim) -> void:
	if sim.finished or not rules.boss.is_alive() or sim.round_turn(sim.turn) < 2 \
			or sim.legends.stolen.misses_turn(rules.boss):
		return
	var gained := gains(rules)
	if gained.is_empty():
		return
	for key: String in gained:
		sim.add_status(rules.boss, GAINS[key], gained[key])
	rules._emit(sim, &"grow", {"gains": gained})


## What she gains at the start of each turn: key of GAINS -> points.
static func gains(rules: BossRules) -> Dictionary:
	var result := {}
	for key: String in GAINS:
		if rules.value(key) > 0.0:
			result[key] = int(rules.value(key))
	return result


## Burn her skill puts on David.
static func burn(rules: BossRules) -> int:
	return int(rules.value("burn"))


## Her skill went off. It is part of that skill, so Block stops it like the rest.
static func on_cast(rules: BossRules, sim: BattleSim) -> void:
	var stacks := burn(rules)
	if stacks <= 0 or sim.finished or not sim.commander.is_alive():
		return
	var before := [sim._caster, sim._source]
	sim._caster = rules.boss
	sim._source = {}
	sim.add_status(sim.commander, BattleUnit.Status.BURN, stacks)
	sim._caster = before[0]
	sim._source = before[1]


## Adds the Burn to the planned skill of `unit` (EnemyPlans): David's row gets "burn".
static func plan(sim: BattleSim, unit: BattleUnit, skill: Dictionary) -> void:
	var rules := sim.boss_rules
	if rules == null or rules.boss != unit or burn(rules) <= 0 or not sim.commander.is_alive():
		return
	var rows: Array[Dictionary] = skill["targets"]
	var yours := rows.filter(func(r: Dictionary) -> bool: return r["unit"] == sim.commander)
	if yours.is_empty():
		rows.append({"unit": sim.commander, "damage": 0, "stopped": sim.commander.block > 0})
		yours = [rows.back()]
	yours[0]["burn"] = burn(rules)
	skill["text"] = "%s %s gets %d Burn." % [skill["text"], PlayerClassData.card_name(), burn(rules)]


## HP points David loses to `stacks` of new Burn when the turn ends.
static func burn_loss(sim: BattleSim, stacks: int) -> int:
	if stacks <= 0:
		return 0
	return WorldGrowth.dot(sim, sim.commander, maxi(int(round(stacks * BattleUnit.BURN_POWER * sim.damage_taken)), 1))
