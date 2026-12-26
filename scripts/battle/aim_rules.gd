class_name AimRules
extends RefCounted
## What the player can aim or click a card or skill at, and where it aims when nobody does.
## Static functions on the state of BattleSim; other scripts call them through it.


## Living units an aimed card would hit with its area at `aim`: not everyone inside when it only
## picks some of them (a random pick shows all it can choose from). `chosen` is the clicked unit.
static func aim_targets(sim: BattleSim, card: CardInstance, aim: Vector2, chosen: BattleUnit = null) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	if TippingPoint.is_card(card.data):
		var found := TippingPoint.find(sim)
		if not found.is_empty():
			result.append(found["unit"])
		return result
	if not card.data.is_aimed():
		return result
	var enemies := card.data.aims_at_enemies()
	# A card for one hero held over David: he gets it, wherever he stands (DavidTarget).
	var on_you := chosen != null and chosen == sim.commander and DavidTarget.takes(card.data)
	if on_you and (not enemies or not card.data.you_effects.is_empty()):
		return [sim.commander] as Array[BattleUnit]
	var side := sim.living(BattleSim.Team.ENEMY if enemies else BattleSim.Team.PLAYER)
	var inside := sim._in_area(side, aim, sim.spell_radius(card), card.data.aim_shape)
	for effect in card.data.effects:
		if effect == null or effect.targets_enemies() != enemies:
			continue
		for unit in aim_picks(sim, effect, inside, aim, chosen):
			if not result.has(unit):
				result.append(unit)
	# A player without fighters is their own ally, wherever they aim.
	if on_you or (not enemies and sim._stands_alone() and sim.commander.is_alive()):
		result.append(sim.commander)
	return result


## The units `inside` the area that `effect` picks, like get_targets() does.
static func aim_picks(sim: BattleSim, effect: Effect, inside: Array[BattleUnit], aim: Vector2, chosen: BattleUnit) -> Array[BattleUnit]:
	match effect.target:
		Effect.Target.ENEMY, Effect.Target.ALLY:
			var rest := inside.duplicate()
			var result: Array[BattleUnit] = []
			while result.size() < effect.target_count and not rest.is_empty():
				var next := chosen if rest.has(chosen) else sim._closest_to(rest, aim)
				result.append(next)
				rest.erase(next)
			return result
		Effect.Target.WEAKEST_ALLY, Effect.Target.STRONGEST_ALLY, Effect.Target.WEAKEST_ENEMY, \
				Effect.Target.STRONGEST_ENEMY, Effect.Target.FULLEST_ENEMY:
			return sim._pick(inside, effect.target, effect.target_count, chosen)
		Effect.Target.SELF:
			return []
	return inside


## Units to click one of when playing `card`, which has no area to aim: enemies for a card that hits
## one of them, heroes and You for one that goes on a chosen hero. Empty = it is played at once.
static func card_picks(sim: BattleSim, card: CardInstance) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	if card.data.is_aimed() or not card.data.is_castable():
		return result
	if WispCards.is_charm(card):
		return sim.wisp_cards.charmable(sim)
	for move in card.data.moves:
		for unit in move_picks(sim, move, sim.unit_of(card)):
			if not result.has(unit):
				result.append(unit)
	if Effect.any_picks_enemy(card.data.effects):
		result.append_array(sim.living(BattleSim.Team.ENEMY))
	if sim.is_own_skill(card):
		# Skills of the Player are about the Player, but for the one that calls a hero.
		if PlayerSkillRules.mode_of(card.data) == PlayerSkillEffect.Mode.WAR_HORN:
			result.append_array(sim.skill_rules.callable_heroes(sim))
	elif card.data.needs_target() and not sim.living(BattleSim.Team.PLAYER).is_empty():
		result.append_array(sim.living(BattleSim.Team.PLAYER))
		if DavidTarget.takes_self(card.data):
			result.append(sim.commander)
	elif LegendCards.is_kind(card.data, LegendEffect.Kind.SHARED_FATE):
		result.append_array(SharedFate.choices(sim))
	elif DavidTarget.clicks(card.data):
		result.append_array(sim.living(BattleSim.Team.PLAYER))
		if DavidTarget.takes(card.data) and sim.commander.is_alive():
			result.append(sim.commander)
	return result


## Who you can click for a CARD, SKILL or ULTIMATE.
static func move_picks(sim: BattleSim, move: HeroMoveData, unit: BattleUnit) -> Array[BattleUnit]:
	match move.pick:
		HeroMoveData.Pick.ENEMY:
			return sim.living(BattleSim.Team.ENEMY)
		HeroMoveData.Pick.HERO, HeroMoveData.Pick.OTHER_HERO:
			var heroes := sim.living(BattleSim.Team.PLAYER)
			heroes.assign(heroes.filter(func(u: BattleUnit) -> bool:
				return not u.is_totem() and (u != unit or move.pick == HeroMoveData.Pick.HERO)))
			return heroes
	return [] as Array[BattleUnit]


## The same for the next skill of `unit` when it has no shape to aim: enemies when a fusion or gear
## skill or an ability hits one of them, heroes in reach when it helps the weakest one.
static func skill_picks(sim: BattleSim, unit: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	if not sim.skill_aim(unit).is_empty():
		return result
	var at_enemy := Effect.any_picks_enemy(unit.ability_effects) \
		or (not unit.part_ability.is_empty() and Effect.any_picks_enemy(unit.part_ability["effects"])) \
		or unit.skill_casts.any(func(cast: Dictionary) -> bool: return Effect.any_picks_enemy(cast["effects"]))
	if not unit.hero_skills.is_empty():
		var entry := sim._hero_entry(unit, unit.next_skill)
		if entry.has("fusion") and entry["fusion"] is HeroMoveData:
			result.append_array(move_picks(sim, entry["fusion"], unit))
			at_enemy = at_enemy and not result.any(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY)
		elif entry.has("fusion"):
			at_enemy = at_enemy or FusionRules.PICKS.has(entry["fusion"].id)
		else:
			var skill: Dictionary = HeroSkill.TEMPLATES[entry["index"]]
			if (skill.has("shield") or skill.has("heal") or skill.get("buff", "") == "allies") and not unit.companion \
					and (entry["unit"] as UnitData).hero_class.support_reach == HeroClassData.Reach.WEAKEST_ALLY:
				result.append_array(support_picks(sim, unit))
	if at_enemy:
		result.append_array(sim.living(BattleSim.Team.ENEMY))
	return result


## Heroes within the cast range of `unit`.
static func support_picks(sim: BattleSim, unit: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	result.assign(sim.living(unit.team).filter(func(u: BattleUnit) -> bool: return sim._in_reach(unit.cell, Vector2(u.cell), sim._cast_range(unit))))
	return result


## Where to aim when nobody does (a cell; lines and circles smaller than a cell also try half cells): most units in the area, then most missing HP (heals)
## or closest to your side, then the best centered. Does not use the rng.
static func best_aim(sim: BattleSim, card: CardInstance) -> Vector2:
	if PlayerSkillRules.mode_of(card.data) == PlayerSkillEffect.Mode.BANNER:
		return Vector2(sim.skill_rules.banner_spot(sim, card.data, BattleSim.NO_AIM))
	var enemies := card.data.aims_at_enemies()
	var side := sim.living(BattleSim.Team.ENEMY if enemies else BattleSim.Team.PLAYER)
	var heals := (card.data.effects + card.data.linger_effects).any(func(e: Effect) -> bool:
		return (e is HealEffect or e is ReviveEffect) and not e.targets_enemies())
	var wanted := wanted_target(sim, card.data, side, enemies, heals)
	var best := Vector2(BattleSim.BOARD_WIDTH / 2, 2 if enemies else BattleSim.PLAYER_FIRST_ROW + 2)
	var best_score: Array = []
	var radius := sim.spell_radius(card)
	# A line or a small circle that hits everyone inside can sit between cells to cover more.
	var small := card.data.aim_shape == CardData.AimShape.CIRCLE and radius < 1.0 \
		and card.data.effects.any(func(e: Effect) -> bool: return e != null and e.target == Effect.Target.ALL_ENEMIES)
	var step_x := 0.5 if small or card.data.aim_shape == CardData.AimShape.COLUMN else 1.0
	var step_y := 0.5 if small or card.data.aim_shape == CardData.AimShape.ROW else 1.0
	for row in int((BattleSim.BOARD_HEIGHT - 1) / step_y) + 1:
		for column in int((BattleSim.BOARD_WIDTH - 1) / step_x) + 1:
			var spot := Vector2(column * step_x, row * step_y)
			var hit := sim._in_area(side, spot, radius, card.data.aim_shape)
			if hit.is_empty():
				continue
			var priority := 0
			var spread := 0.0
			for unit in hit:
				priority += unit.max_hp - unit.hp if heals else unit.cell.y
				spread += spot.distance_squared_to(Vector2(unit.cell))
			var has_wanted := 0
			var near := 0.0
			if not wanted.is_empty():
				var unit: BattleUnit = wanted["unit"]
				has_wanted = int(hit.has(unit))
				if wanted["center"]:
					near = -spot.distance_squared_to(Vector2(unit.cell))
			# Compared in order, higher wins.
			var score: Array = [has_wanted, near, hit.size(), priority, -spread, spot.y, -absf(spot.x - BattleSim.BOARD_WIDTH / 2), -spot.x]
			if best_score.is_empty() or score > best_score:
				best = spot
				best_score = score
	return best


## The one unit a single-target card must reach: {"unit", "center": aim right at it}; empty = none.
static func wanted_target(sim: BattleSim, data: CardData, side: Array[BattleUnit], enemies: bool, heals: bool) -> Dictionary:
	if side.is_empty():
		return {}
	for effect in data.effects:
		if effect == null or effect.targets_enemies() != enemies:
			continue
		var kind := effect.target
		var center := false
		if kind == Effect.Target.ALLY and not heals:
			kind = Effect.Target.STRONGEST_ALLY
			center = true
		elif kind == Effect.Target.ENEMY and (effect is StatModEffect or effect is ManaEffect or effect is CorruptEffect):
			kind = Effect.Target.STRONGEST_ENEMY
			center = true
		elif kind == Effect.Target.ALLY:
			kind = Effect.Target.WEAKEST_ALLY
			center = true
		elif not kind in [Effect.Target.WEAKEST_ENEMY, Effect.Target.STRONGEST_ENEMY, Effect.Target.FULLEST_ENEMY,
				Effect.Target.STRONGEST_ALLY]:
			continue
		return {"unit": sim._ranked(side, kind), "center": center}
	return {}
