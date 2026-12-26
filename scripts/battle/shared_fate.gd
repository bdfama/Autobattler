class_name SharedFate
extends RefCounted
## Shared Fate: what David or the linked hero gains (Block, Shield, Thorns, Regen, heal) the other gets too;
## one per sim, in LegendCards. Lasts until the fight ends (both rounds) or the hero falls; a second link
## replaces the first. Emits `shared_fate` {target} ("" = over).
## A passed gain is put on the other one directly: no bonuses of the receiver, no relics that answer it,
## so it can't come back. Block, Thorns and Regen are counts; Shield and heals keep the number that is
## shown (David's HP counts in points, PlayerHp). Regen ticks are not passed on: its stacks are.

const NOBODY := "No hero to share with"

var _hero: BattleUnit
var _skip_heal := false


## The linked hero; null = none.
func hero(_sim: BattleSim) -> BattleUnit:
	return _hero if _hero != null and _hero.is_alive() else null


static func choices(sim: BattleSim) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	result.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))
	return result


## The biggest hero (max HP), for the bot and a cast without a click.
static func biggest(sim: BattleSim) -> BattleUnit:
	var best: BattleUnit = null
	for unit in choices(sim):
		if best == null or unit.max_hp > best.max_hp:
			best = unit
	return best


func refusal(sim: BattleSim) -> String:
	return NOBODY if choices(sim).is_empty() else ""


func play(sim: BattleSim) -> void:
	if sim.finished:
		return
	var picked := sim._chosen if choices(sim).has(sim._chosen) else biggest(sim)
	if picked == null:
		return
	_hero = picked
	sim._emit("shared_fate", {"target": picked.id})


func on_died(sim: BattleSim, unit: BattleUnit) -> void:
	if unit == _hero:
		_hero = null
		sim._emit("shared_fate", {"target": ""})


func on_block(sim: BattleSim, target: BattleUnit) -> void:
	var other := _partner(sim, target)
	if other == null or other.block >= sim.rules.max_block \
			or (sim.relic_rules != null and not sim.relic_rules.may_gain_block(sim, null, other)):
		return
	other.block += 1
	sim._emit("block", {"target": other.id, "amount": 1, "block": other.block})


func on_shield(sim: BattleSim, target: BattleUnit, points: int) -> void:
	var other := _partner(sim, target)
	if other == null or points <= 0:
		return
	var amount := _converted(other, points)
	other.shield += amount
	sim._emit("shield", {"target": other.id, "amount": amount, "shield": other.shield})


## `points` is the whole heal as it reached `target`, also what did not fit.
func on_heal(sim: BattleSim, target: BattleUnit, points: int) -> void:
	var other := _partner(sim, target)
	if other == null or points <= 0 or StatusRules.is_poisoned(other):
		return
	var before := other.hp
	other.hp = mini(other.hp + _converted(other, points), other.max_hp)
	sim._emit("heal", {"target": other.id, "amount": other.hp - before, "hp": other.hp})


## Only Thorns and Regen are shared.
func on_status(sim: BattleSim, target: BattleUnit, status: BattleUnit.Status, stacks: int) -> void:
	var other := _partner(sim, target)
	if other == null or stacks <= 0 or not status in [BattleUnit.Status.THORNS, BattleUnit.Status.REGEN]:
		return
	other.change_status(status, stacks)
	sim._emit("status", {"target": other.id, "status": BattleUnit.STATUS_NAMES[status], "stacks": stacks,
		"text": other.status_text()})


## A Thorns buff that runs out: both hold the same entry, so it also ends (and renews) for both.
func on_thorns_buff(sim: BattleSim, target: BattleUnit, buff: Dictionary) -> void:
	var other := _partner(sim, target)
	if other == null:
		return
	other.change_stat(buff["stat"], buff["amount"])
	other.buffs.append(buff)
	sim._emit("buff", {"target": other.id, "text": HeroSkill.buff_text(buff["stat"], buff["amount"])})


## The next heal is a Regen tick.
func skip_next_heal() -> void:
	_skip_heal = true


func take_skip() -> bool:
	var skip := _skip_heal
	_skip_heal = false
	return skip


## Nothing else takes David's buffs away when they run out.
func on_turn(sim: BattleSim) -> void:
	for buff: Dictionary in sim.commander.buffs.duplicate():
		if sim.tick >= buff["until"]:
			sim.commander.change_stat(buff["stat"], -buff["amount"])
			sim.commander.buffs.erase(buff)


func _partner(sim: BattleSim, target: BattleUnit) -> BattleUnit:
	var linked := hero(sim)
	if linked == null or not sim.commander.is_alive():
		return null
	if target == sim.commander:
		return linked
	return sim.commander if target == linked else null


static func _converted(to: BattleUnit, amount: int) -> int:
	return PlayerHp.to_points(amount) if to.is_commander else PlayerHp.to_hp(amount)
