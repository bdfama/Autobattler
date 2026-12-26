class_name TargetRules
extends RefCounted
## Target picking: whom an effect, a skill or a unit goes for.
## Static functions on the state of BattleSim; other scripts call them through it.


## Targets of an effect, remembered for the level bonuses of a spell.
static func effect_targets(sim: BattleSim, source: BattleUnit, effect: Effect, focus: BattleUnit = null) -> Array[BattleUnit]:
	var result := sim.living(BattleSim.Team.ENEMY) if hits_all(sim, source, effect) \
		else get_targets(sim, source, effect.target, focus, effect.target_count, sim._chosen)
	if effect is HealEffect and source.team == BattleSim.Team.ENEMY:
		result = _healable(sim, source, effect, result)
	# A card held on David: what is for one hero goes to him, what only a hero can use is skipped.
	if DavidTarget.chosen_for(sim, source, effect):
		result.clear()
		if sim.commander.is_alive() and not DavidTarget.hero_only(effect):
			result.append(sim.commander)
	# A protecting card for heroes covers you too: you are not on the board, so no area leaves you out.
	# A heal for all heroes reaches you whatever it comes from (HealRules).
	if effect.target == Effect.Target.ALL_ALLIES and sim.commander.is_alive() and not result.has(sim.commander) \
			and (HealRules.reaches_you(effect) and source.team == BattleSim.Team.PLAYER or effect.covers_player() \
			and source.is_commander and sim._source.get("kind", &"") == &"spell" and not sim._reacting) \
			and not ShieldRules.names_you(sim._spell.get("effects", []), effect):
		result.append(sim.commander)
	if not sim._spell.is_empty():
		for unit in result:
			if not sim._spell["touched"].has(unit):
				sim._spell["touched"].append(unit)
	return result


## An enemy healer does nothing on a Poisoned ally: a heal for one picks another.
static func _healable(sim: BattleSim, source: BattleUnit, effect: Effect, picked: Array[BattleUnit]) -> Array[BattleUnit]:
	var healthy := func(u: BattleUnit) -> bool: return not StatusRules.is_poisoned(u)
	if picked.all(healthy):
		return picked
	var others: Array[BattleUnit] = []
	if effect.target in [Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY, Effect.Target.ALLY]:
		others.assign(sim.living(source.team).filter(healthy))
		return pick(others, effect.target, picked.size())
	others.assign(picked.filter(healthy))
	return others


## Totality: the damage of a card from the hand reaches everybody, also of one that hits a single enemy.
static func hits_all(sim: BattleSim, source: BattleUnit, effect: Effect) -> bool:
	return sim._total and effect is DamageEffect and effect.targets_enemies() and source.is_commander and not sim._spell.is_empty() \
		and not sim._reacting


## `focus` is the unit being hit; `chosen` the one the player clicked, taken first when it can be reached.
static func get_targets(sim: BattleSim, source: BattleUnit, target: Effect.Target, focus: BattleUnit = null, count: int = 1,
		chosen: BattleUnit = null) -> Array[BattleUnit]:
	var foe_team := BattleSim.Team.ENEMY if source.team == BattleSim.Team.PLAYER else BattleSim.Team.PLAYER
	var foes := sim.living(foe_team)
	var allies := sim.living(source.team)
	if sim.wisp_cards.summons(sim) != null and source.team == BattleSim.Team.ENEMY:
		foes = SpiritRules.pickable(sim, source, target, sim.wisp_cards.summons(sim).seen_by_enemies(sim, foes))
	if sim.ban_rules != null and source.team == BattleSim.Team.ENEMY:
		foes = sim.ban_rules.seen_by_enemies(foes)
	# Without heroes on the board (totems are none) the player is their own ally, also outside the area.
	var solo := source.team == BattleSim.Team.PLAYER and not source.companion and sim._stands_alone()
	if source.companion:
		allies = sim._companion_team()
	# An aimed card only reaches its area on the side it aims at.
	var aimed := source.is_commander and sim._aim != BattleSim.NO_AIM
	if aimed and sim._aim_enemies:
		foes = in_area(foes, sim._aim, sim._aim_radius, sim._aim_shape)
	elif aimed:
		allies = in_area(allies, sim._aim, sim._aim_radius, sim._aim_shape)
	var result: Array[BattleUnit] = []
	match target:
		Effect.Target.ENEMY:
			var rest := foes.duplicate()
			if focus != null and focus.is_alive():
				result.append(focus)
				rest.erase(focus)
			elif rest.has(chosen) and count > 0 and not sim._reacting:
				result.append(chosen)
				rest.erase(chosen)
			while result.size() < count and not rest.is_empty() and not sim._reacting:
				var next := closest_to_aim(sim, rest) if aimed and sim._aim_enemies else closest_to_source(source, rest)
				result.append(next)
				rest.erase(next)
		Effect.Target.RANDOM_ENEMY:
			var rest := foes.duplicate()
			# The targets this enemy announced, as far as they still stand.
			while result.size() < count and sim._in_skill and not source.skill_aims.is_empty():
				var next: BattleUnit = source.skill_aims.pop_front()
				if rest.has(next):
					result.append(next)
					rest.erase(next)
			while result.size() < count and not rest.is_empty():
				var next: BattleUnit = rest[sim.rng.randi_range(0, rest.size() - 1)]
				result.append(next)
				rest.erase(next)
		Effect.Target.ALL_ENEMIES:
			result = foes
		Effect.Target.SELF:
			if source.is_commander and sim._spell_focus != null:
				if sim._spell_focus.is_alive():
					result.append(sim._spell_focus)
			elif source.companion:
				if sim.commander.is_alive():
					result.append(sim.commander)
			elif source.is_alive():
				result.append(source)
		Effect.Target.ALL_ALLIES:
			result = allies
		Effect.Target.YOU:
			if source.team == BattleSim.Team.PLAYER and sim.commander.is_alive():
				result.append(sim.commander)
		Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY:
			result = pick(allies, target, count, chosen)
		Effect.Target.WEAKEST_ENEMY, Effect.Target.STRONGEST_ENEMY, Effect.Target.FULLEST_ENEMY:
			result = pick(foes, target, count, chosen)
		Effect.Target.ALLY:
			var rest := allies.duplicate()
			while result.size() < count and not rest.is_empty():
				var next: BattleUnit = chosen
				if not rest.has(chosen):
					next = closest_to_aim(sim, rest) if aimed and not sim._aim_enemies else closest_to_source(source, rest)
				result.append(next)
				rest.erase(next)
	if target in Effect.ENEMY_TARGETS:
		result = sim.skill_rules.aimed_at(sim, source, result)
		if sim.marks != null:
			result = sim.marks.aimed_at(source, target, result)
	var friendly := target in [Effect.Target.ALL_ALLIES, Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY, Effect.Target.ALLY]
	if solo and sim.commander.is_alive() and friendly:
		result.append(sim.commander)
	# Enemies with no heroes in front of them target the player.
	if result.is_empty() and source.team == BattleSim.Team.ENEMY and target != Effect.Target.SELF and not friendly \
			and (sim.fusion_rules == null or not sim.fusion_rules.any_hidden(sim)):
		result.append(sim.commander)
	return result


static func pick(candidates: Array[BattleUnit], kind: Effect.Target, count: int, chosen: BattleUnit = null) -> Array[BattleUnit]:
	var rest := candidates.duplicate()
	var result: Array[BattleUnit] = []
	while result.size() < count and not rest.is_empty():
		var next := chosen if rest.has(chosen) else ranked(rest, kind)
		result.append(next)
		rest.erase(next)
	return result


static func closest_to_aim(sim: BattleSim, candidates: Array[BattleUnit]) -> BattleUnit:
	return closest_to(candidates, sim._aim)


static func closest_to(candidates: Array[BattleUnit], spot: Vector2) -> BattleUnit:
	var best := candidates[0]
	for unit in candidates:
		if Vector2(unit.cell).distance_squared_to(spot) < Vector2(best.cell).distance_squared_to(spot):
			best = unit
	return best


## Spells hit the enemy closest to your side; units hit the closest enemy to themselves.
static func closest_to_source(source: BattleUnit, candidates: Array[BattleUnit]) -> BattleUnit:
	var best := candidates[0]
	for unit in candidates:
		if source.is_commander or source.companion:
			if unit.cell.y > best.cell.y or (unit.cell.y == best.cell.y and absi(unit.cell.x - 3) < absi(best.cell.x - 3)):
				best = unit
		elif BattleSim._distance(source.cell, unit.cell) < BattleSim._distance(source.cell, best.cell):
			best = unit
	return best


## Units a hero skill reaches (HeroClassData.Reach). Allies only within `cast_range` of the
## caster; You always counts.
static func reach_targets(sim: BattleSim, unit: BattleUnit, reach: HeroClassData.Reach, cast_range: float = INF) -> Array[BattleUnit]:
	var foes := sim.living(BattleSim.Team.ENEMY if unit.team == BattleSim.Team.PLAYER else BattleSim.Team.PLAYER)
	var result: Array[BattleUnit] = []
	if unit.companion and reach in [HeroClassData.Reach.SELF, HeroClassData.Reach.SELF_AND_ADJACENT,
			HeroClassData.Reach.WEAKEST_ALLY, HeroClassData.Reach.ALL_ALLIES]:
		var team := sim._companion_team()
		return pick(team, Effect.Target.WEAKEST_ALLY, 1) if reach == HeroClassData.Reach.WEAKEST_ALLY else team
	match reach:
		HeroClassData.Reach.SELF:
			result.append(unit)
			return result
		HeroClassData.Reach.ALL_ALLIES:
			result.assign(sim.living(unit.team).filter(func(u: BattleUnit) -> bool: return sim._in_reach(unit.cell, Vector2(u.cell), cast_range)))
			return result
		HeroClassData.Reach.SELF_AND_ADJACENT:
			result.assign(sim.living(unit.team).filter(func(u: BattleUnit) -> bool: return BattleSim._distance(u.cell, unit.cell) <= 1))
			return result
		HeroClassData.Reach.WEAKEST_ALLY:
			var all := get_targets(sim, unit, Effect.Target.WEAKEST_ALLY)
			if sim._chosen != null and AimRules.support_picks(sim, unit).has(sim._chosen):
				result.append(sim._chosen)
				result.append_array(all.filter(func(u: BattleUnit) -> bool: return u.is_commander))
				return result
			if cast_range == INF or all.all(func(u: BattleUnit) -> bool: return u.is_commander or sim._in_reach(unit.cell, Vector2(u.cell), cast_range)):
				return all
			var near := sim.living(unit.team).filter(func(u: BattleUnit) -> bool: return sim._in_reach(unit.cell, Vector2(u.cell), cast_range))
			result.assign(pick(near, Effect.Target.WEAKEST_ALLY, 1))
			result.append_array(all.filter(func(u: BattleUnit) -> bool: return u.is_commander))
			return result
	if foes.is_empty():
		return result
	var front := unit.target if unit.target != null and unit.target.is_alive() else closest_to_source(unit, foes)
	match reach:
		HeroClassData.Reach.MARKED:
			var marked := foes.filter(func(u: BattleUnit) -> bool: return u.mark != CardData.Element.NEUTRAL)
			result.append(front if marked.is_empty() or marked.has(front) else marked[0])
		HeroClassData.Reach.LOWEST_HP:
			var weakest := foes[0]
			for foe in foes:
				if foe.hp < weakest.hp:
					weakest = foe
			result.append(weakest)
		HeroClassData.Reach.REAR:
			var rear := foes[0].cell.y
			for foe in foes:
				rear = mini(rear, foe.cell.y)
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.y <= rear + 1))
		HeroClassData.Reach.ALL_ENEMIES:
			result = foes
		HeroClassData.Reach.ADJACENT:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return BattleSim._distance(u.cell, unit.cell) <= 1))
		HeroClassData.Reach.LINE:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return u.cell.x == front.cell.x))
		HeroClassData.Reach.CONE:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return BattleSim._distance(u.cell, front.cell) <= 1 and u.cell.y <= front.cell.y))
		HeroClassData.Reach.WIDE:
			result.assign(foes.filter(func(u: BattleUnit) -> bool: return BattleSim._distance(u.cell, front.cell) <= 2))
	if result.is_empty():
		result.append(front)
	return result


## The first of `candidates` that is the weakest, strongest or fullest.
static func ranked(candidates: Array[BattleUnit], kind: Effect.Target) -> BattleUnit:
	var best := candidates[0]
	for unit in candidates:
		match kind:
			Effect.Target.WEAKEST_ALLY, Effect.Target.WEAKEST_ENEMY:
				if unit.hp * best.max_hp < best.hp * unit.max_hp:
					best = unit
			Effect.Target.STRONGEST_ALLY, Effect.Target.STRONGEST_ENEMY:
				if unit.attack > best.attack:
					best = unit
			Effect.Target.FULLEST_ENEMY:
				if unit.mana * maxi(best.max_mana, 1) > best.mana * maxi(unit.max_mana, 1):
					best = unit
	return best


## A cone starts at `origin` and points at `center`; with `center` on the origin, to `forward`.
static func in_area(candidates: Array[BattleUnit], center: Vector2, radius: float, shape: CardData.AimShape,
		origin: Vector2 = Vector2.ZERO, forward: Vector2 = Vector2.UP, half_length: float = INF) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	# A cross: the aimed cell and its row and column, as far as `radius`.
	var middle := center.round()
	var direction := center - origin
	if direction.length() <= BattleSim.AIM_EPSILON:
		direction = forward
	for unit in candidates:
		var cell := Vector2(unit.cell)
		var distance: float
		match shape:
			CardData.AimShape.ROW:
				if absf(cell.x - center.x) > half_length + BattleSim.AIM_EPSILON:
					continue
				distance = absf(cell.y - center.y)
			CardData.AimShape.COLUMN:
				if absf(cell.y - center.y) > half_length + BattleSim.AIM_EPSILON:
					continue
				distance = absf(cell.x - center.x)
			CardData.AimShape.CONE:
				var to_cell := cell - origin
				if absf(direction.angle_to(to_cell)) > deg_to_rad(BattleSim.CONE_HALF_ANGLE) + BattleSim.AIM_EPSILON:
					continue
				distance = to_cell.length()
			CardData.AimShape.CROSS:
				if absf(cell.x - middle.x) > BattleSim.AIM_EPSILON and absf(cell.y - middle.y) > BattleSim.AIM_EPSILON:
					continue
				distance = cell.distance_to(middle)
			_:
				distance = cell.distance_to(center)
		if distance <= radius + BattleSim.AIM_EPSILON:
			result.append(unit)
	return result


static func find_target(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	if sim.hero_rules != null and sim.hero_rules.prey(sim, unit) != null:
		return sim.hero_rules.prey(sim, unit)
	var best: BattleUnit = null
	var best_distance := 999
	for other in sim.units:
		if other.team == unit.team or not other.is_alive() or other.flags.has("wake"):
			continue
		var d := BattleSim._distance(unit.cell, other.cell)
		if sim.relic_rules != null:
			d = sim.relic_rules.target_score(other, d)
		if d < best_distance:
			best = other
			best_distance = d
	return best


## The living enemy with the lowest HP; ties: the nearest, then the first.
static func lowest_hp_foe(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if foe.flags.has("wake"):
			continue
		if best == null or foe.hp < best.hp \
				or (foe.hp == best.hp and BattleSim._distance_sq(unit.cell, foe.cell) < BattleSim._distance_sq(unit.cell, best.cell)):
			best = foe
	return best
