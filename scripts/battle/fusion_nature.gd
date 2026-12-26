class_name FusionNature
extends FusionSet
## The fusion skills of the Nature heroes of the second batch.

const IDS: Array[StringName] = [&"tidebloom", &"vesperthorn", &"frostfern", &"gloomorchid", &"dawnseeder",
	&"rootquake", &"cinderbark", &"nightivy", &"lumenleaf", &"sporeveil", &"thornmaw", &"ashblossom",
	&"moonwillow", &"prismroot"]

## Frozen enemies whose ice was hit, shattering on the next tick: {"unit", "cell", "cast"}.
var _shards: Array[Dictionary] = []
## Enemies that come back as a mushroom on the next tick: {"cell", "cast"}.
var _spores: Array[Dictionary] = []
## Hero id -> the Prism Split that flagged it.
var _splits: Dictionary = {}


func handles(id: StringName) -> bool:
	return IDS.has(id)


func cast(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	match data.id:
		&"tidebloom":
			_tide(core, sim, made)
		&"vesperthorn":
			return _strangle(core, sim, made)
		&"frostfern":
			return _glass_garden(core, sim, made)
		&"gloomorchid":
			return _orchid(core, sim, made)
		&"dawnseeder":
			_turrets(core, sim, made)
		&"rootquake":
			return _faultline(core, sim, made)
		&"cinderbark":
			_ember_shell(core, sim, made)
		&"nightivy":
			return _thousand_eyes(core, sim, made)
		&"lumenleaf":
			_prism_split(core, sim, made)
		&"sporeveil":
			return _mushroom_kin(core, sim, made)
		&"thornmaw":
			return _devour(core, sim, made)
		&"ashblossom":
			_ash_rebirth(core, sim, made)
		&"moonwillow":
			_moon_bond(core, sim, made)
		&"prismroot":
			return _rainbow(core, sim, made)
	return []


# ---------------------------------------------------------------- casts

func _tide(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	core._announce(sim, made, sim.living(BattleSim.Team.PLAYER), [], 0.0)
	if not unit.flags.has("tide_used"):
		var back := sim.revive(BattleSim.Team.PLAYER, int(data.value("percent")))
		if back != null:
			unit.flags["tide_used"] = true
			core.step(sim, made, "revive", [back], [back.cell])
			return
	var heroes := sim.living(BattleSim.Team.PLAYER)
	core.step(sim, made, "wave", heroes, [])
	for hero in HealRules.with_you(sim, heroes):
		sim.heal(hero, _amount(made, "heal_power"), unit)


func _strangle(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var prey := foes[0]
	var front := foes[0].cell.y
	for foe in foes:
		if foe.cell.y < prey.cell.y:
			prey = foe
		front = maxi(front, foe.cell.y)
	if sim.chosen_foe() != null:
		prey = sim.chosen_foe()
	var hit: Array[BattleUnit] = [prey]
	core._announce(sim, made, hit, [prey.cell], 0.0)
	if not prey.is_boss and not UnitPassives.has(prey, &"rooted") and prey.cell.y < front:
		var from := prey.cell
		var cell := _row_cell(sim, front, from.x)
		if cell.x < 0:
			cell = sim._free_cell(Vector2(from.x, front), prey)
		if cell.y > from.y:
			sim.place_unit(prey, cell)
			prey.target = null
			core.step(sim, made, "pull", hit, [from, cell])
	core._hit(sim, made, hit, "damage_power")
	if prey.is_alive() and not sim.finished:
		sim.add_status(prey, BattleUnit.Status.STUN, GameRules.stun_units(HeroSkill.STUN_TURNS))
	return hit


func _glass_garden(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var rest := sim.living(BattleSim.Team.ENEMY)
	var frozen: Array[BattleUnit] = []
	while frozen.size() < int(data.value("targets")) and not rest.is_empty():
		var next := sim.chosen_foe() if rest.has(sim.chosen_foe()) else sim._closest_to_source(unit, rest)
		rest.erase(next)
		frozen.append(next)
	core._announce(sim, made, frozen, frozen.map(func(u: BattleUnit) -> Vector2i: return u.cell), data.value("freeze"))
	core._last(sim, made, &"glass", data.value("freeze"), [], {"ice": frozen.duplicate()})
	for foe in frozen:
		# Bosses halve a stun: 2 s here is 1 s on them.
		var turns := minf(data.value("freeze"), 0.4) if foe.is_boss else data.value("freeze")
		sim.stun(foe, sim.ticks(turns))
	return frozen


func _orchid(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var prey := foes[0]
	for foe in foes:
		if foe.max_hp > prey.max_hp or (foe.max_hp == prey.max_hp and foe.attack > prey.attack):
			prey = foe
	if sim.chosen_foe() != null:
		prey = sim.chosen_foe()
	var hit: Array[BattleUnit] = [prey]
	core._announce(sim, made, hit, [prey.cell], data.value("turns"))
	# Before the kiss itself, so that counts too.
	core._last(sim, made, &"orchid", data.value("turns"), [], {"victim": prey, "taken": 0})
	core._hit(sim, made, hit, "damage_power")
	return hit


func _turrets(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var data: FusionSkillData = made["data"]
	var spots: Array[Vector2i] = []
	for column: int in [1, 3, 5]:
		var best := Vector2i(-1, -1)
		for y in range(BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT):
			for x in BattleSim.BOARD_WIDTH:
				var cell := Vector2i(x, y)
				if sim.layout.has_cell(cell) and sim.unit_at(cell) == null and not spots.has(cell) \
						and (best.x < 0 or _off(cell, column) < _off(best, column)):
					best = cell
		if best.x >= 0:
			spots.append(best)
	core._announce(sim, made, [], spots, data.value("turns"))
	core._last(sim, made, &"flowers", data.value("turns"), spots)


## How far a cell is from the place a flower wants: its column, near the front.
func _off(cell: Vector2i, column: int) -> int:
	return absi(cell.x - column) * 2 + absi(cell.y - BattleSim.PLAYER_FIRST_ROW - 1)


func _faultline(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var column := core._fullest_line(sim, foes, made["unit"], false)
	var hit: Array[BattleUnit] = []
	hit.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.x == column))
	var cells: Array[Vector2i] = []
	for y in BattleSim.BOARD_HEIGHT:
		if sim.layout.has_cell(Vector2i(column, y)):
			cells.append(Vector2i(column, y))
	core._announce(sim, made, hit, cells, 0.0)
	core._hit(sim, made, hit, "damage_power")
	for foe in hit:
		# Bosses halve it to 1 s.
		sim.stun(foe, sim.ticks(data.value("stun")))
	return hit


func _ember_shell(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	core._announce(sim, made, [unit], [unit.cell], data.value("turns"))
	# The hero SKILL counts in points per hero level, the fusion skill in percent.
	var flat := made["data"] is HeroMoveData
	core._last(sim, made, &"shell", data.value("turns"), [], {"taken": 0, "dies_with": true,
		"hurt" if flat else "less": int(data.value("less")) * unit.level if flat else data.value("less")})


## Arrows resolve at once; a kill adds one, at most `extra` times.
func _thousand_eyes(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var unit: BattleUnit = made["unit"]
	var hit: Array[BattleUnit] = []
	core._announce(sim, made, [], [], 0.0)
	var arrows := int(data.value("arrows"))
	var extra := int(data.value("extra"))
	while arrows > 0 and not sim.finished and unit.is_alive():
		var foes := sim.living(BattleSim.Team.ENEMY)
		if foes.is_empty():
			break
		var prey := foes[0]
		for foe in foes:
			if foe.hp < prey.hp:
				prey = foe
		arrows -= 1
		core.step(sim, made, "arrow", [prey], [prey.cell])
		core._hit(sim, made, [prey] as Array[BattleUnit], "arrow_power")
		if not hit.has(prey):
			hit.append(prey)
		if not prey.is_alive() and extra > 0:
			extra -= 1
			arrows += 1
	return hit


func _prism_split(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var others: Array[BattleUnit] = []
	others.assign(sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool:
		return u != unit and not u.hero_skills.is_empty()))
	core._announce(sim, made, others, others.map(func(u: BattleUnit) -> Vector2i: return u.cell), 0.0)
	for hero in others:
		hero.flags["split"] = true
		_splits[hero.id] = made


## A puff of spores on every enemy; the window opens first, so its own kills count.
func _mushroom_kin(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	core._announce(sim, made, foes, foes.map(func(u: BattleUnit) -> Vector2i: return u.cell), data.value("turns"))
	core._last(sim, made, &"spores", data.value("turns"))
	core._hit(sim, made, foes, "damage_power")
	return foes


func _devour(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return foes
	var prey: BattleUnit = null
	for foe: BattleUnit in foes if sim.chosen_foe() == null else [sim.chosen_foe()]:
		if not foe.is_boss and foe.hp * 100 < foe.max_hp * int(data.value("below")) \
				and (prey == null or foe.hp * prey.max_hp < prey.hp * foe.max_hp):
			prey = foe
	var eaten := prey != null
	if not eaten:
		prey = FusionRules.front_foe(sim, unit, foes)
	var hit: Array[BattleUnit] = [prey]
	core._announce(sim, made, hit, [prey.cell], 0.0)
	core.step(sim, made, "devour" if eaten else "bite", hit, [prey.cell])
	if not eaten:
		core._hit(sim, made, hit, "bite_power")
		return hit
	sim.lose_hp(prey, prey.hp, "Devour", unit)
	if unit.is_alive():
		sim.add_status(unit, BattleUnit.Status.STRENGTH, HeroSkill.stacks(made["power"], (made["data"] as FusionSkillData).value("strength_power")))
		sim.heal(unit, _amount(made, "heal_power"), unit)
	return hit


func _ash_rebirth(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	core._announce(sim, made, [unit], [unit.cell], data.value("turns"))
	core._last(sim, made, &"ashes", data.value("turns"))
	core.hide_unit(sim, unit)


func _moon_bond(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var friend: BattleUnit = null
	for hero in sim.living(BattleSim.Team.PLAYER):
		if hero != unit and not core.is_hidden(hero) \
				and (friend == null or hero.hp * friend.max_hp < friend.hp * hero.max_hp):
			friend = hero
	var bonded: Array[BattleUnit] = [unit]
	if friend != null:
		bonded.append(friend)
	core._announce(sim, made, bonded, bonded.map(func(u: BattleUnit) -> Vector2i: return u.cell), data.value("turns"))
	core._last(sim, made, &"moon", data.value("turns"), [], {"friend": friend, "dies_with": true})


## Each bounce another element, the two halves first.
func _rainbow(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var data: FusionSkillData = made["data"]
	var elements: Array[int] = [int(unit.element)]
	for element: int in [unit.part_element] + range(CardData.Element.WATER, CardData.Element.size()):
		if element != CardData.Element.NEUTRAL and not elements.has(element):
			elements.append(element)
	var hit: Array[BattleUnit] = []
	var seen: Array[BattleUnit] = []
	var last: BattleUnit = null
	core._announce(sim, made, [], [], 0.0)
	for i in int(data.value("bounces")):
		var foes := sim.living(BattleSim.Team.ENEMY)
		if foes.is_empty() or sim.finished:
			break
		var rest := foes.filter(func(u: BattleUnit) -> bool: return not seen.has(u))
		if rest.is_empty():
			seen.clear()
			rest = foes.filter(func(u: BattleUnit) -> bool: return u != last or foes.size() == 1)
		var from := unit.cell if last == null else last.cell
		var next: BattleUnit = rest[0]
		for foe: BattleUnit in rest:
			if BattleSim.cells_apart(foe.cell, from) < BattleSim.cells_apart(next.cell, from):
				next = foe
		if last == null and sim.chosen_foe() != null:
			next = sim.chosen_foe()
		seen.append(next)
		last = next
		if not hit.has(next):
			hit.append(next)
		core.step(sim, made, "bounce", [next], [from, next.cell])
		var amount := _amount(made, "damage_power") + (SkillLines.extra(sim, made, next) if data is HeroMoveData else 0)
		made["reacted"] = sim.isolated_hit(unit, next, amount, elements[i % elements.size()],
			made["magic"], made["source"], made["reacted"], true)
	return hit


# ---------------------------------------------------------------- hooks

func turn_end(core: FusionRules, sim: BattleSim, effect: Dictionary) -> void:
	if effect["kind"] != &"flowers":
		return
	var made: Dictionary = effect["cast"]
	for cell: Vector2i in effect["cells"]:
		var foes := sim.living(BattleSim.Team.ENEMY)
		if foes.is_empty() or sim.finished:
			return
		var prey := foes[0]
		for foe in foes:
			if BattleSim.cells_apart(foe.cell, cell) < BattleSim.cells_apart(prey.cell, cell):
				prey = foe
		core.step(sim, made, "shot", [prey], [cell])
		core._hit(sim, made, [prey] as Array[BattleUnit], "shot_power")


func finish(core: FusionRules, sim: BattleSim, effect: Dictionary) -> void:
	var made: Dictionary = effect["cast"]
	var unit: BattleUnit = effect["unit"]
	var data: FusionSkillData = made["data"]
	match effect["kind"]:
		&"orchid":
			var victim: BattleUnit = effect["victim"]
			var amount := int(round(effect["taken"] * data.value("percent") / 100.0))
			if victim.is_alive() and amount > 0:
				core.step(sim, made, "bloom", [victim], [victim.cell])
				core._dual(sim, made, [victim] as Array[BattleUnit], amount, made["magic"])
		&"shell":
			var share: float = data.value("share") if made["data"] is HeroMoveData else data.value("share") / 100.0
			var amount := int(round(effect["taken"] * share))
			if unit.is_alive() and amount > 0:
				var near := _near(sim, unit.cell, null)
				core.step(sim, made, "burst", near, [unit.cell])
				core._dual(sim, made, near, amount, made["magic"])
		&"ashes":
			core.reveal(unit)
			_return(core, sim, made)
		&"moon":
			var friend: BattleUnit = effect["friend"]
			var healed: Array[BattleUnit] = []
			for hero: BattleUnit in [unit, friend]:
				if hero != null and hero.is_alive():
					healed.append(hero)
			if unit.is_alive():
				core.step(sim, made, "mend", healed, [])
				for hero in healed:
					sim.heal(hero, _amount(made, "heal_power"), unit)


## Ashblossom comes back behind the weakest enemy and explodes.
func _return(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty() or sim.finished or not unit.is_alive():
		return
	var prey := foes[0]
	for foe in foes:
		if foe.hp < prey.hp:
			prey = foe
	if not sim.place_behind(unit, prey):
		core.move_near(sim, unit, Vector2(prey.cell))
		unit.target = prey
	var near := _near(sim, unit.cell, null)
	if not near.has(prey):
		near.append(prey)
	core.step(sim, made, "return", near, [unit.cell])
	core._hit(sim, made, near, "blast_power")


func on_tick(core: FusionRules, sim: BattleSim) -> void:
	for shard in _shards.duplicate():
		_shards.erase(shard)
		if not sim.finished:
			_shatter(core, sim, shard)
	for spore in _spores.duplicate():
		_spores.erase(spore)
		if not sim.finished:
			_sprout(core, sim, spore)


func after_hit(core: FusionRules, _sim: BattleSim, _source: BattleUnit, target: BattleUnit) -> void:
	for effect in core._active:
		if effect["kind"] == &"glass" and effect["ice"].has(target):
			effect["ice"].erase(target)
			_shards.append({"unit": target, "cell": target.cell, "cast": effect["cast"]})
			return


## The ice breaks: the enemy is free again and its neighbours take the shards.
func _shatter(core: FusionRules, sim: BattleSim, shard: Dictionary) -> void:
	var frozen: BattleUnit = shard["unit"]
	var made: Dictionary = shard["cast"]
	if frozen.is_alive() and frozen.stun_ticks > 0:
		frozen.stun_ticks = 0
		sim._end_stun(frozen)
	var near := _near(sim, shard["cell"], frozen)
	core.step(sim, made, "shatter", [frozen] + near, [shard["cell"]])
	core._hit(sim, made, near, "shard_power")


func on_died(core: FusionRules, _sim: BattleSim, unit: BattleUnit) -> void:
	if unit.team != BattleSim.Team.ENEMY or unit.is_boss:
		return
	for effect in core._active:
		if effect["kind"] == &"spores":
			_spores.append({"cell": unit.cell, "cast": effect["cast"]})
			return


func _sprout(core: FusionRules, sim: BattleSim, spore: Dictionary) -> void:
	var made: Dictionary = spore["cast"]
	var data: FusionSkillData = made["data"]
	var owner: BattleUnit = made["unit"]
	var alive := sim.units.filter(func(u: BattleUnit) -> bool:
		return u.summoned and u.is_alive() and u.flags["cast"]["unit"] == owner)
	if alive.size() >= int(data.value("count")):
		return
	var mushroom := core.summon(sim, "Spirit", owner.element, Vector2(spore["cell"]),
		_amount(made, "hp_power"), _amount(made, "bite_power"))
	if mushroom == null:
		return
	mushroom.flags["cast"] = made
	core.step(sim, made, "sprout", [mushroom], [mushroom.cell])


func on_split(core: FusionRules, sim: BattleSim, unit: BattleUnit) -> void:
	if _splits.has(unit.id):
		core.step(sim, _splits[unit.id], "split", [unit], [unit.cell])
		_splits.erase(unit.id)


# ---------------------------------------------------------------- helpers

func _amount(made: Dictionary, key: String) -> int:
	var data: FusionSkillData = made["data"]
	return HeroSkill.amount(made["power"], data.value(key), 1.0)


## The free cell of a row nearest to a column; (-1, -1) when the row is full.
func _row_cell(sim: BattleSim, row: int, column: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	for x in BattleSim.BOARD_WIDTH:
		var cell := Vector2i(x, row)
		if sim.layout.has_cell(cell) and sim.unit_at(cell) == null and (best.x < 0 or absi(x - column) < absi(best.x - column)):
			best = cell
	return best


## Living enemies on and around a cell, without `but`.
func _near(sim: BattleSim, cell: Vector2i, but: BattleUnit) -> Array[BattleUnit]:
	var near: Array[BattleUnit] = []
	near.assign(sim.living(BattleSim.Team.ENEMY).filter(
		func(u: BattleUnit) -> bool: return u != but and BattleSim.cells_apart(u.cell, cell) <= 1))
	return near
