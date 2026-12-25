class_name HeroRules
extends RefCounted
## The PASSIVEs of heroes that are not in PerkRules, and the rules of items (CardData.gear_rule); one per
## sim, null without them. PASSIVEs are in BattleUnit.perk_rules (rule -> name), items in
## BattleUnit.gear_rules (rule -> level), their numbers in gear_amounts. Holds no sim reference.

const RULES: Array[StringName] = [&"spreading_fire", &"fire_splash", &"battle_flame", &"poison_touch", &"live_wire", &"card_shark",
	&"prism", &"rising_tide", &"grave_harvest", &"generator", &"piercing_shots", &"static", &"thick_bark", &"shared_shield",
	&"cold_armor", &"first_shadow", &"overflow", &"morning_glow", &"evergreen", &"red_line", &"lone_hunter", &"headhunter",
	&"ancestral_strength"]
const SPLASH_SHARE := 0.5
const FLAME_STRENGTH := 2 ## Per level of the owner, like the three below.
const TOUCH_POISON := 3
const TIDE_POINTS := 6 ## Per hero level, for each Water card played before.
const PRISM_SHARE := 0.5
const GENERATOR_STRENGTH := 3
const PIERCE_EVERY := 3
const STATIC_EVERY := 3
const BARK_START := 5
const BARK_TURN := 2
const GLOW_STRENGTH := 2
const EVERGREEN_REGEN := 3
const LONE_POINTS := 9 ## Per hero level.
const HUNT_GOLD := 5
const ANCESTRAL_STRENGTH := 2
const OATH_EVERY := 3
const EYE_SHARE := 0.5
const SKIN_DEFENSE := 2.0
const ASH_BURN := 5
const RAIL_EVERY := 4

var _skills_used: int = 0
var _water_played: int = 0
var _prism_used: int = 0 ## Turn.
## Depth guard: what these rules deal does not set them off again.
var _busy := false


static func create(sim: BattleSim) -> HeroRules:
	var made := HeroRules.new()
	for unit in sim.units:
		if unit.gear_rules.has(&"heart_of_the_team"):
			for ally in sim.units:
				if ally != unit and ally.team == unit.team and not ally.is_totem():
					ally.perk_rules.merge(unit.perk_rules)
	for unit in sim.units:
		if not unit.gear_rules.is_empty() or RULES.any(func(r: StringName) -> bool: return unit.perk_rules.has(r)):
			return made
	return null


static func _has(unit: BattleUnit, rule: StringName) -> bool:
	return unit != null and (unit.perk_rules.has(rule) or unit.gear_rules.has(rule))


func _owner(sim: BattleSim, rule: StringName) -> BattleUnit:
	for unit in sim.living(BattleSim.Team.PLAYER):
		if _has(unit, rule):
			return unit
	return null


func _owners(sim: BattleSim, rule: StringName) -> Array[BattleUnit]:
	var list: Array[BattleUnit] = []
	list.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return _has(u, rule)))
	return list


func _heroes(sim: BattleSim) -> Array[BattleUnit]:
	var list: Array[BattleUnit] = []
	list.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem()))
	return list


## Runs `work` as something this rule of `unit` does, and tells the screen.
func _do(sim: BattleSim, unit: BattleUnit, rule: StringName, work: Callable) -> void:
	if sim.finished:
		return
	var title: String = unit.perk_rules.get(rule, String(rule).capitalize())
	var row := FightSources.source(&"perk", rule, title, unit)
	sim._row(row)["uses"] += 1
	sim._emit("perk", {"unit": unit.id, "rule": String(rule)})
	var previous := [sim._source, sim._caster, _busy]
	sim._source = row
	sim._caster = unit
	_busy = true
	work.call()
	sim._source = previous[0]
	sim._caster = previous[1]
	_busy = previous[2]


func _strengthen(sim: BattleSim, owner: BattleUnit, units: Array[BattleUnit], per_level: int) -> void:
	for unit in units:
		sim.add_status(unit, BattleUnit.Status.STRENGTH, per_level * owner.level)


func _nearest(sim: BattleSim, cell: Vector2i, but: BattleUnit = null) -> BattleUnit:
	var rest: Array[BattleUnit] = []
	rest.assign(sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u != but))
	return null if rest.is_empty() else sim._closest_to(rest, Vector2(cell))


# ---------------------------------------------------------------- turns

func on_start(sim: BattleSim) -> void:
	for unit in _heroes(sim):
		if _has(unit, &"thick_bark"):
			_do(sim, unit, &"thick_bark", func() -> void: sim.add_status(unit, BattleUnit.Status.THORNS, BARK_START))
		if _has(unit, &"first_shadow"):
			_do(sim, unit, &"first_shadow", func() -> void: unit.flags["smoke_only"] = sim.turn_ticks())


func on_turn_end(sim: BattleSim) -> void:
	for unit in _heroes(sim):
		unit.flags.erase("turn_attacks")
		unit.flags.erase("sharked")
		if _has(unit, &"thick_bark"):
			_do(sim, unit, &"thick_bark", func() -> void: sim.add_status(unit, BattleUnit.Status.THORNS, BARK_TURN))
		if _has(unit, &"evergreen"):
			var weakest := sim._ranked(_heroes(sim), Effect.Target.WEAKEST_ALLY)
			_do(sim, unit, &"evergreen", func() -> void: sim.add_status(weakest, BattleUnit.Status.REGEN, EVERGREEN_REGEN))
		if _has(unit, &"crown_of_ash"):
			_do(sim, unit, &"crown_of_ash", func() -> void: sim.add_status(unit, BattleUnit.Status.BURN, ASH_BURN))
		if unit.gear_rules.has(&"mirror_bulwark"):
			_mirror(sim, unit)


## Mirror Bulwark: the Shield that is about to go hits the nearest enemy.
func _mirror(sim: BattleSim, unit: BattleUnit) -> void:
	var foe := _nearest(sim, unit.cell)
	if unit.shield > 0 and foe != null:
		_do(sim, unit, &"mirror_bulwark", func() -> void:
			sim.relic_damage(unit, foe, unit.shield, CardData.Element.WATER))


## Thorns as they count for this unit: Thornheart doubles them.
static func thorns(unit: BattleUnit) -> int:
	return unit.get_status(BattleUnit.Status.THORNS) * (2 if unit.gear_rules.has(&"thornheart") else 1)


## What the basic attack that lands now hits for; uses up Trinity.
func swing(sim: BattleSim, unit: BattleUnit) -> int:
	if not unit.flags.has("trinity"):
		return unit.attack
	unit.flags.erase("trinity")
	_do(sim, unit, &"trinity", func() -> void: pass)
	return unit.attack + int(unit.gear_amounts[&"trinity"])


## First Shadow.
func untouchable(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.tick <= int(unit.flags.get("smoke_only", -1))


## Heart of the Team: this hero does not attack.
func rests(unit: BattleUnit) -> bool:
	return unit.gear_rules.has(&"heart_of_the_team")


## Red Line: attacks come twice as fast.
func hasted(unit: BattleUnit, ticks: float) -> float:
	return maxf(ticks / 2.0, 1.0) if _has(unit, &"red_line") and unit.hp * 2 < unit.max_hp else ticks


## Headhunter: the enemy with the least HP, else null.
func prey(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	if not _has(unit, &"headhunter"):
		return null
	var foes := sim.living(BattleSim.Team.ENEMY)
	var best: BattleUnit = null
	for foe in foes:
		if not foe.flags.has("wake") and (best == null or foe.hp < best.hp):
			best = foe
	return best


## Crown of Ash.
func burn_stays(sim: BattleSim, unit: BattleUnit) -> bool:
	return unit.team == BattleSim.Team.ENEMY and _owner(sim, &"crown_of_ash") != null


# ---------------------------------------------------------------- cards and skills

## Rising Tide: points on every hit of a card of `element`.
func water_points(sim: BattleSim, element: int) -> int:
	var owner := _owner(sim, &"rising_tide") if element == CardData.Element.WATER else null
	return 0 if owner == null else TIDE_POINTS * owner.level * _water_played


## Prism: the first card of each turn once more at this share; 0 = no.
func prism_share(sim: BattleSim) -> float:
	var unit := _owner(sim, &"prism")
	if unit == null or _prism_used == sim.turn:
		return 0.0
	_prism_used = sim.turn
	return PRISM_SHARE


## Twin Soul.
func doubles(unit: BattleUnit) -> bool:
	return unit != null and unit.gear_rules.has(&"twin_soul")


## A card or SKILL of `element`: Rising Tide and Battle Flame.
func note_element(sim: BattleSim, element: int) -> void:
	if element == CardData.Element.WATER:
		_water_played += 1
	if element == CardData.Element.FIRE:
		for unit in _owners(sim, &"battle_flame"):
			_do(sim, unit, &"battle_flame", func() -> void: _strengthen(sim, unit, _heroes(sim), FLAME_STRENGTH))


func on_card(sim: BattleSim, card: CardInstance) -> void:
	note_element(sim, int(card.data.element))
	for unit in _owners(sim, &"live_wire"):
		if sim.can_act(unit) and not rests(unit):
			_do(sim, unit, &"live_wire", func() -> void: sim.fusion_rules.moves._attack_now(sim, unit, 1))
	var hero := sim.unit_of(card)
	if _has(hero, &"card_shark") and not hero.flags.has("sharked"):
		hero.flags["sharked"] = true
		_do(sim, hero, &"card_shark", func() -> void: sim.request_draw(1))


## A hero used a SKILL.
func on_skill(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.team != BattleSim.Team.PLAYER or _busy:
		return
	_skills_used += 1
	if unit.gear_rules.has(&"trinity"):
		unit.flags["trinity"] = true
	for owner in _owners(sim, &"generator"):
		_do(sim, owner, &"generator", func() -> void: _strengthen(sim, owner, [owner] as Array[BattleUnit], GENERATOR_STRENGTH))
	if _skills_used % OATH_EVERY == 0:
		for owner in _owners(sim, &"guardians_oath"):
			_do(sim, owner, &"guardians_oath", func() -> void:
				for hero in _heroes(sim):
					sim.gain_block(hero))
	if unit.gear_rules.has(&"archmages_core"):
		unit.skill_magic += int(unit.gear_amounts[&"archmages_core"])
	if unit.gear_rules.has(&"storm_coil"):
		_do(sim, unit, &"storm_coil", func() -> void:
			for foe in sim.living(BattleSim.Team.ENEMY):
				if not sim.finished:
					sim.relic_damage(unit, foe, maxi(unit.skill_magic, unit.attack), CardData.Element.LIGHTNING))


# ---------------------------------------------------------------- hits

## Lone Hunter: points on every hit while no hero stands beside it.
func lone_points(sim: BattleSim, source: BattleUnit) -> int:
	if not _has(source, &"lone_hunter"):
		return 0
	var alone := _heroes(sim).all(func(u: BattleUnit) -> bool: return u == source or BattleSim.cells_apart(u.cell, source.cell) > 1)
	return LONE_POINTS * source.level if alone else 0


## Swift Strikes: the first attack of each turn.
func forced_crit(source: BattleUnit) -> bool:
	return source.gear_rules.has(&"swift_strikes") and int(source.flags.get("turn_attacks", 0)) == 0


func after_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit, strength: int) -> void:
	if unit.team != BattleSim.Team.PLAYER or foe.is_commander:
		return
	unit.flags["turn_attacks"] = int(unit.flags.get("turn_attacks", 0)) + 1
	if _busy and not _has(unit, &"live_wire"):
		return
	if _has(unit, &"fire_splash") and foe.get_status(BattleUnit.Status.BURN) > 0:
		_do(sim, unit, &"fire_splash", func() -> void:
			for other in sim.living(BattleSim.Team.ENEMY):
				if other != foe and BattleSim.cells_apart(other.cell, foe.cell) <= 1 and not sim.finished:
					sim.deal_damage(unit, other, maxi(roundi(strength * SPLASH_SHARE), 1)))
	if _has(unit, &"piercing_shots") and unit.attacks_made % PIERCE_EVERY == 0:
		_pierce(sim, unit, &"piercing_shots", foe, strength)
	if unit.gear_rules.has(&"longwatch_rail") and unit.attacks_made % RAIL_EVERY == 0:
		_pierce(sim, unit, &"longwatch_rail", foe, strength)
	if _has(unit, &"static") and unit.attacks_made % STATIC_EVERY == 0 and foe.is_alive():
		_do(sim, unit, &"static", func() -> void: sim.add_status(foe, BattleUnit.Status.SHOCK, 1))
	if unit.gear_rules.has(&"fire_attack") and foe.is_alive() and not sim.finished:
		sim.relic_damage(unit, foe, int(unit.gear_amounts[&"fire_attack"]), CardData.Element.FIRE)
	if unit.gear_rules.has(&"thornheart") and foe.is_alive() and thorns(unit) > 0 and not sim.finished:
		_do(sim, unit, &"thornheart", func() -> void:
			sim.relic_damage(unit, foe, thorns(unit) * BattleUnit.THORNS_POWER, CardData.Element.EARTH))


## The rest of the row of `foe` takes the same hit.
func _pierce(sim: BattleSim, unit: BattleUnit, rule: StringName, foe: BattleUnit, strength: int) -> void:
	_do(sim, unit, rule, func() -> void:
		for other in sim.living(BattleSim.Team.ENEMY):
			if other != foe and other.cell.y == foe.cell.y and not sim.finished:
				sim.deal_damage(unit, other, strength))


## After any hit that reached its target. `removed`: HP it took.
func after_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, basic: bool, crit: bool) -> void:
	if _busy or sim.finished:
		return
	if source.team == BattleSim.Team.PLAYER and target.team == BattleSim.Team.ENEMY:
		if crit and _has(source, &"poison_touch") and target.is_alive():
			_do(sim, source, &"poison_touch", func() -> void: sim.add_status(target, BattleUnit.Status.POISON, TOUCH_POISON))
		if crit and source.gear_rules.has(&"deadly_eye") and target.is_alive() and removed > 0:
			_do(sim, source, &"deadly_eye", func() -> void:
				sim.lose_hp(target, maxi(roundi(removed * EYE_SHARE), 1), "Deadly Eye", source, false))
		if source.gear_rules.has(&"frost_edge") and target.is_alive() and not target.flags.has("frosted:" + source.id):
			target.flags["frosted:" + source.id] = true
			_do(sim, source, &"frost_edge", func() -> void: sim.add_status(target, BattleUnit.Status.SILENCE, 1))
		if source.gear_rules.has(&"life_leech") and removed > 0:
			_leech(sim, source)
	elif source.team == BattleSim.Team.ENEMY and target.team == BattleSim.Team.PLAYER and target.is_alive():
		if target.gear_rules.has(&"spiked_shell"):
			_do(sim, target, &"spiked_shell", func() -> void: sim.add_status(target, BattleUnit.Status.THORNS, 1))
		if not basic and _has(target, &"cold_armor") and source.is_alive():
			_do(sim, target, &"cold_armor", func() -> void: sim.add_status(source, BattleUnit.Status.SILENCE, 1))


## Life Leech; a full hero passes it on to the weakest.
func _leech(sim: BattleSim, unit: BattleUnit) -> void:
	var who := unit if unit.hp < unit.max_hp else sim._ranked(_heroes(sim), Effect.Target.WEAKEST_ALLY)
	if who.hp < who.max_hp:
		_do(sim, unit, &"life_leech", func() -> void: sim.heal(who, int(unit.gear_amounts[&"life_leech"]), unit))


## Block of `target` stopped a skill of `source`: Stone Skin.
func on_blocked(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> void:
	if target.gear_rules.has(&"stone_skin") and source != null and source.team != target.team and source.is_alive() and not _busy:
		_do(sim, target, &"stone_skin", func() -> void:
			sim.relic_damage(target, source, maxi(roundi(target.skill_armor * SKIN_DEFENSE), 1), CardData.Element.NEUTRAL))


## Shared Shield: whose Block meets a skill for a hero without any.
func shield_of(sim: BattleSim, target: BattleUnit) -> BattleUnit:
	if target.team != BattleSim.Team.PLAYER or target.is_commander or target.block > 0:
		return target
	for unit in _owners(sim, &"shared_shield"):
		if unit.block > 0 and BattleSim.cells_apart(unit.cell, target.cell) <= 1:
			return unit
	return target


func on_died(sim: BattleSim, unit: BattleUnit, killer: BattleUnit) -> void:
	if sim.finished or unit.is_commander:
		return
	if _owner(sim, &"grave_harvest") != null:
		_do(sim, _owner(sim, &"grave_harvest"), &"grave_harvest", func() -> void:
			for hero in _heroes(sim):
				sim.gain_mana(hero, GameRules.CHARGE_PER_TURN))
	if unit.team != BattleSim.Team.ENEMY:
		return
	var burn := unit.get_status(BattleUnit.Status.BURN)
	var fire := _owner(sim, &"spreading_fire")
	var next := _nearest(sim, unit.cell, unit)
	if burn > 0 and fire != null and next != null:
		_do(sim, fire, &"spreading_fire", func() -> void: sim.add_status(next, BattleUnit.Status.BURN, burn))
	for owner in _owners(sim, &"ancestral_strength"):
		_do(sim, owner, &"ancestral_strength", func() -> void: _strengthen(sim, owner, _heroes(sim), ANCESTRAL_STRENGTH))
	if killer != null and killer.is_alive() and killer.gear_rules.has(&"killer_instinct"):
		_do(sim, killer, &"killer_instinct", func() -> void: sim.request_hero_card(killer))


## Gold of a kill by a Headhunter, also for the last one.
func kill_gold(killer: BattleUnit) -> int:
	return HUNT_GOLD if _has(killer, &"headhunter") else 0


## After a heal of `amount` with `over` above max HP. `ticking`: Regen and the like.
func on_heal(sim: BattleSim, target: BattleUnit, over: int, ticking: bool) -> void:
	if _busy or target.team != BattleSim.Team.PLAYER or target.is_commander or target.summoned:
		return
	var glow := null if ticking else _owner(sim, &"morning_glow")
	if glow != null:
		_do(sim, glow, &"morning_glow", func() -> void:
			_strengthen(sim, glow, [target] as Array[BattleUnit], GLOW_STRENGTH))
	var foe := _nearest(sim, target.cell)
	if over > 0 and foe != null and _has(target, &"overflow"):
		_do(sim, target, &"overflow", func() -> void: sim.relic_damage(target, foe, over, int(target.element)))


## Soul Chain: a buff on this hero also goes to the heroes next to it. `work` gives it to one unit.
func share_buff(sim: BattleSim, target: BattleUnit, work: Callable) -> void:
	if _busy or not target.gear_rules.has(&"soul_chain"):
		return
	var near := _heroes(sim).filter(func(u: BattleUnit) -> bool: return u != target and BattleSim.cells_apart(u.cell, target.cell) <= 1)
	if near.is_empty():
		return
	var outer := _busy
	_busy = true
	for unit: BattleUnit in near:
		work.call(unit)
	_busy = outer


## Stats that depend on other stats, once all gear is on. Per item level the doubling ones only count once.
static func finish_stats(unit: BattleUnit) -> void:
	if unit.gear_rules.has(&"glass_heart"):
		unit.attack *= 2
		unit.skill_magic *= 2
	for half: StringName in [&"glass_heart", &"twin_soul"]:
		if unit.gear_rules.has(half):
			unit.max_hp = maxi(unit.max_hp / 2, 1)
			unit.hp = unit.max_hp
	if unit.gear_rules.has(&"colossus_plate"):
		unit.attack += unit.skill_armor
	if unit.gear_rules.has(&"duality_stone"):
		var both := unit.attack + unit.skill_magic
		unit.attack = both
		unit.skill_magic = both
