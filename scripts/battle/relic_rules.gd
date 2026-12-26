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
##       hp (max HP points) | hurt hurt:N (points on every hit taken) | hit:N hit_basic (points on
##       every hit) | reaction_hit (points) | leech (HP per hit) | extra_heal heal_out (HP on every heal
##       received / given) | mend (HP per turn) | status:N (more Burn from element N) |
##       heal speed regenp mregen maxmana (%) | smana (points).
## `values` named in RuleRelicEffect.per_world count times the world.

const NEVER := 1 << 30
const YOU_STEAL := 1.0 / 3.0 ## You deal so much alone that full lifesteal can't be beaten.
const FIELDS: Array[String] = ["str", "crit"]
const DEBUFFS: Array[int] = [BattleUnit.Status.BURN, BattleUnit.Status.POISON, BattleUnit.Status.WEAK,
	BattleUnit.Status.STUN, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE,
	BattleUnit.Status.SLOW, BattleUnit.Status.BLIND]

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
static func create(relics: Array[RelicData], stacks: Dictionary, rng: RandomNumberGenerator, pool: Array[RelicData] = [], world: int = 1) -> RelicRules:
	var result := RelicRules.new()
	result._world = world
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
## Fight state of BuildRelics.
var build_state: Dictionary = {}
## Relics The Rulebreaker's Dice picked for this fight.
var rolled: Array[RelicData] = []
## A leech heals right now (RelicPoints.heal).
var leeching := false
var _world := 1


func _add(relic: RelicData, effect: RuleRelicEffect, stacks: int, boost: float, free: bool) -> void:
	var values := {}
	for key: String in effect.values:
		var cost := key.begins_with("cost_")
		if cost and free:
			continue
		values[key] = float(effect.values[key]) * (1.0 if cost or key == "every" else 1.0 + boost / 100.0) \
			* (_world if key in effect.per_world else 1)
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
			RelicStats._refresh_unit(self, sim, unit)
	for unit in sim.companions:
		RelicStats._refresh_unit(self, sim, unit)
	if sim.commander.is_alive():
		RelicStats._refresh_unit(self, sim, sim.commander)


func add_timed(sim: BattleSim, unit: BattleUnit, stat: String, amount: float, turns: float) -> void:
	_timed.append({"unit": unit, "stat": stat, "amount": amount, "source": sim.current_source(),
		"until": NEVER if turns < 0.0 else sim.tick + sim.ticks(turns)})
	RelicStats._refresh_unit(self, sim, unit)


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
		add_timed(sim, unit, "hurt", val(&"flanking", "cost_taken"), 1.0)


## Runs at the start of every tick.
func on_tick(sim: BattleSim) -> void:
	BuildRelics.flush(sim)
	var opening := is_opening(sim)
	if _was_opening and not opening:
		_was_opening = false
		RelicTurns._on_late(self, sim)
		refresh(sim)
	for unit in _heroes(sim):
		if unit.flags.has("wake") and sim.tick >= unit.flags["wake"]:
			unit.flags.erase("wake")
			RelicTurns._wake(self, sim, unit)
	for echo in _echoes.duplicate():
		if sim.tick >= echo["tick"]:
			_echoes.erase(echo)
			var unit: BattleUnit = echo["unit"]
			if unit.is_alive() and not sim.finished:
				_busy = true
				sim.blows.resume(echo["blow"], sim) # Still the blow of the cast it repeats.
				sim.cast_hero_skill(unit, echo["skill"], echo["strength"])
				sim.blows.close(sim)
				_busy = false
				_flash(sim, echo["rule"])
	# Stats that follow the fight; what runs out with the turn waits for on_turn_end.
	if sim.tick % BattleSim.TICKS_PER_SECOND == 0 and sim.tick % sim.turn_ticks() != 0 and not sim.finished:
		_expire_timed(sim)


func _expire_timed(sim: BattleSim) -> void:
	_timed = _timed.filter(func(t: Dictionary) -> bool: return sim.tick < t["until"])
	refresh(sim)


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
		RelicTurns._encase(self, sim, unit, val(&"stasis_pod", "turns"))
		_flash(sim, &"stasis_pod")
		return true
	var gone := has(&"overgrowth") and is_type(unit, UnitData.HeroType.NATURE) and val(&"overgrowth", "cost_no_revive") > 0.0
	if has(&"phoenix_chip") and not gone and _ready_for(sim, "phoenix", -1.0):
		unit.hp = 1
		unit.flags["phoenix"] = true
		RelicTurns._encase(self, sim, unit, 1.0)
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


## Factor on a hit; the points of relics are in RelicPoints.
func damage_factor(sim: BattleSim, source: BattleUnit) -> float:
	if source.team == BattleSim.Team.PLAYER and has(&"pacifist") and not source.is_commander \
			and source.data.unit_class == UnitData.UnitClass.CLERIC:
		return 0.0
	return 1.0


## Percent of a hit that ignores Block.
func block_pierce(source: BattleUnit, element: int) -> int:
	if has(&"overcharge") and source.team == BattleSim.Team.PLAYER and element == CardData.Element.LIGHT:
		return int(val(&"overcharge", "ignore"))
	return 0


func crit_multiplier(source: BattleUnit, normal: float) -> float:
	return val(&"crit_dice", "factor") if has(&"crit_dice") and source.team == BattleSim.Team.PLAYER else normal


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
		RelicHits._hero_hit(self, sim, source, target, removed, blocked, basic, element)
	elif target.team == BattleSim.Team.PLAYER and not target.is_commander and not target.is_totem():
		RelicHits._hero_was_hit(self, sim, source, target, removed, blocked, basic)
	_busy = false


func _near(sim: BattleSim, unit: BattleUnit, reach: int) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return sim.cells_apart(u.cell, unit.cell) <= reach)


func _nearest(sim: BattleSim, unit: BattleUnit, team: BattleSim.Team) -> BattleUnit:
	var best: BattleUnit = null
	for other in sim.living(team):
		if other != unit and (best == null or sim.cells_apart(other.cell, unit.cell) < sim.cells_apart(best.cell, unit.cell)):
			best = other
	return best


# ---------------------------------------------------------------- deaths

func on_died(sim: BattleSim, unit: BattleUnit, killer: BattleUnit) -> void:
	if sim.finished or unit.is_totem():
		return
	if unit.team == BattleSim.Team.ENEMY:
		RelicDeaths._enemy_died(self, sim, unit, killer)
	else:
		RelicDeaths._hero_died(self, sim, unit)


# ---------------------------------------------------------------- healing, block, status, mana

func heal_amount(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int) -> int:
	if target.team != BattleSim.Team.PLAYER:
		return RelicPoints.heal(self, source, target, amount)
	if sim.tick < int(target.flags.get("no_heal", 0)):
		return 0
	var by_cleric := source != target and source.data != null and source.data.unit_class == UnitData.UnitClass.CLERIC
	if by_cleric and target.flags.get("alone", false) and val_or(&"lonely_wolf", "cost_no_heal") > 0.0:
		return 0
	var result := RelicPoints.heal(self, source, target, int(round(amount * (1.0 + source.bonus_of("heal") / 100.0))))
	if has(&"overheal") and source != target and target.hp * 2 < target.max_hp:
		result = maxi(result - roundi(val(&"overheal", "cost_low")), 0)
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
			if status == BattleUnit.Status.BURN:
				stacks += roundi(source.bonus_of("status:%d" % (element if element >= 0 else int(source.element))))
			if has(&"plague_bearer") and status in [BattleUnit.Status.BURN, BattleUnit.Status.POISON]:
				stacks += roundi(val(&"plague_bearer", "burn" if status == BattleUnit.Status.BURN else "poison_turns"))
			return maxi(stacks, 1)
		return stacks
	if target.is_commander:
		return stacks
	if target.flags.has("hologram") or target.flags.has("wake"):
		return 0
	if has(&"berserk") and status == BattleUnit.Status.WEAK:
		return 0
	if has(&"status_mirror"):
		if status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.STUN,
				BattleUnit.Status.SLOW, BattleUnit.Status.BLIND] \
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


# ---------------------------------------------------------------- movement and targets

## Mirror Grid: enemies go for the back row first.
func target_score(unit: BattleUnit, distance: int) -> int:
	if has(&"mirror_grid") and unit.team == BattleSim.Team.PLAYER and unit.flags.get("zone", -1) == UnitData.Zone.BACK:
		return distance - 100
	return distance


## Anchor Vine: a melee enemy at your middle or back rows is pulled to a front hero, once per enemy.
func intercept(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> bool:
	if not has(&"anchor_vine") or unit.team != BattleSim.Team.ENEMY or unit.attack_range > 1 or foe.is_commander or foe.summoned \
			or UnitPassives.has(unit, &"rooted") \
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
