class_name CastAim
extends RefCounted
## Cast range and the aim of a hero skill: where it reaches, where to walk and the best spot.
## Static functions on the state of BattleSim; other scripts call them through it.


## How far a hero skill reaches from the caster's cell; INF for enemies, companions and You.
static func _cast_range(_sim: BattleSim, unit: BattleUnit) -> float:
	if unit.team != BattleSim.Team.PLAYER or unit.is_commander or unit.companion or unit.data.hero_class == null:
		return INF
	return unit.data.hero_class.cast_range


## How far the next skill of `unit` can be aimed: its cast range, less for a short cone.
static func _aim_range(sim: BattleSim, unit: BattleUnit) -> float:
	return skill_aim(sim, unit).get("range", _cast_range(sim, unit))


static func _in_reach(_sim: BattleSim, from: Vector2i, point: Vector2, reach: float) -> bool:
	return Vector2(from).distance_to(point) <= reach + BattleSim.CAST_TOLERANCE


## Where `unit` casts a skill aimed at `aim`: {"in_range", "cell" (its own when in range),
## "steps", "possible"}. Else the free cell the fewest steps away that reaches the aim, around
## other units if it can. No rng.
static func cast_plan(sim: BattleSim, unit: BattleUnit, aim: Vector2) -> Dictionary:
	var reach := _aim_range(sim, unit)
	if reach == INF or _in_reach(sim, unit.cell, aim, reach):
		return {"in_range": true, "cell": unit.cell, "steps": 0, "possible": true}
	return _plan_walk(sim, unit, aim, reach, _walk_maps(sim, unit))


## The floor cells by walking distance, around the units and through them.
static func _walk_maps(sim: BattleSim, unit: BattleUnit) -> Array:
	var maps: Array = []
	for through_units: bool in [false, true]:
		var seen: Dictionary = {unit.cell: true}
		var frontier: Array[Vector2i] = [unit.cell]
		var layers: Array = []
		while not frontier.is_empty():
			var next: Array[Vector2i] = []
			for from in frontier:
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var cell := from + Vector2i(dx, dy)
						if seen.has(cell) or not sim.layout.has_cell(cell) or (not through_units and sim.unit_at(cell) != null):
							continue
						seen[cell] = true
						next.append(cell)
			layers.append(next)
			frontier = next
		maps.append(layers)
	return maps


## Among cells equally far: nearest the aim, then the lowest row on screen, then the left one.
static func _plan_walk(sim: BattleSim, unit: BattleUnit, aim: Vector2, reach: float, maps: Array) -> Dictionary:
	for layers: Array in maps:
		for i in layers.size():
			var best := BattleSim.NOWHERE
			var best_score: Array = []
			for cell: Vector2i in layers[i]:
				if not _in_reach(sim, cell, aim, reach) or sim.unit_at(cell) != null:
					continue
				var score: Array = [-Vector2(cell).distance_squared_to(aim), cell.y, -cell.x]
				if best_score.is_empty() or score > best_score:
					best = cell
					best_score = score
			if best != BattleSim.NOWHERE:
				return {"in_range": false, "cell": best, "steps": i + 1, "possible": true}
	return {"in_range": false, "cell": unit.cell, "steps": 0, "possible": false}


## The area of the next skill of `unit` when the player can aim it: {"shape", "radius",
## "origin", "element", "range" (cast range), "half_length" (of a ROW / COLUMN strip)}; empty
## for skills without damage, fusion, gear and other casts.
static func skill_aim(sim: BattleSim, unit: BattleUnit) -> Dictionary:
	if unit.hero_skills.is_empty():
		return {}
	return _skill_area(sim, unit, sim._hero_entry(unit, unit.next_skill))


## Enemies the next skill of `unit` hits when aimed at `aim` (cell units), cast from the cell
## of cast_plan().
static func skill_aim_targets(sim: BattleSim, unit: BattleUnit, aim: Vector2) -> Array[BattleUnit]:
	var area := skill_aim(sim, unit)
	if area.is_empty():
		return [] as Array[BattleUnit]
	var plan := cast_plan(sim, unit, aim)
	if not plan["possible"]:
		return [] as Array[BattleUnit]
	area["origin"] = Vector2(plan["cell"])
	return _area_targets(sim, unit, area, aim)


## Where to aim the next skill when nobody does: in range if that hits anyone, else where the
## hero has to walk for. NO_AIM when it is not aimed or there is no enemy. Does not use the rng.
static func best_skill_aim(sim: BattleSim, unit: BattleUnit) -> Vector2:
	var area := skill_aim(sim, unit)
	if area.is_empty():
		return BattleSim.NO_AIM
	return _best_area_aim(sim, unit, sim._hero_entry(unit, unit.next_skill), area, true)


static func _skill_foes(sim: BattleSim, unit: BattleUnit) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY if unit.team == BattleSim.Team.PLAYER else BattleSim.Team.PLAYER)


static func _skill_area(sim: BattleSim, unit: BattleUnit, entry: Dictionary) -> Dictionary:
	if entry.has("fusion") or not HeroSkill.TEMPLATES[entry["index"]].has("damage"):
		return {}
	var source: UnitData = entry["unit"]
	var shape := HeroSkill.shape_of(source, entry["index"])
	var radius := HeroSkill.radius_of(source, entry["index"])
	var origin := Vector2(unit.cell)
	var reach := _cast_range(sim, unit)
	if shape == CardData.AimShape.CONE:
		if reach < INF:
			radius = minf(radius, reach + 1.0)
			# A cone shorter than the cast range only hits up close: the hero has to walk for it.
			reach = minf(reach, radius - BattleSim.CAST_TOLERANCE)
		else:
			var nearest := INF
			for foe in _skill_foes(sim, unit):
				nearest = minf(nearest, origin.distance_to(Vector2(foe.cell)))
			if nearest < INF:
				radius = maxf(radius, nearest + BattleSim.CONE_PAST)
	return {"shape": shape, "radius": radius, "origin": origin, "element": int(source.element), "range": reach,
		"half_length": BattleSim.STRIP_HALF if reach < INF else INF}


static func _area_targets(sim: BattleSim, unit: BattleUnit, area: Dictionary, aim: Vector2) -> Array[BattleUnit]:
	return sim._in_area(_skill_foes(sim, unit), aim, area["radius"], area["shape"], area["origin"],
		Vector2.UP if unit.team == BattleSim.Team.PLAYER else Vector2.DOWN, area["half_length"])


## Most enemies, then (Assassins) the lowest-HP one among them, then like best_aim. Only aims
## in range; with `may_walk` also the others when none of those hits.
static func _best_area_aim(sim: BattleSim, unit: BattleUnit, entry: Dictionary,
		area: Dictionary, may_walk: bool = false) -> Vector2:
	var foes := _skill_foes(sim, unit)
	if foes.is_empty():
		return BattleSim.NO_AIM
	var prey: BattleUnit = null
	if (entry["unit"] as UnitData).hero_class.unit_class == UnitData.UnitClass.ASSASSIN:
		for foe in foes:
			if prey == null or foe.hp < prey.hp:
				prey = foe
	var reach: float = area["range"]
	var spots := _aim_spots(sim, foes, area["shape"], area["radius"], area["origin"], reach)
	var best := _pick_aim(sim, unit, area, foes, prey, spots, [])
	if best == BattleSim.NO_AIM and may_walk and reach < INF:
		var maps := _walk_maps(sim, unit)
		if not maps.is_empty():
			best = _pick_aim(sim, unit, area, foes, prey, spots, maps)
	return best


## The best of `spots`: those in range when `maps` is empty, else those to walk for.
static func _pick_aim(sim: BattleSim, unit: BattleUnit, area: Dictionary, foes: Array[BattleUnit],
		prey: BattleUnit, spots: Array[Vector2], maps: Array) -> Vector2:
	var shape: CardData.AimShape = area["shape"]
	var reach: float = area["range"]
	var best := BattleSim.NO_AIM
	var best_score: Array = []
	for spot in spots:
		var origin := Vector2(unit.cell)
		var steps := 0
		if reach < INF and _in_reach(sim, unit.cell, spot, reach) != maps.is_empty():
			continue
		var there := area
		if not maps.is_empty():
			var plan := _plan_walk(sim, unit, spot, reach, maps)
			if not plan["possible"]:
				continue
			origin = Vector2(plan["cell"])
			steps = plan["steps"]
			there = area.merged({"origin": origin}, true)
		var hit := _area_targets(sim, unit, there, spot)
		if hit.is_empty() or (not best_score.is_empty() and hit.size() < best_score[0]):
			continue
		var priority := 0
		var spread := 0.0
		for foe in hit:
			priority += foe.cell.y
			if shape == CardData.AimShape.CONE:
				spread += pow((spot - origin).angle_to(Vector2(foe.cell) - origin), 2.0)
			else:
				spread += spot.distance_squared_to(Vector2(foe.cell))
		# Compared in order, higher wins.
		var score: Array = [hit.size(), int(hit.has(prey)), -steps, priority, -spread, spot.y, -absf(spot.x - BattleSim.BOARD_WIDTH / 2), -spot.x]
		if best_score.is_empty() or score > best_score:
			best = spot
			best_score = score
	return best


## Aim points worth trying: cells near the enemies (circle), whole and half rows or columns,
## or (cone) straight at each enemy and with that enemy on either edge. With a cast range the
## strips are tried along their length too, and cones also aim as far as the hero reaches.
static func _aim_spots(_sim: BattleSim, foes: Array[BattleUnit], shape: CardData.AimShape, radius: float,
		origin: Vector2, reach: float = INF) -> Array[Vector2]:
	var spots: Array[Vector2] = []
	match shape:
		CardData.AimShape.ROW:
			for row in BattleSim.BOARD_HEIGHT * 2 - 1:
				if reach == INF:
					spots.append(Vector2(BattleSim.BOARD_WIDTH / 2, row * 0.5))
					continue
				for column in BattleSim.BOARD_WIDTH:
					spots.append(Vector2(column, row * 0.5))
		CardData.AimShape.COLUMN:
			for column in BattleSim.BOARD_WIDTH * 2 - 1:
				if reach == INF:
					spots.append(Vector2(column * 0.5, 2))
					continue
				for row in BattleSim.BOARD_HEIGHT:
					spots.append(Vector2(column * 0.5, row))
		CardData.AimShape.CONE:
			var edge := deg_to_rad(BattleSim.CONE_HALF_ANGLE)
			for foe in foes:
				for angle: float in [0.0, edge, -edge]:
					var toward := (Vector2(foe.cell) - origin).rotated(angle)
					spots.append(origin + (toward if reach == INF else toward.limit_length(reach)))
				if reach < INF:
					spots.append(Vector2(foe.cell))
		_:
			var low := foes[0].cell
			var high := foes[0].cell
			for foe in foes:
				low = low.min(foe.cell)
				high = high.max(foe.cell)
			var around := int(radius)
			for row in range(maxi(low.y - around, 0), mini(high.y + around, BattleSim.BOARD_HEIGHT - 1) + 1):
				for column in range(maxi(low.x - around, 0), mini(high.x + around, BattleSim.BOARD_WIDTH - 1) + 1):
					spots.append(Vector2(column, row))
	return spots
