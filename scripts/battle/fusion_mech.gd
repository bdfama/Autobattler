class_name FusionMech
extends FusionSet
## The fusion skills of the Mech heroes.

const IDS: Array[StringName] = [&"cryo_frame", &"stormpiercer", &"bloom_engine", &"titan_relay", &"hellcoil",
	&"gravemind_unit", &"voltstrider"]

## Titanfall: from the jump to the landing.
const AIR_SECONDS := 0.6


func handles(id: StringName) -> bool:
	return IDS.has(id)


func cast(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	match data.id:
		&"cryo_frame":
			return _absolute_zero(core, sim, made)
		&"stormpiercer":
			return _eye_of_the_storm(core, sim, made)
		&"bloom_engine":
			_repair_swarm(core, sim, made)
		&"titan_relay":
			_titanfall(core, sim, made)
		&"hellcoil":
			return _overheat(core, sim, made)
		&"gravemind_unit":
			return _takeover(core, sim, made)
		&"voltstrider":
			return _chain_blink(core, sim, made)
	return []


# ---------------------------------------------------------------- casts

func _absolute_zero(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	core._announce(sim, made, foes, _cells_of(foes), data.value("freeze"))
	core._last(sim, made, &"cryo", data.value("freeze"), [], {"frozen": foes.duplicate()})
	for foe in foes:
		# Bosses halve a stun: 2 s here is 1 s on them.
		sim.stun(foe, int(round(data.value("freeze") * BattleSim.TICKS_PER_SECOND)))
	core._hit(sim, made, foes, "damage_power")
	return foes


func _eye_of_the_storm(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var middle := Vector2.ZERO
	for foe in foes:
		middle += Vector2(foe.cell) / foes.size()
	var point := foes[0].cell
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			if sim.layout.has_cell(Vector2i(x, y)) \
					and middle.distance_squared_to(Vector2(x, y)) < middle.distance_squared_to(Vector2(point)):
				point = Vector2i(x, y)
	core._announce(sim, made, foes, [point], 0.0)
	core.step(sim, made, "pull", foes, [point])
	# Nearest first, so the ones behind can close up. Bosses stay.
	var center := Vector2(point)
	var rest := foes.filter(func(u: BattleUnit) -> bool: return not u.is_boss)
	while not rest.is_empty():
		var next: BattleUnit = rest[0]
		for foe: BattleUnit in rest:
			if center.distance_squared_to(Vector2(foe.cell)) < center.distance_squared_to(Vector2(next.cell)):
				next = foe
		rest.erase(next)
		var cell := sim._free_cell(center, next)
		if center.distance_squared_to(Vector2(cell)) < center.distance_squared_to(Vector2(next.cell)):
			sim.place_unit(next, cell)
			next.target = null
	core._hit(sim, made, foes, "damage_power")
	return foes


func _repair_swarm(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var heroes := sim.living(BattleSim.Team.PLAYER)
	core._announce(sim, made, heroes, _cells_of(heroes), data.value("seconds"))
	core._last(sim, made, &"swarm", data.value("seconds"))
	for hero in heroes:
		sim.heal(hero, _amount(made, "heal_power"), unit)


## In the air it can't be hit; the damage comes when it lands (`_crash`).
func _titanfall(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return
	# The clicked enemy, else the cell with most enemies on and around it; ties: the nearest jump.
	var crater := foes[0].cell
	var most := 0
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var cell := Vector2i(x, y)
			if not sim.layout.has_cell(cell):
				continue
			var count := _around(foes, cell).size()
			if count > most or (count == most and BattleSim.cells_apart(cell, unit.cell) < BattleSim.cells_apart(crater, unit.cell)):
				crater = cell
				most = count
	if sim.chosen_foe() != null:
		crater = sim.chosen_foe().cell
	core._announce(sim, made, _around(foes, crater), [crater], AIR_SECONDS)
	core.step(sim, made, "launch", [unit], [crater])
	core._last(sim, made, &"titan", AIR_SECONDS, [], {"crater": crater})
	core.hide_unit(sim, unit)


func _crash(core: FusionRules, sim: BattleSim, made: Dictionary, crater: Vector2i) -> void:
	var unit: BattleUnit = made["unit"]
	if sim.finished or not unit.is_alive():
		return
	var hit := _around(sim.living(BattleSim.Team.ENEMY), crater)
	core._hit(sim, made, hit, "damage_power")
	if not unit.is_alive():
		return
	for foe in hit:
		if foe.is_alive() and not foe.is_boss:
			_knock(sim, foe, crater)
	core.move_near(sim, unit, Vector2(crater))
	unit.target = null
	core.step(sim, made, "land", hit, [crater])


## One cell further from the crater, or the best free cell beside it; stays when boxed in.
func _knock(sim: BattleSim, foe: BattleUnit, crater: Vector2i) -> void:
	var away := Vector2i(signi(foe.cell.x - crater.x), signi(foe.cell.y - crater.y))
	var goal := foe.cell + (away if away != Vector2i.ZERO else Vector2i(0, -1))
	var best := foe.cell
	var best_score := Vector2(crater).distance_squared_to(Vector2(foe.cell))
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var cell := foe.cell + Vector2i(dx, dy)
			if not sim.layout.has_cell(cell) or sim.unit_at(cell) != null:
				continue
			var score := Vector2(crater).distance_squared_to(Vector2(cell)) + (100.0 if cell == goal else 0.0)
			if score > best_score:
				best = cell
				best_score = score
	if best != foe.cell:
		sim.place_unit(foe, best)
		foe.target = null


## Vents on its target first, then speeds up.
func _overheat(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	core._announce(sim, made, [unit], [unit.cell], data.value("seconds"))
	core._last(sim, made, &"overheat", data.value("seconds"), [],
		{"haste": data.value("haste"), "paid": 0, "kills": unit.stats["kills"], "dies_with": true})
	unit.attack_cooldown = minf(unit.attack_cooldown, unit.attack_interval_ticks() / data.value("haste"))
	var hit: Array[BattleUnit] = []
	var foes := sim.living(BattleSim.Team.ENEMY)
	if not foes.is_empty():
		hit.append(FusionRules.front_foe(sim, unit, foes))
		core._hit(sim, made, hit, "damage_power")
	return hit


## The weakest enemy that is no boss changes sides: like a summoned helper until given back.
func _takeover(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var prey: BattleUnit = null
	for foe in foes:
		if not foe.is_boss and (prey == null or foe.hp < prey.hp):
			prey = foe
	if sim.chosen_foe() != null:
		prey = sim.chosen_foe()
	elif prey == null:
		prey = foes[0]
	var boss := prey.is_boss
	var hit: Array[BattleUnit] = [prey]
	core._announce(sim, made, hit, [prey.cell], 0.0 if boss else data.value("seconds"))
	if boss:
		# Bosses halve a stun: 1 s. Before the hit, or a reaction with a shorter Stun takes its place.
		sim.stun(prey, int(round(data.value("stun") * BattleSim.TICKS_PER_SECOND)))
	core._hit(sim, made, hit, "damage_power")
	if sim.finished or not prey.is_alive():
		return hit
	if boss:
		core.step(sim, made, "stun", hit, [prey.cell])
		return hit
	core._last(sim, made, &"takeover", data.value("seconds"), [], {"victim_unit": prey})
	core.take_over(sim, made, prey, data.value("percent") / 100.0)
	core.step(sim, made, "takeover", hit, [prey.cell])
	return hit


## A flash along the nearest enemies one after the other; the hero itself never leaves its cell.
func _chain_blink(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var rest := sim.living(BattleSim.Team.ENEMY)
	var hit: Array[BattleUnit] = []
	core._announce(sim, made, [], [], 0.0)
	var from := unit.cell
	while hit.size() < int(data.value("targets")) and not rest.is_empty() and not sim.finished and unit.is_alive():
		var next := rest[0]
		for foe in rest:
			if BattleSim.cells_apart(foe.cell, from) < BattleSim.cells_apart(next.cell, from):
				next = foe
		if hit.is_empty() and rest.has(sim.chosen_foe()):
			next = sim.chosen_foe()
		rest.erase(next)
		if not next.is_alive():
			continue
		core.step(sim, made, "blink", [next], [from, next.cell])
		from = next.cell
		hit.append(next)
		core._hit(sim, made, [next] as Array[BattleUnit], "damage_power")
	if unit.is_alive():
		core.step(sim, made, "home", [unit], [unit.cell])
		sim.gain_block(unit, _amount(made, "block_power"))
	return hit


# ---------------------------------------------------------------- hooks

## Overheat: a kill of this hero pays back the HP it burned.
func on_tick(core: FusionRules, sim: BattleSim) -> void:
	for effect in core._active:
		if effect["kind"] == &"overheat":
			_refuel(core, sim, effect)


func _refuel(core: FusionRules, sim: BattleSim, effect: Dictionary) -> void:
	var unit: BattleUnit = effect["unit"]
	if unit.stats["kills"] <= effect["kills"] or not unit.is_alive() or sim.finished:
		return
	effect["kills"] = unit.stats["kills"]
	var paid: int = effect["paid"]
	effect["paid"] = 0
	core.step(sim, effect["cast"], "refuel", [unit], [unit.cell])
	if paid > 0:
		sim.heal(unit, paid, unit)


func second(_core: FusionRules, sim: BattleSim, effect: Dictionary) -> void:
	if effect["kind"] != &"overheat":
		return
	var unit: BattleUnit = effect["unit"]
	var data: FusionSkillData = effect["cast"]["data"]
	# Never the last point.
	var cost := mini(maxi(int(round(unit.max_hp * data.value("cost") / 100.0)), 1), unit.hp - 1)
	if cost <= 0 or sim.finished:
		return
	var before := unit.hp
	sim.lose_hp(unit, cost, "Overheat", unit)
	effect["paid"] += maxi(before - unit.hp, 0)


func finish(core: FusionRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var unit: BattleUnit = effect["unit"]
	match effect["kind"]:
		&"cryo":
			var thawed: Array = effect["frozen"].filter(func(u: BattleUnit) -> bool: return u.is_alive())
			core.step(sim, made, "thaw", thawed, _cells_of(thawed))
		&"titan":
			core.reveal(unit)
			_crash(core, sim, made, effect["crater"])
		&"overheat":
			_refuel(core, sim, effect)
			core.step(sim, made, "cooldown", [unit], [unit.cell])
		&"takeover":
			var prey: BattleUnit = effect["victim_unit"]
			if prey.is_alive() and prey.flags.has("taken"):
				core.give_back(sim, prey)
				core.step(sim, made, "release", [prey], [prey.cell])


# ---------------------------------------------------------------- helpers

func _amount(made: Dictionary, key: String) -> int:
	var data: FusionSkillData = made["data"]
	return HeroSkill.amount(made["power"], data.value(key), 1.0)


func _cells_of(units: Array) -> Array:
	return units.map(func(u: BattleUnit) -> Vector2i: return u.cell)


## The units on and around a cell.
func _around(units: Array[BattleUnit], cell: Vector2i) -> Array[BattleUnit]:
	var near: Array[BattleUnit] = []
	near.assign(units.filter(func(u: BattleUnit) -> bool: return BattleSim.cells_apart(u.cell, cell) <= 1))
	return near
