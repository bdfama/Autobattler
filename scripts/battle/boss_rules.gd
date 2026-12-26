class_name BossRules
extends RefCounted
## The one rule of a boss in a fight (BossRuleData, in the form of this act); null without one.
## No rng. BattleSim calls the hooks; the Mult side (chain limit, what a break keeps) lives in
## TeamMult. Event `boss_rule` {id, step, unit, ...}: bite {healed, eaten}, choke,
## hand_open / hand_close {element}, strike, dizzy,
## grow {gains} (BossGrowth).

var data: BossRuleData
## The unit the rule belongs to.
var boss: BattleUnit

var _turn_ticks: int = 50
var _act: int = 1
var _bites: int = 0
## The tick its round began.
var _from: int = 0
## Hands still closed, and the element that opened each open one (oldest first; NEUTRAL = a Detonate).
var _closed: int = 0
var _open: Array[int] = []
## The boss uses its skill as soon as it can.
var _strike: bool = false


static func create(sim: BattleSim, encounter: EncounterData, act: int) -> BossRules:
	if encounter.rule == null or encounter.enemies.is_empty() or encounter.enemies[0] == null:
		return null
	for unit in sim.units:
		if unit.team == BattleSim.Team.ENEMY and unit.is_alive() and unit.data == encounter.enemies[0].unit:
			var rules := BossRules.new()
			rules._setup(sim, encounter.rule, unit, act)
			return rules
	return null


func _setup(sim: BattleSim, p_data: BossRuleData, unit: BattleUnit, act: int) -> void:
	data = p_data
	boss = unit
	_act = act
	_turn_ticks = sim.turn_ticks()
	_from = sim.round_start_tick
	var form := BossRuleData.form_of(act)
	boss.max_hp = maxi(int(round(boss.max_hp * data.hp_factors[form])), 1)
	boss.hp = boss.max_hp
	boss.attack = maxi(int(round(boss.attack * data.attack_factors[form])), 1)
	match data.id:
		&"six_hands":
			_closed = int(value("hands"))
		&"dizzying_dust":
			sim.mult.chain_limit = int(value("cards"))
			sim.mult.break_keeps = value("keep") / 100.0


func value(key: String) -> float:
	return data.value(key, _act)


func on_tick(sim: BattleSim) -> void:
	if not boss.is_alive() or sim.finished:
		return
	if data.id == &"devour" and (sim.tick - _from) % _bite_ticks() == 0:
		_bite(sim)
	if _strike and sim.can_act(boss):
		_strike = false
		_emit(sim, &"strike")
		sim.cast_all(boss)


## A turn starts to be planned.
func on_turn(sim: BattleSim) -> void:
	BossGrowth.on_turn(self, sim)


## You played a card; the Mult already counted it, its effects still have to come.
func on_card(sim: BattleSim, element: int, type: int) -> void:
	if not boss.is_alive():
		return
	match data.id:
		&"six_hands":
			_open_hand(sim, element, type == CardData.ComboType.DETONATE)
		&"fair_duel":
			if sim.mult.broke and value("strikes") > 0.0:
				_strike = true
				EnemyPlans.draw_targets_of(sim, boss) # So that the player sees whom it hits.
		&"dizzying_dust":
			if type == CardData.ComboType.CHAIN and element != CardData.Element.NEUTRAL:
				_dizzy(sim)


## A unit used its ability.
func on_cast(sim: BattleSim, unit: BattleUnit) -> void:
	if unit == boss:
		BossGrowth.on_cast(self, sim)
	if unit != boss or value("closes") <= 0.0 or _open.is_empty():
		return
	var element: int = _open.pop_front()
	_closed += 1
	_emit(sim, &"hand_close", {"element": element})


## What the damage `source` deals is multiplied by. The attack stat already has its own factor of the form.
func damage_factor(sim: BattleSim, source: BattleUnit, basic_attack: bool) -> float:
	if source != boss:
		return 1.0
	var own_skill := sim.boss_skills != null and sim.boss_skills.casting
	var factor := 1.0 if basic_attack or own_skill else data.skill_factors[BossRuleData.form_of(_act)]
	match data.id:
		&"devour":
			factor *= 1.0 + _bites * value("strength") / 100.0
		&"fair_duel":
			factor *= duel_factor(sim)
	return factor


## `unit` is the boss and uses its skill as soon as this turn runs, whatever its bar says.
func strikes_now(unit: BattleUnit) -> bool:
	return _strike and unit == boss


func duel_factor(sim: BattleSim) -> float:
	return minf(1.0 + (sim.mult.value() - 1.0) * value("share") / 100.0, value("cap"))


## What is left of damage to `target`.
func incoming(target: BattleUnit, amount: int) -> int:
	if target != boss or _closed <= 0 or amount <= 0:
		return amount
	return maxi(int(round(amount * (1.0 - _closed * value("block") / 100.0))), 1)


func closed_hands() -> int:
	return _closed


## Whether a Detonate now answers the rule, however low the Mult is.
func wants_detonate(sim: BattleSim) -> bool:
	match data.id:
		&"devour":
			# The bite comes at the end of this turn.
			return not _would_choke(sim) and _ticks_left(sim) <= sim.turn_ticks()
		&"dizzying_dust":
			return sim.mult.streak >= int(value("cards"))
	return false


## For the screen: {id, name, text, boss (unit id)} and what this rule counts.
func status(sim: BattleSim) -> Dictionary:
	var row := {"id": data.id, "name": data.display_name, "text": data.text(_act), "boss": boss.id}
	match data.id:
		&"devour":
			row["turns_left"] = ceili(_ticks_left(sim) / float(sim.turn_ticks()))
			row["would_choke"] = _would_choke(sim)
		&"six_hands":
			row["hands"] = int(value("hands"))
			row["closed"] = _closed
			row["elements"] = _open.duplicate()
		&"fair_duel":
			row["factor"] = duel_factor(sim)
			row["cap"] = value("cap")
		&"dizzying_dust":
			row["count"] = sim.mult.streak
			row["cards"] = int(value("cards"))
			row["next"] = BossGrowth.gains(self)
			row["burn"] = BossGrowth.burn(self)
	return row


func _bite_ticks() -> int:
	return roundi(value("turns") * _turn_ticks)


func _ticks_left(sim: BattleSim) -> int:
	return _bite_ticks() - (sim.tick - _from) % _bite_ticks()


func _would_choke(sim: BattleSim) -> bool:
	return 1.0 + sim.mult.order_gain() < value("floor") - 0.0001


func _bite(sim: BattleSim) -> void:
	if _would_choke(sim):
		_choke(sim)
		return
	var eaten := sim.mult.order_gain() * value("eaten") / 100.0
	sim.mult.eat(eaten)
	_bites += 1
	var before := boss.hp
	sim.heal(boss, int(round(boss.max_hp * value("heal") / 100.0)), boss)
	_emit(sim, &"bite", {"healed": boss.hp - before, "eaten": eaten})


## Always the full time: his own doing, so the short stuns of bosses and the immunity don't count.
func _choke(sim: BattleSim) -> void:
	var turns := value("stun")
	boss.stun_ticks = maxi(boss.stun_ticks, sim.ticks(turns))
	boss.statuses[BattleUnit.Status.STUN] = ceili(turns)
	sim._emit("status", {"target": boss.id, "status": BattleUnit.STATUS_NAMES[BattleUnit.Status.STUN],
		"stacks": turns, "text": boss.status_text()})
	_emit(sim, &"choke")
	if sim.boss_skills != null:
		sim.boss_skills.spit_back(sim)


## One hand per card: for an element no open hand holds, or for a Detonate.
func _open_hand(sim: BattleSim, element: int, detonate: bool) -> void:
	var fresh := element != CardData.Element.NEUTRAL and element not in _open
	if _closed <= 0 or not (fresh or detonate):
		return
	_closed -= 1
	_open.append(element if fresh else CardData.Element.NEUTRAL)
	_emit(sim, &"hand_open", {"element": _open.back()})


func _dizzy(sim: BattleSim) -> void:
	var limit := int(value("cards"))
	if sim.mult.streak == limit:
		_emit(sim, &"dizzy")
	var poison := int(value("poison"))
	if sim.mult.streak <= limit or poison <= 0:
		return
	sim.add_status(sim.commander, BattleUnit.Status.POISON, poison)


func _emit(sim: BattleSim, step: StringName, extra: Dictionary = {}) -> void:
	var event := {"id": data.id, "step": step, "unit": boss.id}
	event.merge(extra)
	sim._emit("boss_rule", event)
