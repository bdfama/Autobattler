class_name BuffTileRules
extends RefCounted
## Rules of the buff tiles (BuffTileData): each works the whole fight for the hero that starts
## on it. One hook per moment; BattleSim.tile_rules is null when no hero stands on a tile.
## Stat changes are mods with a key that starts with "tile"; per-unit state is in flags "t_*".

const SLOW_KEY := "slow_hit"

## Heroes with a tile, in unit order.
var _heroes: Array[BattleUnit] = []
## Skills waiting to repeat: {"tick": int, "unit": BattleUnit, "skill": int (hero skill, -1 = none)}.
var _echoes: Array[Dictionary] = []
## The skill (everything of one cast_all) of a tile hero that is resolving.
var _cast: Dictionary = {}


## Hands each hero the tile of its start cell. Null when there is none.
static func create(sim: BattleSim) -> BuffTileRules:
	var rules_at_work: BuffTileRules = null
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and sim.layout.tiles.has(unit.cell):
			if rules_at_work == null:
				rules_at_work = BuffTileRules.new()
			unit.tile = sim.layout.tiles[unit.cell]
			unit.tile_cell = unit.cell
			rules_at_work._heroes.append(unit)
	return rules_at_work


static func _value(unit: BattleUnit, key: String) -> float:
	return float(unit.tile.values.get(key, 0))


## The unit's value of `key` when its tile has this rule, else `without`.
static func _of(unit: BattleUnit, rule: StringName, key: String, without: float = 0.0) -> float:
	if unit == null or unit.tile == null or unit.tile.rule != rule:
		return without
	return _value(unit, key)


static func _has(unit: BattleUnit, rule: StringName) -> bool:
	return unit != null and unit.tile != null and unit.tile.rule == rule


static func _below(unit: BattleUnit, percent: float) -> bool:
	return unit.hp * 100 < unit.max_hp * percent


func _report(sim: BattleSim, unit: BattleUnit) -> void:
	sim._emit("tile", {"unit": unit.id, "tile": String(unit.tile.id)})


## What happens until the returned source is put back counts for this hero's tile on the victory screen.
func _credit(sim: BattleSim, unit: BattleUnit) -> Dictionary:
	var previous := sim._source
	sim._source = FightSources.source(&"tile", unit.tile.id, unit.tile.display_name, unit)
	return previous


# ---------------------------------------------------------------- start

## Units are built, relics and wounds applied: everything that changes a hero for good.
func setup(sim: BattleSim) -> void:
	for unit in _heroes:
		_apply_mods(sim, unit)
		match unit.tile.rule:
			&"max_hp":
				var share := float(unit.hp) / unit.max_hp
				var more := unit.max_hp * _value(unit, "hp_percent") / 100.0 + _value(unit, "hp")
				unit.max_hp = maxi(int(round(unit.max_hp + more)), 1)
				unit.hp = clampi(int(round(unit.max_hp * share)), 1, unit.max_hp)
			&"range":
				unit.attack_range += int(_value(unit, "range"))
			&"far_damage":
				unit.attack_range = maxi(unit.attack_range, int(_value(unit, "range")))
			&"mana_cost":
				if unit.max_mana > 0:
					unit.charge_factor *= maxf(1.0 - _value(unit, "cost") / 100.0, 0.1)
					sim.set_bar(unit)
					unit.mana = mini(unit.mana, unit.max_mana - 1)
			&"start_mana":
				if unit.max_mana > 0:
					var start := int(round(unit.max_mana * _value(unit, "start") / 100.0))
					unit.mana = mini(maxi(unit.mana, start), unit.max_mana - 1)
			&"mana_regen":
				unit.charge_rate *= 1.0 + _value(unit, "percent") / 100.0


func _apply_mods(sim: BattleSim, unit: BattleUnit) -> void:
	var stats := {}
	for stat: String in unit.tile.mods:
		stats[stat] = _value(unit, unit.tile.mods[stat])
	if not stats.is_empty():
		var credited := _credit(sim, unit)
		sim.add_mod(unit, "tile", stats, 0.0)
		sim._source = credited
	# Bonus movement speed of the tile itself turns into Strength.
	if unit.tile.rule == &"move_to_attack":
		var attack := floorf(_value(unit, "move") / _value(unit, "step")) * _value(unit, "strength")
		if attack > 0.0:
			sim.add_mod(unit, "tile:move", {"strength": attack}, 0.0)


func on_start(sim: BattleSim) -> void:
	for unit in _heroes:
		if not unit.is_alive():
			continue
		_report(sim, unit)
		if unit.tile.rule == &"start_block":
			var credited := _credit(sim, unit)
			sim.gain_block(unit, roundi(_value(unit, "block") + unit.max_hp * _value(unit, "block_percent") / 100.0))
			sim._source = credited


## A revived hero lost its mods.
func on_revived(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.tile == null:
		return
	_apply_mods(sim, unit)
	_ally_bonus(sim, unit)


# ---------------------------------------------------------------- time

## Due echoes.
func on_tick(sim: BattleSim) -> void:
	for echo in _echoes.duplicate():
		if sim.tick < echo["tick"] or sim.finished:
			continue
		_echoes.erase(echo)
		var unit: BattleUnit = echo["unit"]
		if not unit.is_alive() or unit.flags.has("wake"):
			continue
		if unit.target == null or not unit.target.is_alive():
			unit.target = sim._find_target(unit)
		_report(sim, unit)
		sim.cast_all(unit, echo)


## Once per second, before statuses tick.
func on_second(sim: BattleSim) -> void:
	for unit in _heroes:
		if sim.finished:
			return
		match unit.tile.rule:
			&"burn_aura":
				if not unit.is_alive() or unit.flags.has("wake"):
					continue
				for foe in sim.living(BattleSim.Team.ENEMY):
					if BattleSim.cells_apart(unit.cell, foe.cell) <= int(_value(unit, "radius")):
						var credited := _credit(sim, unit)
						sim.lose_hp(foe, int(_value(unit, "damage")), "Burn", unit)
						sim._source = credited
			&"super_toxin":
				for foe in sim.living(BattleSim.Team.ENEMY):
					if _poisoned_by(foe, unit):
						var credited := _credit(sim, unit)
						sim.lose_hp(foe, maxi(int(round(foe.max_hp * _value(unit, "percent") / 100.0)), 1), "Poison", unit, false)
						sim._source = credited


## Switches the low HP bonuses on and off.
func sync(sim: BattleSim) -> void:
	for unit in _heroes:
		if unit.tile.rule != &"low_hp_mods" or not unit.is_alive():
			continue
		var on := _below(unit, _value(unit, "below"))
		var is_on := unit.mods.any(func(m: Dictionary) -> bool: return m["key"] == "tile:low")
		if on == is_on:
			continue
		if on:
			var stats := {}
			for stat: String in ["speed", "regen", "lifesteal"]:
				var key := "attacks" if stat == "speed" else stat
				if unit.tile.values.has(key):
					stats[stat] = _value(unit, key)
			var credited := _credit(sim, unit)
			sim.add_mod(unit, "tile:low", stats, 0.0)
			sim._source = credited
			_report(sim, unit)
		else:
			unit.mods = unit.mods.filter(func(m: Dictionary) -> bool: return m["key"] != "tile:low")
			sim._refresh_mods(unit)


# ---------------------------------------------------------------- movement

func stands_still(unit: BattleUnit) -> bool:
	return unit.tile != null and _value(unit, "still") > 0.0


## Factor on the time of a step, asked once per step: below 1 = walks faster.
func step_factor(sim: BattleSim, unit: BattleUnit) -> float:
	var percent := 0.0
	if unit.tile != null:
		match unit.tile.rule:
			# Only asked when the hero walks, so the first step already leaves the tile.
			&"move_speed", &"move_to_attack", &"move_after_leaving":
				percent = _value(unit, "move")
				if unit.tile.rule == &"move_after_leaving":
					# The same key again only renews it.
					sim.add_mod(unit, "tile:left", {"speed": _value(unit, "attacks")}, 0.0)
			&"low_hp_mods":
				if _below(unit, _value(unit, "below")):
					percent = _value(unit, "move")
	return 1.0 / (1.0 + maxf(percent, 0.0) / 100.0)


# ---------------------------------------------------------------- skills

## One cast_all of a tile hero starts; `echo` is the queued repeat or empty.
## Returns the cast that was resolving, for end_cast().
func begin_cast(sim: BattleSim, unit: BattleUnit, echo: Dictionary) -> Dictionary:
	var previous := _cast
	_cast = {}
	if unit.tile == null:
		return previous
	_cast = {"unit": unit, "factor": 1.0, "crit": false, "echo": 1.0, "hits": {}}
	# The repeat of the Echo perk is full strength and no new cast.
	if echo.has("perk"):
		return previous
	if not echo.is_empty():
		_cast["echo"] = _of(unit, &"echo", "percent", 100.0) / 100.0
		return previous
	var casts := int(unit.flags.get("t_casts", 0)) + 1
	unit.flags["t_casts"] = casts
	match unit.tile.rule:
		&"first_skill":
			if casts == 1:
				_cast["factor"] = _value(unit, "percent") / 100.0
				_report(sim, unit)
		&"skill_crit":
			if casts % int(_value(unit, "every")) == 0:
				_cast["crit"] = true
				_report(sim, unit)
		&"echo":
			_echoes.append({"tick": sim.tick + int(round(_value(unit, "seconds") * BattleSim.TICKS_PER_SECOND)),
				"unit": unit, "skill": unit.next_skill if not unit.hero_skills.is_empty() else -1})
	return previous


func end_cast(sim: BattleSim, previous: Dictionary) -> void:
	var cast := _cast
	_cast = {}
	if not cast.is_empty():
		_chain(sim, cast)
	_cast = previous


## echo_scale() for a hit, which is not rounded yet.
func echo_hit(amount: float) -> float:
	if _cast.is_empty() or _cast["echo"] == 1.0:
		return amount
	return maxf(amount * _cast["echo"], 1.0)


## Power of an echo: damage, healing, block and status amounts.
func echo_scale(amount: int) -> int:
	if _cast.is_empty() or _cast["echo"] == 1.0:
		return amount
	return maxi(int(round(amount * _cast["echo"])), 1)


func _casting(source: BattleUnit) -> bool:
	return not _cast.is_empty() and _cast["unit"] == source


## Remembers the enemies a skill hit, for the jump.
func note_skill_hit(source: BattleUnit, target: BattleUnit, raw: int, element: int) -> void:
	if not _casting(source) or not _has(source, &"chain") or target.team == source.team:
		return
	var hits: Dictionary = _cast["hits"]
	if not hits.has(target) or raw > hits[target]["raw"]:
		hits[target] = {"raw": raw, "element": element}


## Jumps from the hardest hit enemy to the nearest ones the skill did not hit.
func _chain(sim: BattleSim, cast: Dictionary) -> void:
	var unit: BattleUnit = cast["unit"]
	var hits: Dictionary = cast["hits"]
	if hits.is_empty() or sim.finished:
		return
	var first: BattleUnit = null
	for foe: BattleUnit in hits:
		if first == null or hits[foe]["raw"] > hits[first]["raw"]:
			first = foe
	var rest := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return not hits.has(u) and not u.flags.has("wake"))
	var amount := int(round(hits[first]["raw"] * _value(unit, "percent") / 100.0))
	for i in int(_value(unit, "count")):
		if rest.is_empty() or sim.finished:
			return
		var next: BattleUnit = rest[0]
		for foe: BattleUnit in rest:
			if BattleSim._distance_sq(foe.cell, first.cell) < BattleSim._distance_sq(next.cell, first.cell):
				next = foe
		rest.erase(next)
		var credited := _credit(sim, unit)
		sim.relic_damage(unit, next, amount, hits[first]["element"])
		sim._source = credited


# ---------------------------------------------------------------- damage

## Percent of a skill of this hero that ignores Block.
## Also the basic attacks of a "true_physical" hero.
func skill_pierce(source: BattleUnit) -> int:
	if not _casting(source) and _has(source, &"true_physical"):
		return 100
	return int(_of(source, &"skill_pierce", "pierce")) if _casting(source) else 0


func is_true(source: BattleUnit, magic: bool) -> bool:
	return not magic and _has(source, &"true_physical")


## Extra factor that turns this hit into a crit; 0 = the tile does nothing.
func forced_crit(source: BattleUnit, target: BattleUnit, basic: bool, crit: bool, crit_factor: float, reacting: bool) -> float:
	if basic and _has(source, &"mega_crit") and source.attacks_made % int(_value(source, "every")) == 0:
		# Replaces the normal crit multiplier.
		return _value(source, "percent") / 100.0 / (crit_factor if crit else 1.0)
	if crit:
		return 0.0
	if basic and _has(source, &"backstab") and source.team != target.team \
			and (source.cell.y < target.cell.y or (target.target != null and target.target != source)):
		return crit_factor
	if not basic and not reacting and _casting(source) and _cast["crit"]:
		return crit_factor
	return 0.0


func damage_factor(sim: BattleSim, source: BattleUnit, target: BattleUnit, reacting: bool) -> float:
	var factor := 1.0
	if source.tile != null and source.team != target.team:
		match source.tile.rule:
			&"far_damage":
				if BattleSim.cells_apart(source.cell, target.cell) >= int(_value(source, "distance")):
					factor += _value(source, "damage") / 100.0
			&"low_target_damage":
				if _below(target, _value(source, "below")):
					factor += _value(source, "damage") / 100.0
			&"isolated_damage":
				if not sim.living(target.team).any(func(u: BattleUnit) -> bool:
						return u != target and BattleSim.cells_apart(u.cell, target.cell) <= 1):
					factor += _value(source, "damage") / 100.0
		if not reacting and _casting(source):
			factor *= _cast["factor"]
	# A poisoned enemy of a Super Toxin hero hits softer.
	if source.team == BattleSim.Team.ENEMY:
		for hero in _heroes:
			if _has(hero, &"super_toxin") and _poisoned_by(source, hero):
				factor *= 1.0 - _value(hero, "weak") / 100.0
				break
	return factor


func _poisoned_by(foe: BattleUnit, hero: BattleUnit) -> bool:
	return foe.get_status(BattleUnit.Status.POISON) > 0 and foe.status_sources.get(BattleUnit.Status.POISON, "") == hero.id


## Damage a hero is about to take: the opening guard, then a guardian next to it takes a share.
## Returns what is left for the target.
func incoming(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int) -> int:
	if amount <= 0 or target.team != BattleSim.Team.PLAYER or target.is_commander:
		return amount
	amount = guarded(sim, target, amount)
	if _has(target, &"guardian"):
		return amount
	for hero in _heroes:
		if not _has(hero, &"guardian") or not hero.is_alive() or hero.flags.has("wake") \
				or BattleSim.cells_apart(hero.cell, target.cell) > 1:
			continue
		var moved := roundi(amount * _value(hero, "share") / 100.0)
		if moved > 0:
			sim.lose_hp(hero, maxi(int(round(moved * (1.0 - _value(hero, "less") / 100.0))), 1), "Guard", source)
		return amount - moved
	return amount


## Less damage in the opening.
func guarded(sim: BattleSim, target: BattleUnit, amount: int) -> int:
	if _has(target, &"opening_guard") and sim.tick < _value(target, "seconds") * BattleSim.TICKS_PER_SECOND:
		return int(round(amount * (1.0 - _value(target, "less") / 100.0)))
	return amount


## After a hit of deal_damage: reflect, melee lifesteal, crit mana and executes.
func after_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int, blocked: int, basic: bool, crit: bool) -> void:
	if source.team == target.team:
		return
	if _has(target, &"reflect") and source.is_alive() and not source.is_commander and not sim.finished:
		var back := int(round((removed + blocked) * _value(target, "percent") / 100.0))
		if back > 0:
			var credited := _credit(sim, target)
			sim.lose_hp(source, back, "Reflect", target)
			sim._source = credited
	if source.tile != null and source.is_alive() and not sim.finished:
		match source.tile.rule:
			&"melee_lifesteal":
				if basic and BattleSim.cells_apart(source.cell, target.cell) <= 1:
					var stored: float = source.flags.get("t_leech", 0.0) + removed * _value(source, "lifesteal") / 100.0
					var whole := int(stored + 0.0001)
					source.flags["t_leech"] = stored - whole
					if whole > 0 and sim.wants_heal(source):
						var credited := _credit(sim, source)
						sim.heal(source, whole, source)
						sim._source = credited
			&"crit_mana":
				if crit:
					sim.add_mana(source, GameRules.charge_share(int(_value(source, "mana"))))
			&"execute_hit":
				if _below(target, _value(source, "below")):
					_execute(sim, source, target)
	after_loss(sim, target)


## After any HP loss: Throne of Death.
func after_loss(sim: BattleSim, target: BattleUnit) -> void:
	if target.team != BattleSim.Team.ENEMY:
		return
	for hero in _heroes:
		if _has(hero, &"execute_all") and hero.is_alive() and _below(target, _value(hero, "below")):
			_execute(sim, hero, target)
			return


func _execute(sim: BattleSim, hero: BattleUnit, target: BattleUnit) -> void:
	if sim.finished or not target.is_alive() or target.flags.has("t_execute") or target.flags.has("wake"):
		return
	target.flags["t_execute"] = true
	_report(sim, hero)
	var credited := _credit(sim, hero)
	sim.lose_hp(target, target.hp, "Execute", hero)
	sim._source = credited
	target.flags.erase("t_execute")


# ---------------------------------------------------------------- basic attacks

## The first basic attacks against this hero do nothing.
func negates(sim: BattleSim, attacker: BattleUnit, foe: BattleUnit) -> bool:
	if attacker.team != BattleSim.Team.ENEMY or not _has(foe, &"negate_attacks"):
		return false
	var used := int(foe.flags.get("t_negated", 0))
	if used >= int(_value(foe, "hits")):
		return false
	foe.flags["t_negated"] = used + 1
	_report(sim, foe)
	return true


## Percent of attack per hit when this basic attack strikes twice, else 0.
func twin_percent(unit: BattleUnit) -> float:
	return _of(unit, &"twin_first", "percent") if unit.attacks_made == 1 else 0.0


func after_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> void:
	if unit.tile == null or not foe.is_alive() or foe.is_commander or sim.finished:
		return
	match unit.tile.rule:
		&"slow_hit":
			sim.add_mod(foe, SLOW_KEY, {"speed": -_value(unit, "slow_attacks")}, _value(unit, "seconds"))
		&"super_toxin":
			var caster := sim._caster
			sim._caster = unit
			var credited := _credit(sim, unit)
			sim.add_status(foe, BattleUnit.Status.POISON, int(_value(unit, "stacks")))
			sim._source = credited
			sim._caster = caster


# ---------------------------------------------------------------- survival

func immune(unit: BattleUnit, status: BattleUnit.Status) -> bool:
	return _has(unit, &"no_dots") and status in [BattleUnit.Status.BURN, BattleUnit.Status.POISON]


## "Cannot die" after the Lionheart save.
func undying(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.tick < int(unit.flags.get("t_undying", 0))


## After a loss of HP, before relics that cheat death. Each tile works once per fight.
func save(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.tile == null or unit.flags.has("t_saved"):
		return
	match unit.tile.rule:
		&"emergency_heal":
			if unit.hp * 100 > unit.max_hp * _value(unit, "below"):
				return
			unit.flags["t_saved"] = true
			_report(sim, unit)
			var reacting := sim._reacting
			sim._reacting = false
			var credited := _credit(sim, unit)
			sim.heal(unit, int(_value(unit, "heal")), unit)
			sim._source = credited
			sim._reacting = reacting
		&"immortal":
			if unit.is_alive():
				return
			unit.flags["t_saved"] = true
			unit.flags["t_undying"] = sim.tick + int(round(_value(unit, "seconds") * BattleSim.TICKS_PER_SECOND))
			unit.hp = 1
			_report(sim, unit)
		&"rewind":
			if unit.is_alive():
				return
			unit.flags["t_saved"] = true
			unit.hp = clampi(int(round(unit.max_hp * _value(unit, "hp") / 100.0)), 1, unit.max_hp)
			_report(sim, unit)
			sim.place_unit(unit, sim._free_cell(Vector2(unit.tile_cell), unit))
			unit.target = null
			sim.report_hp(unit, "Rewind", unit.hp)


## True while healing above full HP still does something for this hero.
func overheals(unit: BattleUnit) -> bool:
	return _has(unit, &"overheal_block") and unit.block < roundi(unit.max_hp * _value(unit, "cap") / 100.0)


## Turns overheal into block; returns what is left of it.
func overheal(sim: BattleSim, unit: BattleUnit, over: int) -> int:
	if over <= 0 or not overheals(unit):
		return over
	var gain := mini(over, roundi(unit.max_hp * _value(unit, "cap") / 100.0) - unit.block)
	unit.block += gain
	unit.stats["shield"] += gain
	var credited := _credit(sim, unit)
	sim._booked(unit)["shield"] += gain
	sim._source = credited
	sim._emit("block", {"target": unit.id, "amount": gain, "block": unit.block})
	return over - gain


# ---------------------------------------------------------------- deaths

func on_died(sim: BattleSim, unit: BattleUnit, killer: BattleUnit) -> void:
	if unit.is_commander:
		return
	if unit.team == BattleSim.Team.ENEMY:
		if _has(killer, &"kill_teleport") and killer.is_alive() and not sim.finished:
			_teleport_behind_weakest(sim, killer)
		return
	for hero in _heroes:
		if hero != unit and _has(hero, &"ally_death_mods") and hero.is_alive():
			hero.flags["t_deaths"] = int(hero.flags.get("t_deaths", 0)) + 1
			_report(sim, hero)
			_ally_bonus(sim, hero)
	if _has(unit, &"death_blast") and not sim.finished:
		_report(sim, unit)
		var amount := int(round(unit.max_hp * _value(unit, "percent") / 100.0))
		for foe in sim.living(BattleSim.Team.ENEMY):
			if BattleSim.cells_apart(unit.cell, foe.cell) <= int(_value(unit, "radius")):
				var credited := _credit(sim, unit)
				sim.relic_damage(unit, foe, amount, CardData.Element.NEUTRAL)
				sim._source = credited


func _ally_bonus(sim: BattleSim, unit: BattleUnit) -> void:
	var deaths := int(unit.flags.get("t_deaths", 0))
	if deaths > 0:
		sim.add_mod(unit, "tile:ally", {"strength": _value(unit, "strength") * deaths, "speed": _value(unit, "attacks") * deaths}, 0.0)


func _teleport_behind_weakest(sim: BattleSim, unit: BattleUnit) -> void:
	var prey: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if not foe.flags.has("wake") and (prey == null or foe.hp < prey.hp):
			prey = foe
	if prey != null and sim.place_behind(unit, prey):
		_report(sim, unit)
