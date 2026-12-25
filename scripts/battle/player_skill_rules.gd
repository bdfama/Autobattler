class_name PlayerSkillRules
extends RefCounted
## The signature skills of the Player (PlayerSkillEffect, numbers in its `values`): what waits or lasts for
## a turn, and the facts of a fight that the unlock goals count. One per BattleSim. No rng. The ultimates
## are in UltimateRules.
## Events `taunt_you` {on}, `banner` {cell, cells}, `mirror` {step: armed / returned, caster}, `form` {id, turns}.

## Reaches every cell from any aim.
const WHOLE_FIELD := 50.0
const BANNER_KEY := "banner"
const COME_AT_ME := "Come at Me"
## The card that takes the light form below this share of your HP when nobody chooses.
const SUN_BELOW := 0.45

## Come at Me works this turn.
var taunting := false
## Totality works this turn.
var wide := false
## Where the banner stands, NOWHERE without one.
var banner_cell := BattleSim.NOWHERE
var banner_cells: Array[Vector2i] = []

var _echo := false
var _taunt_effect: PlayerSkillEffect
var _taunt_level: int = 0
var _taunt_source: Dictionary = {}
var _banner_effect: PlayerSkillEffect
var _banner_source: Dictionary = {}
## The Mirror Moon that waits: {"percent", "element", "source"}; empty without one.
var _mirror: Dictionary = {}
## The enemy whose skill resolves without touching your side, and what goes back to it.
var _mirrored: BattleUnit
var _mirror_damage: float = 0.0
var _mirror_back: Array[Array] = []
var _row_element: int = -1
var _row_length: int = 0
var _rows: int = 0


static func effect_of(card: CardData) -> PlayerSkillEffect:
	for effect in card.effects:
		if effect is PlayerSkillEffect:
			return effect
	return null


static func mode_of(card: CardData) -> int:
	var effect := effect_of(card)
	return effect.mode if effect != null else -1


## The effect of an own skill works, while its card resolves.
func use(sim: BattleSim, effect: PlayerSkillEffect, level: int) -> void:
	match effect.mode:
		PlayerSkillEffect.Mode.WAR_HORN:
			var ready := callable_heroes(sim)
			var hero := sim._chosen if ready.has(sim._chosen) else most_missing(ready)
			if hero != null:
				ready_skill(sim, hero)
		PlayerSkillEffect.Mode.COME_AT_ME:
			taunting = true
			_taunt_effect = effect
			_taunt_level = level
			_taunt_source = sim.current_source()
			sim._emit("taunt_you", {"on": true})
		PlayerSkillEffect.Mode.BANNER:
			_plant(sim, effect)
		PlayerSkillEffect.Mode.MIRROR:
			_mirror = {"percent": effect.at("percent", level), "element": sim._current_element, "source": sim.current_source()}
			sim._emit("mirror", {"step": &"armed", "caster": ""})
		PlayerSkillEffect.Mode.ECHO:
			_echo = true
		PlayerSkillEffect.Mode.TOTALITY:
			wide = true


## Why an own skill would do nothing now; "" when it works.
func refusal(sim: BattleSim, card: CardData) -> String:
	match mode_of(card):
		PlayerSkillEffect.Mode.WAR_HORN:
			return "No hero to call" if callable_heroes(sim).is_empty() else ""
		PlayerSkillEffect.Mode.MIRROR:
			return "Already waiting" if is_mirror_up() else ""
		PlayerSkillEffect.Mode.BANNER:
			return "Already planted" if is_spent(card) else ""
	return ""


## A banner is planted once per fight: the skill charges no more.
func is_spent(card: CardData) -> bool:
	return banner_cell != BattleSim.NOWHERE and mode_of(card) == PlayerSkillEffect.Mode.BANNER


func on_tick(sim: BattleSim) -> void:
	_update_banner(sim)


## The turn is over: what holds for a turn stops.
func on_turn_end(sim: BattleSim) -> void:
	wide = false
	if taunting:
		taunting = false
		sim._emit("taunt_you", {"on": false})


# ---------------------------------------------------------------- Second Moon

func is_echo_armed() -> bool:
	return _echo


func take_echo() -> bool:
	var armed := _echo
	_echo = false
	return armed


# ---------------------------------------------------------------- War Horn

## Heroes whose next skill can be made ready: not the ones that hold or just played a card.
func callable_heroes(sim: BattleSim) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	result.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool:
		return not u.is_totem() and u.max_mana > 0 and u.mana < u.max_mana and not u.flags.has("wake") \
			and not sim._held.has(u) and not sim._casting.has(u) and not sim._is_jailed(u) and not sim.next_cast(u).is_empty()))
	return result


## The one that would wait longest, the first of equals.
static func most_missing(heroes: Array[BattleUnit]) -> BattleUnit:
	var best: BattleUnit = null
	for unit in heroes:
		if best == null or unit.max_mana - unit.mana > best.max_mana - best.mana:
			best = unit
	return best


## Fills its bar: a skill card at once with hold_skills, else it casts when the turn runs.
func ready_skill(sim: BattleSim, hero: BattleUnit) -> void:
	sim._fill(hero, hero.max_mana - hero.mana)


# ---------------------------------------------------------------- Come at Me

## Whether this enemy goes for You this turn, whatever it hunts. It strikes from where it stands, and its
## harmful skills come to You too.
func draws(unit: BattleUnit) -> bool:
	return taunting and unit.team == BattleSim.Team.ENEMY and not unit.summoned


## Whom a skill of `source` reaches of the `targets` of your side: You, once however many there were.
func aimed_at(sim: BattleSim, source: BattleUnit, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	if targets.is_empty() or not draws(source) or not sim.commander.is_alive():
		return targets
	return [sim.commander] as Array[BattleUnit]


## The share of a hit that still reaches You.
func strike_share() -> float:
	return 1.0 - _taunt_effect.at("less") / 100.0 if taunting else 1.0


## `amount` is the hit as it would hit a hero.
func strike_back(sim: BattleSim, source: BattleUnit, amount: float) -> void:
	if not source.is_alive():
		return
	var previous := sim._source
	sim._source = _taunt_source
	sim.lose_hp(source, roundi(amount * _taunt_effect.at("back", _taunt_level) / 100.0), COME_AT_ME, sim.commander)
	sim._source = previous


# ---------------------------------------------------------------- Dragon Banner

## The cells of the banner on `cell`, and how many heroes stand there.
func cells_around(sim: BattleSim, cell: Vector2i, reach: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			if sim.layout.has_cell(cell + Vector2i(dx, dy)):
				cells.append(cell + Vector2i(dx, dy))
	return cells


## The cell a banner aimed at `aim` lands on; NO_AIM picks the one that reaches most heroes, the most
## central of equals, always on your half. An aim may be anywhere on the board; NOWHERE off it.
func banner_spot(sim: BattleSim, card: CardData, aim: Vector2) -> Vector2i:
	if aim != BattleSim.NO_AIM:
		var cell := Vector2i(aim.round())
		return cell if sim.layout.has_cell(cell) else BattleSim.NOWHERE
	var reach := int(effect_of(card).at("reach"))
	var heroes := _bannered(sim)
	var best := BattleSim.NOWHERE
	var best_score: Array = []
	for y in range(BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT):
		for x in BattleSim.BOARD_WIDTH:
			var cell := Vector2i(x, y)
			if not sim.layout.has_cell(cell):
				continue
			var near := heroes.filter(func(u: BattleUnit) -> bool: return BattleSim.cells_apart(u.cell, cell) <= reach)
			var spread := 0
			for unit: BattleUnit in near:
				spread += BattleSim._distance_sq(unit.cell, cell)
			var score := [near.size(), -spread, -absi(x - BattleSim.BOARD_WIDTH / 2), -y]
			if best_score.is_empty() or score > best_score:
				best = cell
				best_score = score
	return best


func _bannered(sim: BattleSim) -> Array[BattleUnit]:
	var heroes: Array[BattleUnit] = []
	heroes.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))
	return heroes


func _plant(sim: BattleSim, effect: PlayerSkillEffect) -> void:
	if banner_cell != BattleSim.NOWHERE:
		return
	var cell := Vector2i(sim._aim.round())
	_banner_effect = effect
	_banner_source = sim.current_source()
	banner_cell = cell
	banner_cells = cells_around(sim, cell, int(effect.at("reach")))
	sim._emit("banner", {"cell": cell, "cells": banner_cells.duplicate()})
	_update_banner(sim)


## Heroes that walk in or out get and lose what the banner gives.
func _update_banner(sim: BattleSim) -> void:
	if banner_cell == BattleSim.NOWHERE or sim.finished:
		return
	for unit in _bannered(sim):
		var has := unit.mods.any(func(m: Dictionary) -> bool: return m["key"] == BANNER_KEY)
		var near := banner_cells.has(unit.cell)
		if near and not has:
			sim.cleanse(unit, 0, [BattleUnit.Status.STUN] as Array[int])
			var previous := sim._source
			sim._source = _banner_source
			sim.add_mod(unit, BANNER_KEY, {"speed": _banner_effect.at("attacks"), "unstoppable": 1.0}, 0.0)
			sim._source = previous
		elif has and not near:
			unit.mods = unit.mods.filter(func(m: Dictionary) -> bool: return m["key"] != BANNER_KEY)
			sim._refresh_mods(unit)


# ---------------------------------------------------------------- Mirror Moon

func is_mirror_up() -> bool:
	return not _mirror.is_empty()


## A skill of `caster` starts. With a Mirror Moon up nothing of it reaches your side until end_mirror().
## Only call it for a skill that would do something to your side.
func begin_mirror(sim: BattleSim, caster: BattleUnit) -> bool:
	if _mirror.is_empty() or _mirrored != null or caster.team != BattleSim.Team.ENEMY or sim.finished:
		return false
	_mirrored = caster
	_mirror_damage = 0.0
	_mirror_back.clear()
	return true


## Whether what the mirrored skill does to `target` has to be stopped.
func mirrors(sim: BattleSim, target: BattleUnit) -> bool:
	return _mirrored != null and sim._caster == _mirrored and target.team == BattleSim.Team.PLAYER


## A curse, a stolen recipe and the like: nothing of it happens.
func stops_skill() -> bool:
	return _mirrored != null


## A hit of the mirrored skill, in the size it would have on a hero.
func note_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float) -> void:
	_mirror_damage += full_hit(sim, source, target, amount, false)


## Something harmful of the mirrored skill: [kind, what, amount, ...], see _put_back(). What several of you
## would get comes back once, in its largest amount.
func note_back(entry: Array) -> void:
	for known in _mirror_back:
		if known[0] == entry[0] and known[1] == entry[1]:
			if known[2] is float and entry[2] > known[2]:
				known[2] = entry[2]
			return
	_mirror_back.append(entry)


func _put_back(sim: BattleSim, caster: BattleUnit, entry: Array) -> void:
	match entry[0]:
		&"status":
			sim.add_status(caster, entry[1], int(entry[2]))
		&"stun":
			sim.stun(caster, int(entry[2]))
		&"mod":
			sim.add_mod(caster, entry[1], entry[2], entry[3], entry[4])
		&"drain":
			sim.drain_mana(caster, int(entry[2]))
		&"corrupt":
			sim.corrupt(caster, int(entry[2]))


## The hit without the smaller share that You take of all enemy hits.
static func full_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float, basic: bool) -> float:
	var damage := EnemyPlans.hit(sim, source, target, amount, basic)
	return damage / sim.damage_taken if target.is_commander and sim.damage_taken > 0.0 else float(damage)


## The skill is over: it hits its caster, and its debuffs land there. A skill without damage counts as one
## attack. No Block stops it and none is used.
func end_mirror(sim: BattleSim) -> void:
	var caster := _mirrored
	var mirror := _mirror
	_mirrored = null
	_mirror = {}
	sim._emit("mirror", {"step": &"returned", "caster": caster.id})
	if sim.finished or not caster.is_alive():
		return
	var fields: Array[String] = ["_current_element", "_magic", "_caster", "_source", "_spell", "_aim", "_chosen", "_reacting",
		"_in_skill", "_stopped", "_repeat_factor"]
	var saved := fields.map(func(field: String) -> Variant: return sim.get(field))
	sim._current_element = mirror["element"]
	sim._magic = true
	sim._caster = sim.commander
	sim._source = mirror["source"]
	sim._spell = {}
	sim._aim = BattleSim.NO_AIM
	sim._chosen = null
	sim._reacting = false
	sim._in_skill = false
	sim._stopped = {}
	sim._repeat_factor = 1.0
	var base := _mirror_damage if _mirror_damage > 0.0 else float(caster.attack)
	sim.deal_damage(sim.commander, caster, base * mirror["percent"] / 100.0, false, {"pierce": 100})
	for entry in _mirror_back:
		if not sim.finished and caster.is_alive():
			_put_back(sim, caster, entry)
	_mirror_back.clear()
	for i in fields.size():
		sim.set(fields[i], saved[i])


# ---------------------------------------------------------------- Eclipse Form

## The form nobody chose: the one that takes less damage while You are low, else the other.
static func auto_choice(sim: BattleSim, choices: Array[CardData]) -> int:
	var low := sim.commander.hp < sim.commander.max_hp * SUN_BELOW
	for i in choices.size():
		var guards := choices[i].effects.any(func(e: Effect) -> bool: return e is StatModEffect and e.stats.has("taken"))
		if guards == low:
			return i
	return 0


## Turns the form of a card lasts.
static func form_turns(card: CardInstance) -> float:
	for effect in card.data.effects:
		if effect is StatModEffect:
			return effect.get_turns(card.effect_level() - 1)
	return 0.0


# ---------------------------------------------------------------- unlock goals

## Three hand spells of one element in a row make a row; a fourth starts counting again.
func count_spell(element: int) -> void:
	_row_length = _row_length + 1 if element == _row_element else 1
	_row_element = element
	if _row_length == 3:
		_rows += 1
		_row_length = 0


func unlock_facts(sim: BattleSim) -> Dictionary:
	var placed := 0
	var alive := 0
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and not unit.is_commander and not unit.summoned:
			placed += 1
			if unit.is_alive():
				alive += 1
	var facts := {"won": sim.finished and sim.winner == "player", "heroes_placed": placed, "heroes_alive": alive,
		"heroes_lost": placed - alive, "your_hp": PlayerHp.to_hp(sim.commander.hp), "element_rows": _rows,
		"gold": sim.gold_earned()}
	facts.merge(sim.counts.totals(sim))
	return facts
