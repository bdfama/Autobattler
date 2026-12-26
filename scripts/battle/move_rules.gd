class_name MoveRules
extends RefCounted
## What a unit does in a tick: hunting, walking, attacking and floor spots.
## Static functions on the state of BattleSim; other scripts call them through it.


static func is_hunter(_sim: BattleSim, unit: BattleUnit) -> bool:
	return unit.team == BattleSim.Team.ENEMY and unit.data != null and unit.data.hunt != UnitData.Hunt.NEAREST and not unit.summoned


## Whom a hunting enemy goes for now: a taunt or the nearest totem draws all of them, else its own choice.
## Null = You (PLAYER), or nobody on the field to hunt. Changes nothing, EnemyPlans asks it too.
static func hunt_target(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	var drawn := _drawn_to(sim, unit)
	if drawn != null or unit.data.hunt == UnitData.Hunt.PLAYER:
		return drawn
	var heroes := sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.flags.has("wake"))
	if unit.data.hunt == UnitData.Hunt.WEAKEST:
		var weakest: BattleUnit = null
		for hero: BattleUnit in heroes:
			if weakest == null or hero.hp < weakest.hp:
				weakest = hero
		return weakest
	var prey := sim.find_unit(unit.flags.get("prey", ""))
	if prey != null and heroes.has(prey):
		return prey
	# Heroes that jump away first are no longer at the back.
	var staying := heroes.filter(func(u: BattleUnit) -> bool: return not (u.flags.has("opening_jump") and sim.can_act(u)))
	var last: BattleUnit = null
	for hero: BattleUnit in (heroes if staying.is_empty() else staying):
		if last == null or hero.cell.y > last.cell.y \
				or (hero.cell.y == last.cell.y and BattleSim._distance_sq(unit.cell, hero.cell) < BattleSim._distance_sq(unit.cell, last.cell)):
			last = hero
	return last


static func _drawn_to(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	var taunt := sim.fusion_rules.taunter(sim, unit) if sim.fusion_rules != null else null
	if taunt == null and sim.totem_rules != null:
		taunt = sim.totem_rules.nearest_taunt(sim, unit)
	if taunt != null:
		return taunt
	var nearest: BattleUnit = null
	for other in sim.living(BattleSim.Team.PLAYER):
		if other.is_totem() and not other.flags.has("wake") \
				and (nearest == null or BattleSim._distance(unit.cell, other.cell) < BattleSim._distance(unit.cell, nearest.cell)):
			nearest = other
	return nearest


## Whether a BACKLINE hunter jumps to its next target instead of walking.
static func will_jump(sim: BattleSim, unit: BattleUnit) -> bool:
	return is_hunter(sim, unit) and unit.flags.has("jump_at") and _drawn_to(sim, unit) == null and not sim.skill_rules.draws(unit) \
		and not (sim.marks != null and (sim.marks.goes_for_you(unit) or sim.marks.held_by(unit) != null))


## The turn starts to run: every hunter looks up its target again, as it was announced, and whoever is held
## in melee (MarkRules) turns to that hero before it casts. An enemy without a target takes the one that was
## announced now, before heroes that move first change who is nearest.
static func _aim_hunters(sim: BattleSim) -> void:
	for unit in sim.units:
		var held: BattleUnit = sim.marks.held_by(unit) if sim.marks != null and unit.is_alive() else null
		if held != null:
			unit.target = held
		elif unit.is_alive() and is_hunter(sim, unit) and not _taunted_by_totem(sim, unit):
			unit.target = hunt_target(sim, unit)
		elif unit.team == BattleSim.Team.ENEMY and unit.is_alive() and not unit.summoned and not unit.flags.has("wake") \
				and (unit.target == null or not unit.target.is_alive() or unit.target.flags.has("wake")) \
				and not (sim.marks != null and sim.marks.goes_for_you(unit)) and not _taunted_by_totem(sim, unit):
			unit.target = sim._find_target(unit)


## _act() hands the target of a taunting totem out itself, with its event.
static func _taunted_by_totem(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.totem_rules != null and sim.totem_rules.nearest_taunt(sim, unit) != null


## The target of a hunter during the turn: drawn away, still the one it chose, or a new one.
static func _hunter_aim(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	var target := unit.target
	if _taunted_by_totem(sim, unit):
		return target
	if unit.data.hunt == UnitData.Hunt.PLAYER or target == null or not target.is_alive() or target.flags.has("wake"):
		return hunt_target(sim, unit)
	var drawn := _drawn_to(sim, unit)
	return drawn if drawn != null else target


## Jumps next to its prey (hero Assassins: the lowest-HP enemy, hunters: the hero furthest back); false
## when it could not yet.
static func _jump(sim: BattleSim, unit: BattleUnit) -> bool:
	var prey := hunt_target(sim, unit) if unit.team == BattleSim.Team.ENEMY else sim.ordered_target(unit)
	if prey == null and unit.team == BattleSim.Team.PLAYER:
		prey = sim._lowest_hp_foe(unit)
	if prey == null:
		return false
	var first := not unit.flags.has("jumped")
	unit.target = prey
	if unit.flags.has("prey"):
		unit.flags["prey"] = prey.id
	if first or BattleSim._distance(unit.cell, prey.cell) > 1:
		var from := unit.cell
		if not place_behind(sim, unit, prey):
			return false
		sim._emit("jump", {"unit": unit.id, "from": from, "to": unit.cell, "target": prey.id})
		unit.flags["jumped"] = true
		if first and sim.relic_rules != null and unit.team == BattleSim.Team.PLAYER:
			sim.relic_rules.after_jump(sim, unit)
	unit.flags.erase("jump_at")
	return true


## The first running tick: everyone who jumps does so before anyone acts.
static func _opening_jumps(sim: BattleSim) -> void:
	for unit in sim.units:
		if unit.flags.erase("opening_jump") and sim.can_act(unit) and (unit.team == BattleSim.Team.PLAYER or will_jump(sim, unit)):
			_jump(sim, unit)


## Keeps an assassin on its prey and jumps to the next one. True when that used up the tick.
static func _hunt(sim: BattleSim, unit: BattleUnit) -> bool:
	if unit.flags.has("taken") or (unit.team == BattleSim.Team.ENEMY and _drawn_to(sim, unit) != null):
		return false
	var ordered := sim.ordered_target(unit)
	if ordered != null and unit.flags["prey"] != ordered.id:
		unit.flags["prey"] = ordered.id
		unit.flags["jump_at"] = sim.tick
	var prey := sim.find_unit(unit.flags["prey"])
	if prey == null or not prey.is_alive():
		if not unit.flags.has("jump_at"):
			unit.flags["jump_at"] = sim.tick + BattleSim.JUMP_DELAY_TICKS
	elif not unit.flags.has("jump_at"):
		if not prey.flags.has("wake"):
			unit.target = prey
		return false
	if (sim.living(BattleSim.Team.ENEMY).is_empty() if unit.team == BattleSim.Team.PLAYER else hunt_target(sim, unit) == null):
		return false
	if sim.tick < unit.flags["jump_at"]:
		return true
	if _jump(sim, unit):
		return true
	if ordered != null:
		# No room behind the ordered enemy: walk to it.
		unit.flags.erase("jump_at")
		unit.target = ordered
	return false


## Puts `unit` on a free cell behind `prey` (seen from the side of `unit`) and makes it the target; false when there is none.
static func place_behind(sim: BattleSim, unit: BattleUnit, prey: BattleUnit) -> bool:
	for offset: Vector2i in [Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		var cell := prey.cell + (offset if unit.team == BattleSim.Team.PLAYER else Vector2i(offset.x, -offset.y))
		if sim.layout.has_cell(cell) and sim.unit_at(cell) == null:
			place_unit(sim, unit, cell)
			unit.target = prey
			# A teleport of a relic, perk or tile hands an assassin a new prey.
			if unit.flags.has("prey"):
				unit.flags["prey"] = prey.id
			return true
	return false


## Whom a hero of yours fights at its next tick, as _act() picks it: its order, the target it has, or a new one.
## Changes nothing. An assassin that still has to jump keeps the target it has.
static func next_target(sim: BattleSim, hero: BattleUnit) -> BattleUnit:
	var ordered := sim.ordered_target(hero)
	if ordered != null:
		return ordered
	var target := hero.target
	if hero.flags.has("opening_jump") or hero.flags.has("jump_at"):
		return target
	if target == null or not target.is_alive() or target.flags.has("wake"):
		target = sim._find_target(hero)
	return ReachRules.hittable(sim, hero, target)


static func _act(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.flags.has("wake"):
		return
	if unit.stun_ticks > 0:
		# Cooldowns stand still while stunned.
		unit.stun_ticks -= 1
		if unit.stun_ticks == 0:
			sim._end_stun(unit)
		return
	unit.stun_immune_ticks = maxi(unit.stun_immune_ticks - 1, 0)
	if sim.legends.stolen.misses_turn(unit):
		return
	if unit.is_totem() or unit.flags.has(TrickRules.BOMB):
		return
	unit.attack_cooldown -= 1
	unit.move_cooldown -= 1
	if sim.is_walking_to_cast(unit):
		SkillHand._walk_to_cast(sim, unit)
		return
	if sim.skill_rules.draws(unit):
		# Come at Me: it goes for You at once, from wherever it stands.
		strike_you(sim, unit)
		return
	if sim.marks != null and sim.marks.goes_for_you(unit):
		sim.marks.act(unit)
		return
	var held: BattleUnit = sim.marks.held_by(unit) if sim.marks != null else null
	if held == null and unit.flags.has("prey") and _hunt(sim, unit):
		return
	var hunts := held == null and is_hunter(sim, unit)
	if held != null:
		unit.target = held
	elif hunts:
		unit.target = _hunter_aim(sim, unit)
	var ordered := sim.ordered_target(unit)
	if ordered != null:
		unit.target = ordered
	var flies := hunts and unit.target == null and unit.data.hunt == UnitData.Hunt.PLAYER
	if not flies and (unit.target == null or not unit.target.is_alive() or unit.target.flags.has("wake")):
		unit.target = sim._find_target(unit)
	var taunt := sim.fusion_rules.taunter(sim, unit) if sim.fusion_rules != null else null
	if taunt == null and sim.totem_rules != null:
		taunt = sim.totem_rules.taunter(sim, unit)
	if taunt != null:
		unit.target = taunt
	elif ordered == null and held == null:
		unit.target = ReachRules.hittable(sim, unit, unit.target)
	var siege := sim.fusion_rules != null and sim.fusion_rules.sieging(unit)
	var foe := unit.target
	if foe == null:
		# No heroes left, or it flies past them: enemies walk up to the player and hit. They wait while one is only hidden.
		if unit.team == BattleSim.Team.ENEMY and (flies or sim.fusion_rules == null or not sim.fusion_rules.any_hidden(sim)):
			_advance_on_player(sim, unit)
		return
	unit.flags.erase("at_player")
	if sim.hero_rules != null and sim.hero_rules.rests(unit):
		return
	if siege or BattleSim._distance(unit.cell, foe.cell) <= unit.attack_range:
		if unit.attack_cooldown <= BattleSim.COOLDOWN_EPSILON:
			_strike(sim, unit, foe)
	elif unit.attack_cooldown <= BattleSim.COOLDOWN_EPSILON and unit.move_cooldown <= 0:
		var from := unit.cell
		_move_towards(sim, unit, foe.cell)
		if unit.cell != from:
			_pay_step(sim, unit)
		else:
			unit.move_cooldown = unit.move_ticks # Blocked: look again in a moment.


static func _strike(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> void:
	_restart_cooldown(sim, unit, _attack_interval(sim, unit))
	if unit.summoned:
		sim.wisp_cards.summons(sim).summon_attack(sim, unit, foe)
		return
	if sim.relic_rules != null:
		if sim.relic_rules.intercept(sim, unit, foe):
			return
		foe = sim.relic_rules.attack_target(sim, unit, foe)
	sim._attack(unit, foe)


## An attack on You from where `unit` stands, when it is due.
static func strike_you(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.attack_cooldown <= BattleSim.COOLDOWN_EPSILON:
		_restart_cooldown(sim, unit, _attack_interval(sim, unit))
		sim._attack(unit, sim.commander)


## A marked walker on its way (MarkRules): a fast step, or a hit on a hero when its way is closed.
static func run_to_you(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.attack_cooldown > BattleSim.COOLDOWN_EPSILON:
		return
	var step_to := _step_to_player(sim, unit, MarkRules.REACH)
	if step_to == unit.cell:
		var hero := hero_in_reach(sim, unit)
		if hero != null:
			unit.target = hero
			_strike(sim, unit, hero)
	elif step_to != BattleSim.NOWHERE and sim.unit_at(step_to) == null:
		place_unit(sim, unit, step_to)
		_pay_step(sim, unit, MarkRules.RUN)


static func way_closed(sim: BattleSim, unit: BattleUnit) -> bool:
	return _step_to_player(sim, unit, MarkRules.REACH) == unit.cell


static func hero_in_reach(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	var foe := ReachRules.hittable(sim, unit, sim._find_target(unit))
	return foe if foe != null and BattleSim._distance(unit.cell, foe.cell) <= unit.attack_range else null


## A step of one cell uses up one attack: walking and hitting share one clock. Slow units never
## take longer than a turn / rules.min_steps_per_turn; walking bonuses keep their ratio.
static func _pay_step(sim: BattleSim, unit: BattleUnit, share: float = 1.0) -> void:
	_restart_cooldown(sim, unit, step_time(sim, unit, share))


## Ticks one step costs; `share` below 1 for a faster walk.
static func step_time(sim: BattleSim, unit: BattleUnit, share: float = 1.0) -> float:
	var factor := 0.5 if sim.perk_rules != null and sim.perk_rules.standing(unit) else 1.0
	var longest := sim.turn_ticks() / maxf(sim.rules.min_steps_per_turn, 0.01)
	return minf(_attack_interval(sim, unit), longest) * factor * share


## Walks into attack range of PLAYER_CELL. An enemy that cannot get any closer, because the
## cells are taken or missing, hits from where it stands, so a fight never hangs.
static func _advance_on_player(sim: BattleSim, unit: BattleUnit) -> void:
	if BattleSim._distance(unit.cell, BattleSim.PLAYER_CELL) <= unit.attack_range:
		unit.flags["at_player"] = true
	elif unit.attack_cooldown <= BattleSim.COOLDOWN_EPSILON and unit.move_cooldown <= 0:
		var step_to := _step_to_player(sim, unit)
		if step_to != unit.cell:
			unit.flags.erase("at_player")
			# NOWHERE or a taken cell: a comrade is in the way for a moment.
			if step_to != BattleSim.NOWHERE and sim.unit_at(step_to) == null:
				place_unit(sim, unit, step_to)
				_pay_step(sim, unit)
			return
		# Stuck: look for a way again after a step's time.
		unit.move_cooldown = unit.move_ticks
		unit.flags["at_player"] = true
	elif not unit.flags.has("at_player"):
		return
	if unit.attack_cooldown <= BattleSim.COOLDOWN_EPSILON:
		_restart_cooldown(sim, unit, _attack_interval(sim, unit))
		sim._attack(unit, sim.commander)


## The first step towards a cell from which `unit` is closer to being in range of the player:
## unit.cell when there is none, NOWHERE or a taken cell when it has to wait.
static func _step_to_player(sim: BattleSim, unit: BattleUnit, reach: int = -1) -> Vector2i:
	var free := _search_player(sim, unit, false, reach)
	if free["short"] <= 0:
		return free["step"]
	var waiting := _search_player(sim, unit, true, reach)
	if waiting["short"] < free["short"]:
		return waiting["step"] if sim.unit_at(waiting["step"]) == null else BattleSim.NOWHERE
	return free["step"]


## Breadth-first over the floor: the reachable cell that leaves the fewest cells between
## `unit` and attack range, then the fewest steps. With `past_walkers` it also goes through
## comrades closer to the player that are still on their way (so two never wait on each other).
static func _search_player(sim: BattleSim, unit: BattleUnit, past_walkers: bool, reach: int = -1) -> Dictionary:
	var within := unit.attack_range if reach < 0 else reach
	var best := {"step": unit.cell, "short": BattleSim._distance(unit.cell, BattleSim.PLAYER_CELL) - within}
	var own := BattleSim._distance(unit.cell, BattleSim.PLAYER_CELL)
	var first: Dictionary = {unit.cell: unit.cell} ## Cell -> first step towards it.
	var frontier: Array[Vector2i] = [unit.cell]
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		var found_distance := 1 << 30
		for from in frontier:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var cell := from + Vector2i(dx, dy)
					if first.has(cell) or not sim.layout.has_cell(cell):
						continue
					var other := sim.unit_at(cell)
					if other != null and not (past_walkers and _is_walking(sim, other) and BattleSim._distance(cell, BattleSim.PLAYER_CELL) < own \
							and (other.team == unit.team or not is_hunter(sim, unit))):
						continue
					first[cell] = cell if from == unit.cell else first[from]
					next.append(cell)
					var short := maxi(BattleSim._distance(cell, BattleSim.PLAYER_CELL) - within, 0)
					var distance := BattleSim._distance_sq(cell, BattleSim.PLAYER_CELL)
					# Fewer cells short wins; among equals the fewest steps, then the nearest.
					if short < best["short"] or (short == best["short"] and distance < found_distance and found_distance < (1 << 30)):
						best = {"step": first[cell], "short": short}
						found_distance = distance
		frontier = next
	return best


## Whether a comrade in the way is expected to move on.
static func _is_walking(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.can_act(unit) and not unit.flags.has("at_player")


## The player's own basic attack, at the enemy closest to your side.
static func _act_you(sim: BattleSim) -> void:
	if sim.commander.stun_ticks > 0:
		sim.commander.stun_ticks -= 1
		if sim.commander.stun_ticks == 0:
			sim._end_stun(sim.commander)
		return
	sim.commander.attack_cooldown -= 1
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return
	sim.commander.target = sim._closest_to_source(sim.commander, foes)
	if sim.commander.attack_cooldown <= BattleSim.COOLDOWN_EPSILON:
		_restart_cooldown(sim, sim.commander, sim.commander.attack_interval_ticks())
		sim._attack(sim.commander, sim.commander.target)


## Keeps the part of a tick a hit came late, so the fractions of speed add up over turns; time
## spent out of reach is not saved.
static func _restart_cooldown(_sim: BattleSim, unit: BattleUnit, interval: float) -> void:
	unit.attack_cooldown = interval + (unit.attack_cooldown if unit.attack_cooldown > -1.0 + BattleSim.COOLDOWN_EPSILON else 0.0)


static func _move_towards(sim: BattleSim, unit: BattleUnit, goal: Vector2i) -> void:
	# Greedy steps can get stuck behind a missing part of the floor.
	if not sim.layout.gone.is_empty():
		var next := _path_step(sim, unit, goal)
		if next != unit.cell:
			place_unit(sim, unit, next)
		return
	var best := unit.cell
	var best_score := BattleSim._distance(unit.cell, goal) * 100 + BattleSim._distance_sq(unit.cell, goal)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var cell := unit.cell + Vector2i(dx, dy)
			if not BattleSim.is_on_board(cell) or sim.unit_at(cell) != null:
				continue
			var score := BattleSim._distance(cell, goal) * 100 + BattleSim._distance_sq(cell, goal)
			if score < best_score:
				best = cell
				best_score = score
	if best != unit.cell:
		place_unit(sim, unit, best)


## First step of a shortest walk to a cell in range of `goal`: around other units, or,
## when they close every way, along the shape of the floor if that step is free.
static func _path_step(sim: BattleSim, unit: BattleUnit, goal: Vector2i, exact: bool = false) -> Vector2i:
	var next := _search_step(sim, unit, goal, false, exact)
	if next == unit.cell:
		next = _search_step(sim, unit, goal, true, exact)
	return next if next == unit.cell or sim.unit_at(next) == null else unit.cell


## Breadth-first; of the cells equally many steps away the one nearest `goal` wins.
static func _search_step(sim: BattleSim, unit: BattleUnit, goal: Vector2i, through_units: bool, exact: bool = false) -> Vector2i:
	var reach := 0 if exact else maxi(unit.attack_range, 1)
	var first: Dictionary = {unit.cell: unit.cell} ## Cell -> first step towards it.
	var frontier: Array[Vector2i] = [unit.cell]
	while not frontier.is_empty():
		var next: Array[Vector2i] = []
		var best := unit.cell
		var best_distance := 1 << 30
		for from in frontier:
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var cell := from + Vector2i(dx, dy)
					if first.has(cell) or not sim.layout.has_cell(cell) or (not through_units and sim.unit_at(cell) != null):
						continue
					first[cell] = cell if from == unit.cell else first[from]
					next.append(cell)
					if BattleSim._distance(cell, goal) <= reach and BattleSim._distance_sq(cell, goal) < best_distance:
						best = first[cell]
						best_distance = BattleSim._distance_sq(cell, goal)
		if best != unit.cell:
			return best
		frontier = next
	return unit.cell


static func place_unit(sim: BattleSim, unit: BattleUnit, cell: Vector2i) -> void:
	unit.cell = cell
	sim._emit("move", {"unit": unit.id, "cell": cell})
	_update_spot(sim, unit)


## The BoardLayout.Spot that works on a unit, or -1. You are not on the board.
static func spot_of(sim: BattleSim, unit: BattleUnit) -> int:
	if sim.boss_rules != null and unit == sim.boss_rules.boss:
		return -1
	return -1 if unit.is_commander else sim.layout.spots.get(unit.cell, -1)


## Tells the screen when a unit steps on or off a spot (dying steps off).
static func _update_spot(sim: BattleSim, unit: BattleUnit) -> void:
	var now := spot_of(sim, unit) if unit.is_alive() else -1
	if now == unit.spot:
		return
	if unit.spot >= 0:
		sim._emit("spot", {"unit": unit.id, "spot": unit.spot, "on": false})
	unit.spot = now
	if now >= 0:
		sim._emit("spot", {"unit": unit.id, "spot": now, "on": true})


static func _sync_spots(sim: BattleSim) -> void:
	if sim.layout.spots.is_empty():
		return
	for unit in sim.units:
		_update_spot(sim, unit)


## Ember, when the turn ends.
static func _tick_spot(sim: BattleSim, unit: BattleUnit) -> void:
	if not unit.is_alive() or sim.finished or unit.flags.has("wake"):
		return
	if spot_of(sim, unit) == BoardLayout.Spot.EMBER:
		var previous_source := sim._source
		if unit.team == BattleSim.Team.ENEMY:
			sim._source = FightSources.source(&"other", &"ember", "Ember floor", sim.commander)
		sim.lose_hp(unit, maxi(int(round(unit.max_hp * sim.rules.spot_ember_percent / 100.0)), 1), "Ember")
		sim._source = previous_source


static func _attack_interval(sim: BattleSim, unit: BattleUnit, extra: float = 0.0) -> float:
	if spot_of(sim, unit) == BoardLayout.Spot.MIRE:
		extra -= sim.rules.spot_mire_attacks
	var ticks := unit.attack_interval_ticks(extra)
	if sim.perk_rules != null and sim.perk_rules.standing(unit):
		ticks = maxf(ticks / 2.0, 1.0)
	if sim.hero_rules != null:
		ticks = sim.hero_rules.hasted(unit, ticks)
	return ticks if sim.fusion_rules == null else sim.fusion_rules.hasted(unit, ticks)


## Moves the units one after the other to the free cells nearest the aim point.
static func pull(sim: BattleSim, targets: Array[BattleUnit]) -> void:
	if targets.is_empty():
		return
	var center := sim._aim
	if center == BattleSim.NO_AIM:
		center = Vector2.ZERO
		for unit in targets:
			center += Vector2(unit.cell) / targets.size()
	var rest := targets.duplicate()
	while not rest.is_empty():
		var next: BattleUnit = rest[0]
		for unit: BattleUnit in rest:
			if center.distance_squared_to(Vector2(unit.cell)) < center.distance_squared_to(Vector2(next.cell)):
				next = unit
		rest.erase(next)
		if next.is_boss or next.is_commander or UnitPassives.has(next, &"rooted"):
			continue
		var cell := sim._free_cell(center, next)
		if center.distance_squared_to(Vector2(cell)) < center.distance_squared_to(Vector2(next.cell)):
			place_unit(sim, next, cell)
