class_name RelicRules
extends RefCounted
## The rules of the active RuleRelicEffects in one fight. BattleSim calls the hooks below; it
## is always passed in, so the two hold no reference cycle. Stat changes are summed per unit
## into BattleUnit.bonus and refreshed every second and when something changes.
##
## who:  all (heroes and You) | heroes | enemies | class:N | element:N | type:N | front | back |
##       merged | pure | alone | mono | purist | led | column, joined with "&".
## when: always | opening (first 10 s) | late (after that) | healthy | hurt (half HP) | grow
##       (times the stacks) | stacked (with at least one stack).
## stat: str crit (points) | block (Block, whole part, given once when it starts to count) |
##       hp speed dealt:N basic taken taken:N steal heal heal:N healed react status:N
##       regenp mregen (%) | regen (% HP per second) | smana (points) | maxmana (%).

const NEVER := 1 << 30
const MAX_STEAL := 30.0
const YOU_STEAL := 1.0 / 3.0 ## You deal so much alone that full lifesteal can't be beaten.
const MAX_REDUCTION := -50.0
const FIELDS: Array[String] = ["str", "crit"]
const DEBUFFS: Array[int] = [BattleUnit.Status.BURN, BattleUnit.Status.POISON, BattleUnit.Status.WEAK,
	BattleUnit.Status.STUN, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE]

var opening_end: int = roundi(BattleSim.OPENING_TURNS * GameRules.TURN_SECONDS * BattleSim.TICKS_PER_SECOND)
var _rules: Dictionary = {} ## rule -> values
var _relic_of: Dictionary = {} ## rule -> RelicData
var _mods: Array[Dictionary] = [] ## {"who", "when", "stat", "amount", "stacks"}
var _timed: Array[Dictionary] = [] ## {"unit", "stat", "amount", "until"}
var _echoes: Array[Dictionary] = []
var _once: Dictionary = {}
var _was_opening: bool = true
var _deaths: int = 0
var _fused_hero: CardInstance ## The hero that Forced Fusion made.
var _started: bool = false ## The fight runs: "block" stats may be handed out.
var _busy: bool = false ## A rule is dealing damage: it sets off no other rules.
var _stat_relic: Dictionary = {} ## Stat -> the relic whose `mods` change it.


## Null when no relic needs it, so fights without these relics cost nothing.
static func create(relics: Array[RelicData], stacks: Dictionary, rng: RandomNumberGenerator, pool: Array[RelicData] = []) -> RelicRules:
	var result := RelicRules.new()
	var anvil := 0.0
	for relic in relics:
		for effect in relic.effects:
			if effect is RuleRelicEffect and effect.rule == &"anvil":
				anvil = effect.values["boost"]
	var found := false
	var dice := 0
	for relic in relics:
		for effect in relic.effects:
			if effect is RuleRelicEffect:
				found = true
				result._add(relic, effect, int(stacks.get(relic.id, 0)), anvil if relic.rarity == CardData.Rarity.COMMON else 0.0, false)
				if effect.rule == &"dice":
					dice = int(effect.values["count"])
	var options: Array[RelicData] = []
	if dice > 0:
		for relic in pool:
			if not relics.has(relic) and relic.effects.any(func(e: RelicEffect) -> bool: return e is RuleRelicEffect and e.on_dice):
				options.append(relic)
	for _roll in mini(dice, options.size()):
		var relic: RelicData = options.pop_at(rng.randi_range(0, options.size() - 1))
		result.rolled.append(relic)
		for effect in relic.effects:
			result._add(relic, effect as RuleRelicEffect, 0, 0.0, true)
	return result if found else null


var elements := ElementRelics.new()
## Relics The Rulebreaker's Dice picked for this fight.
var rolled: Array[RelicData] = []


func _add(relic: RelicData, effect: RuleRelicEffect, stacks: int, boost: float, free: bool) -> void:
	var values := {}
	for key: String in effect.values:
		var cost := key.begins_with("cost_")
		if cost and free:
			continue
		values[key] = float(effect.values[key]) * (1.0 if cost or key == "every" else 1.0 + boost / 100.0)
	if effect.rule != &"":
		_rules[effect.rule] = values
		_relic_of[effect.rule] = relic
	for mod in effect.mods:
		var key: String = mod["value"]
		var amount: float = values.get(key.trim_prefix("-"), 0.0)
		if amount != 0.0:
			_stat_relic[mod["stat"]] = relic
			_mods.append({"who": mod["who"], "when": mod["when"], "stat": mod["stat"],
				"amount": -amount if key.begins_with("-") else amount, "stacks": stacks})


func has(rule: StringName) -> bool:
	return _rules.has(rule)


func val(rule: StringName, key: String) -> float:
	return _rules[rule].get(key, 0.0)


func is_opening(sim: BattleSim) -> bool:
	return not has(&"chrono_skip") and sim.tick < opening_end


func relic_of(rule: StringName) -> RelicData:
	return _relic_of[rule]


func flash(sim: BattleSim, rule: StringName) -> void:
	_flash(sim, rule)


func _flash(sim: BattleSim, rule: StringName) -> void:
	if _ready_for(sim, "flash" + rule, 0.2):
		sim.report_relic(_relic_of[rule])


## Books what follows on the relic of `rule` (BattleSim.source_stats()).
func _as(sim: BattleSim, rule: StringName) -> Dictionary:
	return sim.use_relic(_relic_of.get(rule))


## Where a bonus of one of these stats comes from: a timed one of a rule, else a relic mod.
func stat_source(sim: BattleSim, unit: BattleUnit, stats: Array[String]) -> Dictionary:
	for entry in _timed:
		if entry["unit"] == unit and entry["stat"] in stats and not entry["source"].is_empty():
			return entry["source"]
	for stat in stats:
		if _stat_relic.has(stat):
			var previous := sim.use_relic(_stat_relic[stat])
			var found := sim.current_source()
			sim.restore_source(previous)
			return found
	return {}


## False when it is still on cooldown for this unit (or the whole fight with NEVER).
func _ready_for(sim: BattleSim, key: String, turns: float) -> bool:
	if sim.tick < int(_once.get(key, 0)):
		return false
	_once[key] = NEVER if turns < 0.0 else sim.tick + sim.ticks(turns)
	return true


# ---------------------------------------------------------------- before the fight

## Forced Fusion: the first Nature and Mech hero that are not merged fight as one.
func fuse(heroes: Array) -> Array:
	if not has(&"forced_fusion"):
		return heroes
	var nature: Dictionary = {}
	var mech: Dictionary = {}
	for entry: Dictionary in heroes:
		var hero: CardInstance = entry["card"]
		if hero.origin == CardInstance.Origin.NATURE and nature.is_empty():
			nature = entry
		elif hero.origin == CardInstance.Origin.MECH and mech.is_empty():
			mech = entry
	if nature.is_empty() or mech.is_empty():
		return heroes
	var keep := nature
	var other := mech
	if (mech["card"] as CardInstance).level > (nature["card"] as CardInstance).level:
		keep = mech
		other = nature
	var hero: CardInstance = keep["card"]
	_fused_hero = hero
	var fused := CardInstance.new(hero.data, hero.level)
	fused.origin = CardInstance.Origin.HYBRID
	fused.items = hero.items
	fused.perks = hero.perks
	fused.wound = hero.wound
	fused.scars = hero.scars
	fused.skill_picks = hero.skill_picks.duplicate()
	fused.part = (other["card"] as CardInstance).data
	fused.part_level = (other["card"] as CardInstance).level
	var result: Array = []
	for entry: Dictionary in heroes:
		if entry == keep:
			result.append({"card": hero, "cell": entry["cell"], "build": fused})
		elif entry != other:
			result.append(entry)
	return result


## Units are built: remember their base values and apply everything that works all fight.
func setup(sim: BattleSim) -> void:
	for unit in sim.units:
		if unit.is_totem():
			unit.flags["zone"] = -1
	var team := _heroes(sim)
	for unit in team:
		var zone := BattleSim.zone_of_row(unit.cell.y)
		unit.flags["zone"] = zone
		unit.flags["alone"] = not team.any(func(u: BattleUnit) -> bool: return u != unit and sim.cells_apart(u.cell, unit.cell) <= 1)
		unit.flags["led"] = team.any(func(u: BattleUnit) -> bool: return u.cell == unit.cell + Vector2i(0, 1))
		unit.flags["column"] = team.any(func(u: BattleUnit) -> bool: return u != unit and u.cell.x == unit.cell.x)
	var mono := team.size() > 1 and _one_element(team)
	var merged := team.any(func(u: BattleUnit) -> bool: return u.is_merged())
	for unit in team:
		unit.flags["mono"] = mono
		unit.flags["purist"] = not merged
		_setup_hero(sim, unit)
	if has(&"rearguard"):
		var empty := 0
		for x in BattleSim.BOARD_WIDTH:
			empty += int(sim.layout.has_cell(Vector2i(x, BattleSim.PLAYER_FIRST_ROW)) and not team.any(func(u: BattleUnit) -> bool: return u.cell == Vector2i(x, BattleSim.PLAYER_FIRST_ROW)))
		for unit in team:
			if unit.flags["zone"] == UnitData.Zone.BACK:
				_timed.append({"unit": unit, "source": {}, "stat": "str", "amount": empty * val(&"rearguard", "strength"), "until": NEVER})
				_timed.append({"unit": unit, "source": {}, "stat": "crit", "amount": empty * val(&"rearguard", "crit"), "until": NEVER})
	refresh(sim)
	for unit in team + ([sim.commander] as Array[BattleUnit]):
		var share := float(unit.hp) / unit.max_hp
		var factor := maxf(1.0 + unit.bonus_of("hp") / 100.0, 0.4)
		if factor != 1.0:
			unit.max_hp = maxi(int(round(unit.max_hp * factor)), 1)
			unit.hp = clampi(int(round(unit.max_hp * share)), 1, unit.max_hp)
		if unit.max_mana > 0:
			unit.charge_factor *= maxf(1.0 + unit.bonus_of("maxmana") / 100.0, 0.1)
			sim.set_bar(unit)
			unit.mana = clampi(unit.mana + GameRules.charge_share(int(unit.bonus_of("smana"))), 0, unit.max_mana - 1)
	if has(&"domino"):
		for unit in team:
			if unit.flags["led"] and unit.max_mana > 0 and not sim.is_silenced(unit):
				for other in team:
					if other.cell == unit.cell + Vector2i(0, 1):
						unit.mana = mini(unit.mana + int(other.mana * val(&"domino", "mana") / 100.0), unit.max_mana - 1)


## Companions stand nowhere, so no rule about places fits them. Their charge is not touched.
func setup_companions(sim: BattleSim) -> void:
	var team := sim.companions
	var mono := team.size() > 1 and _one_element(team)
	var merged := team.any(func(u: BattleUnit) -> bool: return u.is_merged())
	for unit in team:
		unit.flags.merge({"zone": -1, "alone": false, "led": false, "column": false, "mono": mono, "purist": not merged})
		_setup_hero(sim, unit)
		_refresh_unit(sim, unit)
		# Some classes draw their skill power from HP.
		unit.max_hp = maxi(int(round(unit.max_hp * maxf(1.0 + unit.bonus_of("hp") / 100.0, 0.4))), 1)
		unit.hp = unit.max_hp


func _setup_hero(_sim: BattleSim, unit: BattleUnit) -> void:
	if _fused_hero != null and unit.card == _fused_hero:
		for stat: String in ["hp", "str"]:
			_timed.append({"unit": unit, "source": {}, "stat": stat, "amount": val(&"forced_fusion", "power"), "until": NEVER})
	if has(&"stat_swap"):
		unit.strength += int(round(unit.attack * BattleUnit.POINTS_PER_FLAT * val(&"stat_swap", "share") / 100.0))
	if has(&"zero_mana"):
		unit.max_mana = 0
		unit.mana = 0
		unit.hero_skills.clear()
		unit.skill_casts.clear()
		unit.part_ability = {}
		unit.ability_effects = []
	if has(&"mirror_grid") and unit.flags["zone"] == UnitData.Zone.FRONT:
		unit.attack_range = maxi(unit.attack_range, int(val(&"mirror_grid", "range")))
	if unit.kit:
		_kit_skills(unit)
		return
	if has(&"extra_skill") and unit.level >= 3 and unit.data.hero_class != null and not unit.hero_skills.is_empty():
		var used: Array = unit.hero_skills.filter(func(s: Dictionary) -> bool: return not s["part"]).map(func(s: Dictionary) -> int: return s["index"])
		for index in HeroSkill.choices(unit.level):
			if not used.has(index):
				unit.hero_skills.append({"unit": unit.data, "index": index, "part": false})
				break
	if has(&"minimalist") and unit.hero_skills.size() > 1:
		# The hero's own first skill: not the fusion skill or one of the merged-in hero.
		unit.hero_skills.assign(unit.hero_skills.filter(
			func(s: Dictionary) -> bool: return not s["part"] and not s.has("fusion")).slice(0, 1))


## A hero with SKILLs of its own choice: one more of its class, or only the first.
func _kit_skills(unit: BattleUnit) -> void:
	if unit.hero_skills.is_empty():
		return
	unit.charge_rate /= unit.hero_skills.size()
	if has(&"extra_skill") and unit.level >= HeroMoveData.LEVELS:
		for move: HeroMoveData in HeroMoveData.skills_of(unit.data.unit_class):
			if not unit.hero_skills.any(func(s: Dictionary) -> bool: return s["fusion"] == move):
				unit.hero_skills.append({"unit": unit.data, "index": -1, "part": false, "fusion": move})
				break
	if has(&"minimalist"):
		unit.hero_skills.resize(1)
	unit.charge_rate *= unit.hero_skills.size()


## What a unit without the fight around it matches: used for offers in RunState too.
static func fits(card: CardInstance, who: String) -> bool:
	for word in who.split("&", false):
		var number := int(word.get_slice(":", 1))
		match word.get_slice(":", 0):
			"class":
				if card.data.unit.unit_class != number:
					return false
			"element":
				if card.defense_element() != number:
					return false
			"type":
				if card.origin != number and card.origin != CardInstance.Origin.HYBRID:
					return false
			"merged":
				if card.part == null:
					return false
	return true


func _matches(unit: BattleUnit, who: String) -> bool:
	if who == "enemies":
		return unit.team == BattleSim.Team.ENEMY
	if unit.team != BattleSim.Team.PLAYER:
		return false
	if who == "all":
		return true
	if unit.is_commander or unit.is_totem():
		return false
	for word in who.split("&", false):
		var number := int(word.get_slice(":", 1))
		var ok := true
		match word.get_slice(":", 0):
			"class":
				ok = unit.data.unit_class == number
			"element":
				ok = unit.defense_element() == number
			"type":
				ok = is_type(unit, number)
			"front":
				ok = unit.flags["zone"] == UnitData.Zone.FRONT
			"back":
				ok = unit.flags["zone"] == UnitData.Zone.BACK
			"merged":
				ok = unit.is_merged()
			"pure":
				ok = not unit.is_merged()
			"alone", "mono", "purist", "led", "column":
				ok = unit.flags[word]
		if not ok:
			return false
	return true


## Every hero counts as one same element; merged heroes are neutral and have none.
func _one_element(team: Array) -> bool:
	return team.all(func(u: BattleUnit) -> bool: return u.defense_element() != CardData.Element.NEUTRAL \
		and u.defense_element() == team[0].defense_element())


## Merged heroes are both; Living Chassis makes everyone both.
func is_type(unit: BattleUnit, type: int) -> bool:
	return has(&"living_chassis") or unit.is_merged() or (unit.data.hero_type if unit.data != null else 0) == type


## The living heroes on the board; totems are none.
func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem())


# ---------------------------------------------------------------- stats

## Recalculates the bonuses of every living unit and applies the difference.
func refresh(sim: BattleSim) -> void:
	for unit in sim.units:
		if unit.is_alive():
			_refresh_unit(sim, unit)
	for unit in sim.companions:
		_refresh_unit(sim, unit)
	if sim.commander.is_alive():
		_refresh_unit(sim, sim.commander)


func _refresh_unit(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.summoned:
		return
	var total := {}
	var opening := is_opening(sim)
	var opening_speed := 0.0
	for mod in _mods:
		if not _matches(unit, mod["who"]):
			continue
		var amount: float = mod["amount"]
		if mod["when"] == "opening" and mod["stat"] == "speed" and amount > 0.0:
			opening_speed += amount
		match mod["when"]:
			"opening":
				if not opening:
					continue
			"late":
				if opening:
					continue
			"healthy":
				if unit.hp * 2 < unit.max_hp:
					continue
			"hurt":
				if unit.hp * 2 >= unit.max_hp:
					continue
			"grow":
				amount *= int(mod["stacks"])
			"stacked":
				if int(mod["stacks"]) == 0:
					continue
		_sum(total, mod["stat"], amount)
	for entry in _timed:
		if entry["unit"] == unit and sim.tick < entry["until"]:
			_sum(total, entry["stat"], entry["amount"])
	if unit.team == BattleSim.Team.PLAYER:
		_special_stats(sim, unit, total, opening, opening_speed)
	unit.bonus = total
	for stat in FIELDS:
		var value := int(round(float(total.get(stat, 0.0))))
		var change := value - int(unit.bonus_applied.get(stat, 0))
		if change == 0:
			continue
		unit.bonus_applied[stat] = value
		match stat:
			"str":
				unit.strength += change
			"crit":
				unit.crit_chance += change
	_give_block(sim, unit)


## "block" is Block (the whole part) that is handed out once, when it starts to count.
func _give_block(sim: BattleSim, unit: BattleUnit) -> void:
	if not _started or unit.companion:
		return
	var whole := int(float(unit.bonus.get("block", 0.0)) + 0.001)
	var more := whole - int(unit.bonus_applied.get("block", 0))
	if more <= 0:
		return
	unit.bonus_applied["block"] = whole
	var previous_source := sim._source
	var source := stat_source(sim, unit, ["block"] as Array[String])
	if not source.is_empty():
		sim._source = source
	for i in more:
		sim.gain_block(unit)
	sim._source = previous_source


func _sum(total: Dictionary, stat: String, amount: float) -> void:
	total[stat] = float(total.get(stat, 0.0)) + amount


func _special_stats(sim: BattleSim, unit: BattleUnit, total: Dictionary, opening: bool, opening_speed: float) -> void:
	if has(&"singularity") and not opening:
		_sum(total, "block", 1.0 if opening_speed > 0.0 else 0.0)
		_sum(total, "mregen", opening_speed * val(&"singularity", "convert"))
	if has(&"metronome"):
		if sim.turn % 2 == 0:
			_sum(total, "str", val(&"metronome", "strength"))
		else:
			_sum(total, "taken", -val(&"metronome", "taken"))
	if has(&"martyr"):
		_sum(total, "str", _deaths * val(&"martyr", "strength"))
		_sum(total, "crit", _deaths * val(&"martyr", "crit"))
	if has(&"toxic_asset"):
		var count := 0
		for status in DEBUFFS:
			count += int(unit.get_status(status) > 0)
		_sum(total, "str", count * val(&"toxic_asset", "strength"))
		_sum(total, "steal", count * val(&"toxic_asset", "steal"))
	if has(&"shield_sword") and unit.block > 0:
		_sum(total, "str", unit.block * val(&"shield_sword", "share"))
	if unit.card != null and unit.card.scars > 0 and has(&"veteran"):
		_sum(total, "block", val(&"veteran", "block"))
		_sum(total, "hp", unit.card.scars * val(&"veteran", "hp"))
	if has(&"sunset") and not opening and not unit.is_commander:
		var crit := unit.crit_chance - int(unit.bonus_applied.get("crit", 0)) + float(total.get("crit", 0.0))
		_sum(total, "crit", -crit)
		_sum(total, "str", crit * val(&"sunset", "strength"))
		_sum(total, "block", val(&"sunset", "block"))


func add_timed(sim: BattleSim, unit: BattleUnit, stat: String, amount: float, turns: float) -> void:
	_timed.append({"unit": unit, "stat": stat, "amount": amount, "source": sim.current_source(),
		"until": NEVER if turns < 0.0 else sim.tick + sim.ticks(turns)})
	_refresh_unit(sim, unit)


# ---------------------------------------------------------------- during the fight

func on_start(sim: BattleSim) -> void:
	elements.on_start(sim, self)
	_started = true
	opening_end = sim.ticks(BattleSim.OPENING_TURNS)
	refresh(sim)
	var team := _heroes(sim)
	for relic in rolled:
		sim.report_relic(relic)
	if has(&"slow_motion"):
		_flash(sim, &"slow_motion")
	if has(&"tether") and team.size() > 1:
		var strong := team[0]
		var weak := team[0]
		for unit in team:
			if unit.hp > strong.hp:
				strong = unit
			if unit.hp < weak.hp:
				weak = unit
		if strong != weak:
			_once["strong"] = strong.id
			_once["weak"] = weak.id
	if has(&"glass_shield"):
		var as_glass_shield := _as(sim, &"glass_shield")
		for unit in team:
			sim.gain_block(unit)
			unit.flags["glass"] = unit.block > 0
		sim.restore_source(as_glass_shield)
		_flash(sim, &"glass_shield")
	if has(&"shield_sword"):
		var as_shield_sword := _as(sim, &"shield_sword")
		for unit in team:
			sim.gain_block(unit)
		sim.restore_source(as_shield_sword)
	if has(&"hibernation") and team.size() > 1:
		var sleeper := team[0]
		for unit in team:
			if unit.max_hp < sleeper.max_hp:
				sleeper = unit
		sleeper.flags["sleep"] = true
		_encase(sim, sleeper, val(&"hibernation", "turns"))
		_flash(sim, &"hibernation")
	if has(&"bio_overclock"):
		for unit in team:
			if unit.is_merged():
				var as_bio_overclock := _as(sim, &"bio_overclock")
				sim.heal(unit, roundi(unit.max_hp * val(&"bio_overclock", "heal") / 100.0), unit)
				sim.restore_source(as_bio_overclock)
				for foe in _near(sim, unit, 3):
					sim.add_status(foe, BattleUnit.Status.WEAK, 1)
				_flash(sim, &"bio_overclock")


## Which heroes jump at the start (assassins keep jumping, see BattleSim._hunt).
func jumps(unit: BattleUnit) -> bool:
	if has(&"flanking") and unit.data.unit_class == UnitData.UnitClass.WARRIOR:
		unit.flags["flank"] = true
		return true
	return unit.data.unit_class == UnitData.UnitClass.ASSASSIN and val_or(&"anchor_vine", "cost_no_jump") == 0.0


func val_or(rule: StringName, key: String) -> float:
	return val(rule, key) if has(rule) else 0.0


func after_jump(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.flags.has("flank") and val(&"flanking", "cost_taken") > 0.0:
		add_timed(sim, unit, "taken", val(&"flanking", "cost_taken"), 1.0)


## Runs at the start of every tick.
func on_tick(sim: BattleSim) -> void:
	var opening := is_opening(sim)
	if _was_opening and not opening:
		_was_opening = false
		_on_late(sim)
		refresh(sim)
	for unit in _heroes(sim):
		if unit.flags.has("wake") and sim.tick >= unit.flags["wake"]:
			unit.flags.erase("wake")
			_wake(sim, unit)
	for echo in _echoes.duplicate():
		if sim.tick >= echo["tick"]:
			_echoes.erase(echo)
			var unit: BattleUnit = echo["unit"]
			if unit.is_alive() and not sim.finished:
				_busy = true
				sim.cast_hero_skill(unit, echo["skill"], echo["strength"])
				_busy = false
				_flash(sim, echo["rule"])
	# Stats that follow the fight; what runs out with the turn waits for on_turn_end.
	if sim.tick % BattleSim.TICKS_PER_SECOND == 0 and sim.tick % sim.turn_ticks() != 0 and not sim.finished:
		_expire_timed(sim)


## The opening is over.
func _on_late(sim: BattleSim) -> void:
	var team := _heroes(sim)
	if has(&"borrowed_time"):
		for unit in team:
			var loss := roundi(unit.max_hp * val(&"borrowed_time", "cost_hp") / 100.0)
			unit.flags["no_heal"] = sim.tick + sim.ticks(val(&"borrowed_time", "cost_turns"))
			if loss > 0:
				sim.lose_hp(unit, loss, "Borrowed time")
		_flash(sim, &"borrowed_time")
	if has(&"adrenaline") and not _once.has("opening_kill") and val(&"adrenaline", "cost_weak") > 0.0:
		for unit in team:
			sim.add_status(unit, BattleUnit.Status.WEAK, int(val(&"adrenaline", "cost_weak")))
	if has(&"bunker"):
		_bunker(sim, team)


func _bunker(sim: BattleSim, team: Array[BattleUnit]) -> void:
	var tank: BattleUnit = null
	for unit in team:
		if unit.data.unit_class == UnitData.UnitClass.SENTINEL and (tank == null or unit.hp > tank.hp):
			tank = unit
	if tank == null:
		return
	_flash(sim, &"bunker")
	for unit in team:
		if unit == tank:
			continue
		if sim.cells_apart(unit.cell, tank.cell) > 1:
			_move_next_to(sim, unit, tank)
		add_timed(sim, unit, "block", val(&"bunker", "block"), -1.0)
		add_timed(sim, unit, "speed", -val(&"bunker", "cost_attacks"), -1.0)


func _expire_timed(sim: BattleSim) -> void:
	_timed = _timed.filter(func(t: Dictionary) -> bool: return sim.tick < t["until"])
	refresh(sim)


## What relics do once per turn, when it ends.
func on_turn_end(sim: BattleSim) -> void:
	if sim.finished:
		return
	elements.draw_enemies(sim, self)
	elements.storm(sim, self)
	if sim.finished:
		return
	var turn := sim.turn
	var opening := is_opening(sim)
	var team := _heroes(sim)
	if has(&"sanctuary") and not opening and val_or(&"toxic_asset", "cost_no_cleanse") == 0.0 \
			and team.any(func(u: BattleUnit) -> bool: return u.data.unit_class == UnitData.UnitClass.CLERIC) \
			and _ready_for(sim, "sanctuary", val(&"sanctuary", "every")):
		for unit in team:
			_cleanse(sim, unit)
		_flash(sim, &"sanctuary")
	if has(&"shifting_sands") and turn % int(val(&"shifting_sands", "every")) == 0 and team.size() > 1:
		var as_shifting_sands := _as(sim, &"shifting_sands")
		_shuffle(sim, team)
		sim.restore_source(as_shifting_sands)
	if has(&"panic_button") and not opening:
		for unit in sim.units:
			if unit.is_alive():
				var key := "taken" if unit.team == BattleSim.Team.ENEMY else "cost_taken"
				add_timed(sim, unit, "taken", val(&"panic_button", key), -1.0)
				add_timed(sim, unit, "healed", -val(&"panic_button", "healed"), -1.0)
		_flash(sim, &"panic_button")
	if has(&"drone") and turn % int(val(&"drone", "every")) == 0:
		for unit in team:
			if is_type(unit, UnitData.HeroType.MECH):
				unit.flags["drone"] = true
		_flash(sim, &"drone")
	if has(&"overheal"):
		for unit in team:
			var stored: float = unit.flags.get("overheal", 0.0)
			if stored >= 1.0:
				unit.flags["overheal"] = 0.0
				var as_overheal := _as(sim, &"overheal")
				_blast(sim, unit, stored * val(&"overheal", "share") / 100.0, CardData.Element.LIGHT, 2)
				sim.restore_source(as_overheal)
				_flash(sim, &"overheal")
	for unit in team:
		if unit.flags.has("hologram"):
			sim.lose_hp(unit, maxi(roundi(unit.max_hp * val_or(&"phoenix_chip", "cost_drain") / 100.0), 0), "Hologram")
	NeutralRelics.on_turn_end(sim, self, team)
	_expire_timed(sim)


func _shuffle(sim: BattleSim, team: Array[BattleUnit]) -> void:
	var cells: Array[Vector2i] = []
	for unit in team:
		cells.append(unit.cell)
	cells.append(cells.pop_front())
	for i in team.size():
		sim.place_unit(team[i], cells[i])
		sim.gain_block(team[i])
		add_timed(sim, team[i], "crit", val(&"shifting_sands", "crit"), 1.0)
		team[i].attack_cooldown += sim.ticks(val(&"shifting_sands", "cost_delay"))
	_flash(sim, &"shifting_sands")


## An invulnerable hero that nobody targets and that does nothing until it wakes.
func _encase(sim: BattleSim, unit: BattleUnit, turns: float) -> void:
	unit.flags["wake"] = sim.tick + sim.ticks(turns)
	for foe in sim.living(BattleSim.Team.ENEMY):
		if foe.target == unit:
			foe.target = null


func _wake(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.flags.has("sleep"):
		unit.flags.erase("sleep")
		var as_hibernation := _as(sim, &"hibernation")
		sim.gain_block(unit)
		sim.restore_source(as_hibernation)
		add_timed(sim, unit, "str", val(&"hibernation", "power"), -1.0)
		if unit.max_mana > 0:
			sim.add_mana(unit, unit.max_mana)
	elif unit.flags.has("phoenix"):
		unit.flags.erase("phoenix")
		unit.flags["hologram"] = true
		unit.hp = maxi(roundi(unit.max_hp * val(&"phoenix_chip", "hp") / 100.0), 1)
		sim.report_hp(unit, "Phoenix", unit.hp)
		add_timed(sim, unit, "speed", val(&"phoenix_chip", "attacks"), -1.0)
	elif unit.flags.has("pod"):
		unit.flags.erase("pod")
		var as_stasis_pod := _as(sim, &"stasis_pod")
		sim.heal(unit, roundi(unit.max_hp * val(&"stasis_pod", "hp") / 100.0), unit)
		sim.restore_source(as_stasis_pod)
		if unit.max_mana > 0:
			sim.add_mana(unit, int(unit.max_mana * val(&"stasis_pod", "hp") / 100.0))


## A hero would fall. Returns true when a relic keeps it in the fight.
func save(sim: BattleSim, unit: BattleUnit) -> bool:
	if unit.is_commander or unit.is_totem() or unit.team != BattleSim.Team.PLAYER:
		return false
	if has(&"borrowed_time") and is_opening(sim):
		unit.hp = 1
		return true
	if has(&"stasis_pod") and unit.data.unit_class in [UnitData.UnitClass.MAGE, UnitData.UnitClass.CLERIC] \
			and _ready_for(sim, "pod", -1.0):
		unit.hp = 1
		unit.flags["pod"] = true
		_encase(sim, unit, val(&"stasis_pod", "turns"))
		_flash(sim, &"stasis_pod")
		return true
	var gone := has(&"overgrowth") and is_type(unit, UnitData.HeroType.NATURE) and val(&"overgrowth", "cost_no_revive") > 0.0
	if has(&"phoenix_chip") and not gone and _ready_for(sim, "phoenix", -1.0):
		unit.hp = 1
		unit.flags["phoenix"] = true
		_encase(sim, unit, 1.0)
		_flash(sim, &"phoenix_chip")
		return true
	return false


# ---------------------------------------------------------------- damage

## Element of a hit; Elemental Thief lets a hero attack in the element it stole.
func hit_element(sim: BattleSim, source: BattleUnit, element: int, basic: bool) -> int:
	if basic and sim.tick < int(source.flags.get("thief_until", 0)):
		return source.flags["thief"]
	return element


func wheel(sim: BattleSim, source: BattleUnit, target: BattleUnit, element: int) -> float:
	var defense := target.defense_element()
	var factor := BattleSim.element_factor(sim.rules, element, defense)
	if has(&"paradox") and factor != 1.0:
		factor = sim.rules.element_weak if factor > 1.0 else sim.rules.element_strong
	if source.team == BattleSim.Team.PLAYER:
		if has(&"verdict") and element == CardData.Element.LIGHT and defense == CardData.Element.DARK:
			factor = val(&"verdict", "factor")
		if source.flags.get("mono", false) and has(&"monochrome"):
			factor = maxf(factor, 1.0)
	return factor


## Factor on a hit from both sides' bonuses.
func damage_factor(sim: BattleSim, source: BattleUnit, target: BattleUnit, element: int, basic: bool) -> float:
	var out := source.bonus_of("dealt:%d" % element)
	if basic:
		out += source.bonus_of("basic")
	if source.team == BattleSim.Team.PLAYER:
		if element == CardData.Element.LIGHT:
			if has(&"stormglass") and target.element == CardData.Element.DARK:
				out += val(&"stormglass", "shadow")
			if has(&"verdict") and target.mark == CardData.Element.DARK:
				out += val(&"verdict", "marked")
			if has(&"superconductor") and target.get_status(BattleUnit.Status.BURN) > 0:
				out += val(&"superconductor", "dealt")
		if element == CardData.Element.WATER:
			out += elements.rain
		if has(&"flanking") and basic and source.flags.has("flank") and source.attacks_made == 1:
			out += val(&"flanking", "first_hit")
		if has(&"bounty") and not source.is_commander and source.data.unit_class == UnitData.UnitClass.ASSASSIN and target.hp > target.max_hp * 0.7:
			out -= val(&"bounty", "cost_healthy")
		if has(&"thief") and sim.tick < int(source.flags.get("thief_until", 0)) and source.flags.get("thief_foe", "") == target.id:
			out += val(&"thief", "dealt")
		if has(&"chain") and not sim.is_reacting():
			out -= val(&"chain", "cost_dealt")
		if has(&"pacifist") and not source.is_commander and source.data.unit_class == UnitData.UnitClass.CLERIC:
			return 0.0
	if sim.is_reacting() and has(&"steam_engine") and sim.reaction_name() == "Steam Blast":
		out -= val(&"steam_engine", "cost_steam")
	var taken := target.bonus_of("taken") + target.bonus_of("taken:%d" % element)
	return maxf(1.0 + out / 100.0, 0.0) * (1.0 + maxf(taken, MAX_REDUCTION) / 100.0)


## Percent of a hit that ignores Block.
func block_pierce(source: BattleUnit, element: int) -> int:
	if has(&"overcharge") and source.team == BattleSim.Team.PLAYER and element == CardData.Element.LIGHT:
		return int(val(&"overcharge", "ignore"))
	return 0


func crit_multiplier(source: BattleUnit, normal: float) -> float:
	return val(&"crit_dice", "factor") if has(&"crit_dice") and source.team == BattleSim.Team.PLAYER else normal


func no_crit_factor(source: BattleUnit) -> float:
	return 1.0 - val(&"crit_dice", "cost_normal") / 100.0 if has(&"crit_dice") and source.team == BattleSim.Team.PLAYER else 1.0


## Takes its share of a hit off a hero (drone, link). Returns what is left.
func absorb(sim: BattleSim, target: BattleUnit, total: int) -> int:
	if target.flags.get("drone", false) and total > 0:
		target.flags["drone"] = false
		_flash(sim, &"drone")
		return 0
	if has(&"tether") and target.id == String(_once.get("weak", "")):
		var strong := sim.find_unit(String(_once["strong"]))
		if strong != null and strong.is_alive() and total > 1:
			var moved := roundi(total * val(&"tether", "share") / 100.0)
			sim.lose_hp(strong, maxi(moved / 2, 1), "Link")
			return total - moved
	return total


## After a hit landed.
func after_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, blocked: int, basic: bool, element: int) -> void:
	if _busy or sim.finished or source.team == target.team:
		return
	_busy = true
	if source.team == BattleSim.Team.PLAYER:
		_hero_hit(sim, source, target, removed, blocked, basic, element)
	elif target.team == BattleSim.Team.PLAYER and not target.is_commander and not target.is_totem():
		_hero_was_hit(sim, source, target, removed, blocked, basic)
	_busy = false


func _hero_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, blocked: int, basic: bool, element: int) -> void:
	if not sim.is_reacting():
		var steal := minf(source.bonus_of("steal"), MAX_STEAL)
		if has(&"umbral_mercy") and element == CardData.Element.DARK:
			steal += val(&"umbral_mercy", "heal")
		if source.is_commander or source.companion:
			steal *= YOU_STEAL
		var leech_from := _as(sim, &"umbral_mercy")
		if not (has(&"umbral_mercy") and element == CardData.Element.DARK):
			sim.use_relic(_stat_relic.get("steal"))
		_leech(sim, source, removed * steal / 100.0)
		sim.restore_source(leech_from)
		if has(&"mana_vampire") and basic and source.max_mana > 0:
			var drained := mini(target.mana, GameRules.charge_share(int(val(&"mana_vampire", "drain"))))
			target.mana -= drained
			sim.add_mana(source, maxi(int(drained * 0.5), 1))
	if not target.is_alive() or sim.finished:
		return
	if basic:
		NeutralRelics.after_basic(sim, self, source, target)
		if not target.is_alive() or sim.finished:
			return
	if has(&"bounty") and not source.is_commander and source.data.unit_class == UnitData.UnitClass.ASSASSIN \
			and target.hp < target.max_hp * val(&"bounty", "execute") / (200.0 if target.is_boss else 100.0):
		var as_bounty := _as(sim, &"bounty")
		sim.lose_hp(target, target.hp, "Execute", source)
		add_timed(sim, source, "speed", val(&"bounty", "attacks"), 1.0)
		sim.restore_source(as_bounty)
		_flash(sim, &"bounty")
		return
	if element == CardData.Element.LIGHT:
		if has(&"superconductor") and target.get_status(BattleUnit.Status.BURN) in range(1, 10):
			var as_superconductor := _as(sim, &"superconductor")
			sim.add_status(target, BattleUnit.Status.BURN, 1)
			sim.restore_source(as_superconductor)
		if has(&"overcharge") and not basic and blocked > 0:
			var as_overcharge := _as(sim, &"overcharge")
			sim.lose_hp(target, roundi(blocked * val(&"overcharge", "shield") / 100.0), "Overcharge", source)
			sim.restore_source(as_overcharge)
	elements.after_hit(sim, self, source, target, removed, element)


## What a companion leeches is for You.
func _leech(sim: BattleSim, unit: BattleUnit, amount: float) -> void:
	if unit.companion:
		unit = sim.commander
	var stored: float = unit.flags.get("leech", 0.0) + amount
	var whole := int(stored)
	unit.flags["leech"] = stored - whole
	if whole > 0 and unit.is_alive() and sim.wants_heal(unit):
		sim.heal(unit, whole, unit)


func _hero_was_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, blocked: int, basic: bool) -> void:
	if target.flags.get("glass", false) and target.block <= 0:
		target.flags["glass"] = false
		target.flags["no_block"] = val(&"glass_shield", "cost_no_block") > 0.0
		var as_glass := _as(sim, &"glass_shield")
		_blast(sim, target, target.max_hp * val(&"glass_shield", "blast") / 100.0, target.element, 1)
		sim.restore_source(as_glass)
		_flash(sim, &"glass_shield")
	if has(&"karma") and removed + blocked > target.max_hp * val(&"karma", "limit") / 100.0 and source.is_alive():
		sim.add_status(source, BattleUnit.Status.WEAK, 1)
		var as_karma := _as(sim, &"karma")
		sim.lose_hp(source, roundi((removed + blocked) * val(&"karma", "damage") / 100.0), "Karma", target)
		sim.restore_source(as_karma)
		_flash(sim, &"karma")
	if has(&"thorn_converter") and target.data.unit_class == UnitData.UnitClass.SENTINEL and source.is_alive():
		if blocked > 0:
			var as_thorn_converter := _as(sim, &"thorn_converter")
			sim.lose_hp(source, maxi(roundi(blocked * val(&"thorn_converter", "reflect") / 100.0), 1), "Thorn Armor", target)
			sim.restore_source(as_thorn_converter)
	if not target.is_alive() or sim.finished:
		return
	if has(&"nanobloom") and not basic and blocked <= 0 and _ready_for(sim, "nano" + target.id, val(&"nanobloom", "every")):
		var as_nanobloom := _as(sim, &"nanobloom")
		sim.gain_block(target)
		sim.restore_source(as_nanobloom)
	if has(&"last_stand") and target.hp < target.max_hp * val(&"last_stand", "limit") / 100.0 and _ready_for(sim, "last_stand", -1.0):
		add_timed(sim, target, "block", val(&"last_stand", "block"), val(&"last_stand", "turns"))
		var as_last_stand := _as(sim, &"last_stand")
		add_timed(sim, target, "regen", val(&"last_stand", "regen"), val(&"last_stand", "turns"))
		sim.restore_source(as_last_stand)
		_flash(sim, &"last_stand")


## Damage around a hero, as damage of that hero.
func _blast(sim: BattleSim, unit: BattleUnit, amount: float, element: int, reach: int) -> void:
	if amount < 0.5:
		return
	for foe in _near(sim, unit, reach):
		sim.relic_damage(unit, foe, roundi(amount), element)


func _near(sim: BattleSim, unit: BattleUnit, reach: int) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return sim.cells_apart(u.cell, unit.cell) <= reach)


func _nearest(sim: BattleSim, unit: BattleUnit, team: BattleSim.Team) -> BattleUnit:
	var best: BattleUnit = null
	for other in sim.living(team):
		if other != unit and (best == null or sim.cells_apart(other.cell, unit.cell) < sim.cells_apart(best.cell, unit.cell)):
			best = other
	return best


## Damage over time by a hero (Umbral Mercy heals from Dark units' damage).
func after_dot(sim: BattleSim, source: BattleUnit, removed: int) -> void:
	if has(&"umbral_mercy") and source != null and source.team == BattleSim.Team.PLAYER and source.defense_element() == CardData.Element.DARK:
		var as_umbral := _as(sim, &"umbral_mercy")
		_leech(sim, source, removed * val(&"umbral_mercy", "dot") / 100.0)
		sim.restore_source(as_umbral)


# ---------------------------------------------------------------- deaths

func on_died(sim: BattleSim, unit: BattleUnit, killer: BattleUnit) -> void:
	if sim.finished or unit.is_totem():
		return
	if unit.team == BattleSim.Team.ENEMY:
		_enemy_died(sim, unit, killer)
	else:
		_hero_died(sim, unit)


func _enemy_died(sim: BattleSim, unit: BattleUnit, killer: BattleUnit) -> void:
	if killer != null and not killer.is_commander and killer.team == BattleSim.Team.PLAYER and has(&"predator") \
			and killer.data.unit_class == UnitData.UnitClass.ASSASSIN:
		sim.add_mana(killer, int(killer.max_mana * val(&"predator", "mana") / 100.0))
		_flash(sim, &"predator")
	if has(&"first_blood") and _ready_for(sim, "first_blood", -1.0):
		for hero in _heroes(sim):
			add_timed(sim, hero, "speed", val(&"first_blood", "attacks"), val(&"first_blood", "turns"))
			sim.add_mana(hero, GameRules.charge_share(int(val(&"first_blood", "mana"))))
		_flash(sim, &"first_blood")
	if has(&"adrenaline") and is_opening(sim):
		if not _once.has("opening_kill"):
			for hero in _heroes(sim):
				add_timed(sim, hero, "speed", val(&"adrenaline", "attacks"), -1.0)
		_once["opening_kill"] = NEVER
		var limit := sim.ticks(BattleSim.OPENING_TURNS + val(&"adrenaline", "max"))
		opening_end = mini(opening_end + sim.ticks(val(&"adrenaline", "turns")), limit)
		_flash(sim, &"adrenaline")
	var next := _nearest(sim, unit, BattleSim.Team.ENEMY)
	var poison := unit.get_status(BattleUnit.Status.POISON)
	if has(&"compost") and poison > 0:
		var as_compost := _as(sim, &"compost")
		var weakest := sim.get_targets(sim.commander, Effect.Target.WEAKEST_ALLY)
		if not weakest.is_empty():
			sim.heal(weakest[0], roundi(weakest[0].max_hp * val(&"compost", "heal") / 100.0), weakest[0])
		if next != null and poison > 1:
			sim.add_status(next, BattleUnit.Status.POISON, poison / 2)
		sim.restore_source(as_compost)
		_flash(sim, &"compost")
	if has(&"plague_bearer") and next != null:
		for status: BattleUnit.Status in [BattleUnit.Status.POISON, BattleUnit.Status.BURN]:
			if unit.get_status(status) > 0:
				var as_plague_bearer := _as(sim, &"plague_bearer")
				sim.add_status(next, status, unit.get_status(status))
				sim.restore_source(as_plague_bearer)
				_flash(sim, &"plague_bearer")


func _hero_died(sim: BattleSim, unit: BattleUnit) -> void:
	_deaths += 1
	var team := _heroes(sim)
	if has(&"scrap") and is_type(unit, UnitData.HeroType.MECH):
		for hero in team:
			if is_type(hero, UnitData.HeroType.MECH):
				add_timed(sim, hero, "block", val(&"scrap", "block"), -1.0)
				sim.add_mana(hero, int(unit.mana * val(&"scrap", "share") / 100.0))
			else:
				add_timed(sim, hero, "healed", -val(&"scrap", "cost_healed"), 1.0)
		_flash(sim, &"scrap")
	if has(&"martyr"):
		refresh(sim)
		_flash(sim, &"martyr")
	if has(&"overgrowth") and is_type(unit, UnitData.HeroType.NATURE):
		var as_overgrowth := _as(sim, &"overgrowth")
		for foe in _near(sim, unit, 2):
			sim.relic_damage(unit, foe, roundi(unit.max_hp * val(&"overgrowth", "damage") / 100.0), CardData.Element.EARTH)
			if foe.is_alive() and not sim.finished:
				sim.add_status(foe, BattleUnit.Status.STUN, GameRules.stun_units(HeroSkill.STUN_TURNS))
				sim.add_status(foe, BattleUnit.Status.POISON, int(val(&"overgrowth", "poison")))
		sim.restore_source(as_overgrowth)
		_flash(sim, &"overgrowth")
	if has(&"tether") and unit.id == String(_once.get("strong", "")):
		var weak := sim.find_unit(String(_once["weak"]))
		if weak != null and weak.is_alive():
			sim.add_status(weak, BattleUnit.Status.WEAK, int(val(&"tether", "cost_turns")))


# ---------------------------------------------------------------- healing, block, status, mana

func heal_amount(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int, element: int) -> int:
	if target.team != BattleSim.Team.PLAYER:
		return maxi(int(round(amount * maxf(1.0 + target.bonus_of("healed") / 100.0, 0.0))), 0)
	if sim.tick < int(target.flags.get("no_heal", 0)):
		return 0
	var by_cleric := source != target and source.data != null and source.data.unit_class == UnitData.UnitClass.CLERIC
	if by_cleric and target.flags.get("alone", false) and val_or(&"lonely_wolf", "cost_no_heal") > 0.0:
		return 0
	var factor := (1.0 + (source.bonus_of("heal") + source.bonus_of("heal:%d" % element)) / 100.0) \
		* maxf(1.0 + target.bonus_of("healed") / 100.0, 0.0)
	if has(&"overheal") and source != target and target.hp * 2 < target.max_hp:
		factor *= 1.0 - val(&"overheal", "cost_low") / 100.0
	var result := int(round(amount * factor))
	if has(&"overheal") and not target.is_commander:
		target.flags["overheal"] = float(target.flags.get("overheal", 0.0)) + maxi(result - (target.max_hp - target.hp), 0)
	if has(&"symbiotic") and source.data != null and source.team == BattleSim.Team.PLAYER and is_type(source, UnitData.HeroType.NATURE) \
			and result > 0 and _ready_for(sim, "spore" + source.id, 0.6):
		var friend: BattleUnit = null
		for hero in _heroes(sim):
			if hero != source and is_type(hero, UnitData.HeroType.MECH) and (friend == null
					or sim.cells_apart(hero.cell, source.cell) < sim.cells_apart(friend.cell, source.cell)):
				friend = hero
		if friend != null:
			add_timed(sim, friend, "speed", val(&"symbiotic", "attacks"), 1.0)
			_cleanse(sim, friend)
			_flash(sim, &"symbiotic")
	return result


func _cleanse(sim: BattleSim, unit: BattleUnit) -> void:
	for status in DEBUFFS:
		if unit.get_status(status) > 0:
			sim.cleanse(unit, 0, [status] as Array[int])
			return


func may_gain_block(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> bool:
	if target.team != BattleSim.Team.PLAYER:
		return true
	if target.flags.get("no_block", false):
		return false
	if has(&"martyr") and val(&"martyr", "cost_no_block") > 0.0 and is_opening(sim) and not target.is_commander:
		return false
	if target.flags.get("alone", false) and source != null and source != target and source.data != null \
			and source.data.unit_class == UnitData.UnitClass.CLERIC and val_or(&"lonely_wolf", "cost_no_heal") > 0.0:
		return false
	return true


## Stacks that really land (0 = none).
func status_stacks(sim: BattleSim, source: BattleUnit, target: BattleUnit, status: int, stacks: int, element: int) -> int:
	if stacks <= 0 or not status in DEBUFFS:
		return stacks
	if target.team == BattleSim.Team.ENEMY:
		if source != null and source.team == BattleSim.Team.PLAYER:
			if status == BattleUnit.Status.BURN:
				elements.on_burn(sim, self, source, target)
			var used := element if element >= 0 else int(source.element)
			return maxi(int(round(stacks * (1.0 + source.bonus_of("status:%d" % used) / 100.0))), 1)
		return stacks
	if target.is_commander:
		return stacks
	if target.flags.has("hologram") or target.flags.has("wake"):
		return 0
	if has(&"berserk") and status == BattleUnit.Status.WEAK:
		return 0
	if has(&"status_mirror"):
		if status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.STUN] \
				and source != null and source.team == BattleSim.Team.ENEMY and _ready_for(sim, "mirror" + target.id, -1.0):
			sim.add_status(source, status, stacks)
			_flash(sim, &"status_mirror")
			return 0
		if _once.has("mirror" + target.id):
			return int(round(stacks * (1.0 + val(&"status_mirror", "cost_longer") / 100.0)))
	return stacks


## Who gets mana that `unit` gains; null = nobody.
func mana_receiver(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	if unit.team != BattleSim.Team.PLAYER or unit.is_commander:
		return unit
	if has(&"shared_battery"):
		# A bar that waits as a skill card takes no more.
		var best: BattleUnit = null if sim.is_holding(unit) else unit
		for hero in _heroes(sim):
			if hero.max_mana > 0 and sim.can_act(hero) and not sim.is_holding(hero) \
					and (best == null or float(hero.mana) / hero.max_mana > float(best.mana) / maxi(best.max_mana, 1)):
				best = hero
		return best
	return unit


# ---------------------------------------------------------------- skills and reactions

func skill_factor() -> float:
	return 1.0 + val_or(&"minimalist", "power") / 100.0


## After a hero cast a skill; `foes` are the enemies it hit.
func on_cast(sim: BattleSim, unit: BattleUnit, skill: Dictionary, foes: Array[BattleUnit], power: float) -> void:
	if sim.finished:
		return
	elements.on_skill(sim, self, unit, skill)
	NeutralRelics.on_cast(sim, self, unit)
	if sim.finished:
		return
	var element: int = (skill["unit"] as UnitData).element
	if has(&"tidal_heart") and element == CardData.Element.WATER:
		var weakest := sim.get_targets(unit, Effect.Target.WEAKEST_ALLY)
		if not weakest.is_empty():
			var as_tidal_heart := _as(sim, &"tidal_heart")
			sim.heal(weakest[0], maxi(roundi(power * val(&"tidal_heart", "heal") / 100.0), 1), unit)
			sim.restore_source(as_tidal_heart)
	if has(&"photosynthesis") and element == CardData.Element.LIGHT:
		var as_photosynthesis := _as(sim, &"photosynthesis")
		for hero in _heroes(sim):
			if is_type(hero, UnitData.HeroType.NATURE) and _ready_for(sim, "photo" + hero.id, 1.0):
				add_timed(sim, hero, "regen", val(&"photosynthesis", "regen"), 1.0)
				add_timed(sim, hero, "mregen", val(&"photosynthesis", "mana"), 1.0)
		sim.restore_source(as_photosynthesis)
		_flash(sim, &"photosynthesis")
	if has(&"thief") and not foes.is_empty() and foes[0].is_alive():
		unit.flags["thief"] = int(foes[0].element)
		unit.flags["thief_foe"] = foes[0].id
		unit.flags["thief_until"] = sim.tick + sim.ticks(val(&"thief", "turns"))
		if _ready_for(sim, "thief" + unit.id, val(&"thief", "turns")):
			add_timed(sim, unit, "taken", val(&"thief", "cost_taken"), val(&"thief", "turns"))
		_flash(sim, &"thief")
	if has(&"turret"):
		var goal: BattleUnit = null
		for foe in sim.living(BattleSim.Team.ENEMY):
			if goal == null or foe.cell.y > goal.cell.y:
				goal = foe
		for hero in _heroes(sim):
			if hero.data.unit_class == UnitData.UnitClass.RANGER and goal != null and goal.is_alive() and not sim.finished:
				var as_turret := _as(sim, &"turret")
				sim.relic_damage(hero, goal, maxi(roundi(hero.attack * val(&"turret", "damage") / 100.0), 1), CardData.Element.NEUTRAL)
				sim.restore_source(as_turret)
		_flash(sim, &"turret")
	if _busy:
		return
	if has(&"hourglass") and _ready_for(sim, "echo" + unit.id, -1.0):
		_echo(sim, unit, skill, val(&"hourglass", "power") / 100.0, &"hourglass")
	if has(&"blood_mana") and unit.is_alive():
		# Every SKILL goes off twice; the pair costs HP once and never kills.
		var before := unit.hp
		unit.hp = maxi(unit.hp - roundi(unit.hp * val(&"blood_mana", "price") / 100.0), 1)
		sim.report_hp(unit, "Blood", unit.hp - before)
		_echo(sim, unit, skill, 1.0, &"blood_mana")
	if has(&"debt") and _ready_for(sim, "debt" + unit.id, -1.0) and val(&"debt", "cost_mana") > 0.0:
		add_timed(sim, unit, "mregen", -val(&"debt", "cost_mana"), val(&"debt", "cost_turns"))


## Casts `skill` of `unit` once more a moment later; that cast sets off no echo of its own.
func _echo(sim: BattleSim, unit: BattleUnit, skill: Dictionary, strength: float, rule: StringName) -> void:
	_echoes.append({"tick": sim.tick + sim.ticks(0.4), "unit": unit, "skill": skill, "strength": strength, "rule": rule})


func reaction_factor(source: BattleUnit, combo: SkillComboData) -> float:
	var percent := source.bonus_of("react")
	return 1.0 + percent / 100.0


## A skill of two elements went off: a reaction, or from cards you played (BattleSim._cast_pair).
func on_pair(sim: BattleSim, pair: SkillComboData) -> void:
	if has(&"steam_engine") and pair.id == &"steam_blast":
		for hero in _heroes(sim):
			add_timed(sim, hero, "mregen", val(&"steam_engine", "mana"), val(&"steam_engine", "turns"))
			add_timed(sim, hero, "taken", -val(&"steam_engine", "taken"), val(&"steam_engine", "turns"))
		_flash(sim, &"steam_engine")


func on_reaction(sim: BattleSim, source: BattleUnit, target: BattleUnit, combo: SkillComboData, old_mark: int) -> void:
	if sim.finished:
		return
	if has(&"chain") and target.is_alive():
		sim.set_mark(target, old_mark)
		var next := _nearest(sim, target, BattleSim.Team.ENEMY)
		if next != null and next.mark == CardData.Element.NEUTRAL and sim.cells_apart(next.cell, target.cell) <= 2:
			sim.set_mark(next, old_mark)
		_flash(sim, &"chain")
	on_pair(sim, combo)
	if has(&"overgrowth_static") and combo.id == &"dawn_bloom" and target.is_alive():
		var as_overgrowth_static := _as(sim, &"overgrowth_static")
		sim.relic_damage(source, target, roundi(val(&"overgrowth_static", "damage") + 10 * source.level), CardData.Element.LIGHT)
		if target.is_alive() and not sim.finished:
			sim.add_status(target, BattleUnit.Status.STUN, GameRules.stun_units(val(&"overgrowth_static", "stun")))
		sim.restore_source(as_overgrowth_static)
		_flash(sim, &"overgrowth_static")


# ---------------------------------------------------------------- movement and targets

## Mirror Grid: enemies go for the back row first.
func target_score(unit: BattleUnit, distance: int) -> int:
	if has(&"mirror_grid") and unit.team == BattleSim.Team.PLAYER and unit.flags.get("zone", -1) == UnitData.Zone.BACK:
		return distance - 100
	return distance


## Anchor Vine: a melee enemy at your middle or back rows is pulled to a front hero, once per enemy.
func intercept(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> bool:
	if not has(&"anchor_vine") or unit.team != BattleSim.Team.ENEMY or unit.attack_range > 1 or foe.is_commander or foe.summoned \
			or foe.flags.get("zone", -1) == UnitData.Zone.FRONT:
		return false
	var guard: BattleUnit = null
	for hero in _heroes(sim):
		if hero.flags["zone"] == UnitData.Zone.FRONT and (guard == null or sim.cells_apart(hero.cell, unit.cell) < sim.cells_apart(guard.cell, unit.cell)):
			guard = hero
	if guard == null or not _ready_for(sim, "vine" + unit.id, -1.0):
		return false
	_move_next_to(sim, unit, guard)
	unit.target = guard
	sim.add_status(unit, BattleUnit.Status.STUN, GameRules.stun_units(val(&"anchor_vine", "stun")))
	sim.add_status(unit, BattleUnit.Status.SHOCK, int(val(&"anchor_vine", "turns")))
	_flash(sim, &"anchor_vine")
	return true


func _move_next_to(sim: BattleSim, unit: BattleUnit, goal: BattleUnit) -> void:
	for reach in [1, 2]:
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var cell := goal.cell + Vector2i(dx, dy)
				if sim.layout.has_cell(cell) and sim.unit_at(cell) == null:
					sim.place_unit(unit, cell)
					return


## Berserk Virus: a hero close to death may swing at whoever stands nearest.
func attack_target(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> BattleUnit:
	if not has(&"berserk") or unit.team != BattleSim.Team.PLAYER or unit.is_commander or val(&"berserk", "cost_chance") <= 0.0 \
			or unit.hp > unit.max_hp * 0.3 or sim.rng.randi_range(1, 100) > int(val(&"berserk", "cost_chance")):
		return foe
	var friend := _nearest(sim, unit, BattleSim.Team.PLAYER)
	if friend == null or friend.flags.has("wake") or sim.cells_apart(friend.cell, unit.cell) > sim.cells_apart(foe.cell, unit.cell):
		return foe
	return friend
