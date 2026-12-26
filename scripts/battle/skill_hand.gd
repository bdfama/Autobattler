class_name SkillHand
extends RefCounted
## Charge bars and the skill cards of heroes: filling, holding, playing, queueing and walking to cast.
## Static functions on the state of BattleSim; other scripts call them through it.


## Sizes the bar for the next skill; call after that changed.
static func set_bar(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.max_mana <= 0:
		return
	var size := maxi(roundi(charge_turns(sim, unit) * GameRules.CHARGE_PER_TURN * unit.charge_factor), 1)
	if size == unit.max_mana:
		return
	unit.max_mana = size
	if not sim._held.has(unit):
		unit.mana = mini(unit.mana, size - 1)
	sim._emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": size})


## Turns the next skill of `unit` needs: 2 for a Detonate or a heavy skill, else 1.
static func charge_turns(sim: BattleSim, unit: BattleUnit) -> int:
	if not unit.hero_skills.is_empty():
		var entry := _hero_entry(sim, unit, unit.next_skill)
		if entry.has("fusion"):
			return entry["fusion"].charge if entry["fusion"] is HeroMoveData else 1
		return HeroSkill.charge_turns(entry["index"])
	if not unit.ability_effects.is_empty() or not unit.part_ability.is_empty():
		var size := unit.data.ability_mana if unit.data != null else 0
		return 3 if size >= sim.rules.slow_ability_mana else 2 if size >= sim.rules.heavy_ability_mana else 1
	if not unit.skill_casts.is_empty() and unit.skill_casts[0]["combo_type"] == CardData.ComboType.DETONATE:
		return 2
	return 1


## Relics that changed the mana regeneration ("mregen") change this.
static func _turn_charge(_sim: BattleSim, unit: BattleUnit) -> int:
	return maxi(roundi(GameRules.CHARGE_PER_TURN * unit.charge_rate * maxf(1.0 + unit.bonus_of("mregen") / 100.0, 0.0)), 0)


## One turn of charge for every living unit with a bar. A waiting card does not charge the next;
## stun and relics stop it as they stop all charge.
static func _charge_turn(sim: BattleSim) -> void:
	for unit in sim.units + ([sim.commander] as Array[BattleUnit]) + sim.companions:
		if unit.max_mana <= 0 or not unit.is_alive() or sim.is_silenced(unit) or sim._held.has(unit) or sim._casting.has(unit) \
				or sim._is_jailed(unit) or sim.legends.stolen.misses_turn(unit):
			continue
		var amount := _turn_charge(sim, unit)
		if unit.companion:
			_fill(sim, unit, amount)
		else:
			gain_mana(sim, unit, amount)
	for i in sim.player_skills.size():
		var full := sim.player_skills[i].data.player_charge_turns() # 0 for an ultimate
		if sim._player_charge[i] < full and not sim.is_own_skill_locked(i) and not sim.skill_rules.is_spent(sim.player_skills[i].data):
			sim._player_charge[i] += 1
			if sim._player_charge[i] == full:
				sim._emit("player_skill_ready", {"index": i})


## Every running tick: full bars cast (or become a card), fallen units lose their card, and without
## hold_skills waiting cards are cast.
static func _tick_bars(sim: BattleSim) -> void:
	for unit in sim.units + sim.companions + ([sim.commander] as Array[BattleUnit]):
		if sim.finished:
			return
		if sim._held.has(unit):
			if not unit.companion and not unit.is_alive():
				_drop_card(sim, unit)
			elif not sim.hold_skills and _playable(sim, unit) and not CardRefusals.is_enraged(unit):
				var saved: int = sim._held[unit]["saved"]
				_remove_card(sim, unit, false)
				_cast_held(sim, unit, saved)
		elif unit.max_mana > 0 and unit.mana >= unit.max_mana:
			_release(sim, unit)


## A full bar: a skill card for your side with hold_skills, else it casts now.
static func _release(sim: BattleSim, unit: BattleUnit) -> void:
	if sim.finished or not unit.is_alive() or unit.flags.has("taken") or sim._casting.has(unit) or not _playable(sim, unit) \
			or sim.legends.stolen.misses_turn(unit):
		return
	if _holds(sim, unit):
		_hold(sim, unit)
		return
	if CardRefusals.is_enraged(unit):
		return
	var carry := mini(unit.charge_carry, unit.max_mana - 1)
	unit.charge_carry = 0
	unit.mana = 0
	unit.mana = carry
	_cast_or_walk(sim, unit, BattleSim.NO_AIM, carry)


static func _holds(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.hold_skills and unit.team == BattleSim.Team.PLAYER and not next_cast(sim, unit).is_empty()


static func _hold(sim: BattleSim, unit: BattleUnit) -> void:
	sim._held[unit] = {"saved": mini(unit.charge_carry, unit.max_mana - 1), "since": sim.turn}
	unit.charge_carry = 0
	sim._emit("skill_ready", {"unit": unit.id})


## Adds charge (100 = one turn); a full bar casts the unit's ability, or
## becomes a skill card. While planning nothing casts: it waits until the turn runs.
static func gain_mana(sim: BattleSim, unit: BattleUnit, amount: int) -> void:
	if unit.companion:
		return # Only turns charge it.
	if sim.relic_rules != null:
		unit = sim.relic_rules.mana_receiver(sim, unit)
	if unit == null or unit.max_mana <= 0 or sim.finished or unit.flags.has("taken") or unit.stun_ticks > 0 or sim.is_silenced(unit) \
			or sim._is_jailed(unit) or is_walking_to_cast(sim, unit) or sim.legends.stolen.misses_turn(unit):
		return
	if unit.mod_of("mana") != 0.0:
		amount = maxi(int(round(amount * (1.0 + unit.mod_of("mana") / 100.0))), 0)
	if sim._held.has(unit) or is_queued(sim, unit):
		_save_mana(sim, unit, amount)
		return
	_fill(sim, unit, amount)


static func _fill(sim: BattleSim, unit: BattleUnit, amount: int) -> void:
	var total := unit.mana + amount
	unit.mana = mini(total, unit.max_mana)
	sim._emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})
	if unit.mana < unit.max_mana:
		return
	unit.charge_carry = mini(unit.charge_carry + total - unit.max_mana, unit.max_mana - 1)
	if _holds(sim, unit):
		_hold(sim, unit)
	elif not sim.planning:
		_release(sim, unit)


## Charge from a card or relic effect: it never casts in the middle of something else. A bar it
## fills becomes a skill card; without cards it stops just short and the next charge casts.
static func add_mana(sim: BattleSim, unit: BattleUnit, amount: int) -> void:
	if unit.companion or unit.max_mana <= 0 or sim.finished or amount <= 0 or unit.flags.has("taken") or is_walking_to_cast(sim, unit) \
			or sim.is_silenced(unit) or sim._is_jailed(unit):
		return
	if sim._held.has(unit) or is_queued(sim, unit):
		_save_mana(sim, unit, amount)
		return
	if unit.mana + amount >= unit.max_mana and _holds(sim, unit) and _playable(sim, unit):
		_fill(sim, unit, amount)
		return
	unit.mana = clampi(unit.mana + amount, 0, unit.max_mana - 1)
	sim._emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})


## Mana that comes in while the skill card waits goes to the next bar, so waiting for the
## right moment in the order costs nothing. _start_bar() hands it out.
static func _save_mana(sim: BattleSim, unit: BattleUnit, amount: int) -> void:
	var entry: Dictionary = sim._held[unit] if sim._held.has(unit) else sim._casting[unit]
	entry["saved"] += maxi(amount, 0)


## The waiting skill cards, oldest first: {"unit", "id", "name", "element", "playable",
## "companion", "waited" (turns it is ready), "turns" (0), "charge_turns", "time_left" (1),
## "seconds" (0)}. A ready card never runs out.
static func ready_skills(sim: BattleSim) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if sim.finished:
		return result
	for unit: BattleUnit in sim._held:
		var card := next_cast(sim, unit)
		card["unit"] = unit
		card["time_left"] = 1.0
		card["playable"] = _playable(sim, unit) and not CardRefusals.is_enraged(unit)
		card["companion"] = unit.companion
		card["turns"] = 0
		card["charge_turns"] = charge_turns(sim, unit)
		card["waited"] = sim.turn - int(sim._held[unit]["since"])
		card["queued"] = false
		result.append(card)
	return result


## A card for every living unit with a skill, in a fixed order, also while it still charges:
## the entry of ready_skills() plus "charge" 0..1, "ready" and "queued" (played, casts when the
## turn runs); "turns" is how many turn ends it still needs.
static func skill_cards(sim: BattleSim) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if sim.finished:
		return result
	var ready := {}
	for card in ready_skills(sim):
		ready[card["unit"]] = card
	for unit in sim.everyone() + sim.companions:
		if ready.has(unit):
			ready[unit]["charge"] = 1.0
			ready[unit]["ready"] = true
			result.append(ready[unit])
		elif unit.max_mana > 0 and not unit.flags.has("taken") and not next_cast(sim, unit).is_empty():
			var card := next_cast(sim, unit)
			var turns := ceili(float(unit.max_mana - unit.mana) / maxi(_turn_charge(sim, unit), 1))
			card.merge({"unit": unit, "time_left": 1.0, "playable": false, "ready": false, "walking": is_walking_to_cast(sim, unit),
				"queued": is_queued(sim, unit),
				"charge": clampf(float(unit.mana) / unit.max_mana, 0.0, 1.0), "companion": unit.companion, "waited": 0,
				"turns": turns, "charge_turns": charge_turns(sim, unit)})
			result.append(card)
	return result


## Plays the skill card of `unit`: the order and the Mult count now, the skill casts when the turn
## runs (_release_queued). `aim` is for an aimed skill (skill_aim), NO_AIM picks best_skill_aim(); an
## aim that hits nobody is refused. `focus` is the clicked unit (skill_picks), null leaves the choice
## to the skill.
static func play_skill(sim: BattleSim, unit: BattleUnit, aim: Vector2 = BattleSim.NO_AIM, focus: BattleUnit = null) -> bool:
	if sim.finished or not sim.planning or not sim._held.has(unit) or not _playable(sim, unit) \
			or CardRefusals.is_enraged(unit):
		return false
	var by_hand := aim != BattleSim.NO_AIM
	if sim.skill_aim(unit).is_empty():
		aim = BattleSim.NO_AIM
	elif aim == BattleSim.NO_AIM:
		aim = sim.best_skill_aim(unit)
	elif sim.skill_aim_targets(unit, aim).is_empty():
		return false
	var card := next_cast(sim, unit)
	var order := sim._order_pick(unit, aim if by_hand else BattleSim.NO_AIM, focus)
	# "auto": nobody aimed, so a replay passes NO_AIM and gives no order either.
	sim.command_log.append({"tick": sim.tick, "turn": sim.turn, "skill": unit.id, "aim": aim,
		"focus": focus.id if focus != null else "", "auto": not by_hand})
	sim.cards_played += 1
	sim._chosen = focus if focus != null and focus.is_alive() else null
	var saved: int = sim._held[unit]["saved"]
	_remove_card(sim, unit, true)
	if order != null:
		unit.flags[BattleSim.ORDER] = order.id
		sim._emit("steer", {"unit": unit.id, "target": order.id})
	sim.ultimates.on_played(sim, &"hero_skill", card["combo_type"])
	sim._count_card(card["element"], 0, card["combo_type"], BattleSim.hero_pairs)
	SkillCards.played(sim, unit)
	if unit.is_alive() and not sim.finished:
		# A Detonate keeps the Mult it hits with; the combo itself starts over now.
		sim._casting[unit] = {"queued": true, "aim": aim, "factor": sim.mult.hit_value(), "saved": saved, "chosen": sim._chosen}
		unit.mana = 0
		sim._emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
		sim._emit("skill_queued", {"unit": unit.id, "aim": aim})
	sim._chosen = null
	CardOrder._end_detonate(sim)
	sim.surges.check()
	sim._check_end()
	sim._sync_spots()
	return true


## A played skill that has not cast yet.
static func is_queued(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim._casting.has(unit) and sim._casting[unit].has("queued")


## Where the queued skill of `unit` is aimed; NO_AIM without one.
static func queued_aim(sim: BattleSim, unit: BattleUnit) -> Vector2:
	return sim._casting[unit]["aim"] if is_queued(sim, unit) else BattleSim.NO_AIM


## One queued skill in the order they were played, every QUEUE_GAP_TICKS. A stunned caster waits
## and the others go first; a fallen one has lost it (_on_died).
static func _release_queued(sim: BattleSim) -> void:
	if sim.tick < sim._queue_ready or sim.finished:
		return
	for unit: BattleUnit in sim._casting.keys():
		if not is_queued(sim, unit) or not sim.can_act(unit):
			continue
		var entry: Dictionary = sim._casting[unit]
		sim._casting.erase(unit)
		# Enraged after it was played: the card comes back, the bar stays full.
		if CardRefusals.is_enraged(unit):
			unit.mana = unit.max_mana
			unit.charge_carry = entry["saved"]
			sim._emit("mana", {"unit": unit.id, "mana": unit.mana, "max_mana": unit.max_mana})
			_hold(sim, unit)
			continue
		sim._queue_ready = sim.tick + BattleSim.QUEUE_GAP_TICKS
		var chosen: BattleUnit = entry["chosen"]
		var lost := chosen != null and not chosen.is_alive()
		if lost:
			chosen = null
		var aim: Vector2 = entry["aim"]
		if aim != BattleSim.NO_AIM and (lost or sim.skill_aim_targets(unit, aim).is_empty()):
			aim = _follow_aim(sim, unit, chosen)
		sim._mult_override = entry["factor"]
		sim._chosen = chosen
		_cast_held(sim, unit, entry["saved"], aim)
		sim._chosen = null
		sim._mult_override = -1.0
		return


## What cast_all() shows for `unit` next, as {"id", "name", "element", "combo_type"}: its next hero or
## fusion skill, else its ability, else its first gear skill. Empty when it has none.
static func next_cast(sim: BattleSim, unit: BattleUnit) -> Dictionary:
	if not unit.hero_skills.is_empty():
		var entry := _hero_entry(sim, unit, unit.next_skill)
		var source: UnitData = entry["unit"]
		if entry.has("fusion"):
			return {"id": entry["fusion"].id, "name": entry["fusion"].display_name,
				"element": entry["fusion"].element_for(source.element) if entry["fusion"] is HeroMoveData else int(source.element),
				"combo_type": _skill_type(sim, entry["fusion"].combo_type) if entry["fusion"] is HeroMoveData else CardData.ComboType.CHAIN}
		return {"id": BattleSim._skill_id(source, entry["index"]), "name": source.skill_names[entry["index"]], "element": int(source.element),
			"combo_type": _skill_type(sim, HeroSkill.combo_type(entry["index"]))}
	if not unit.ability_effects.is_empty():
		return {"id": &"ability", "name": unit.ability_name, "element": int(unit.element), "combo_type": CardData.ComboType.CHAIN}
	if not unit.part_ability.is_empty():
		return {"id": &"part_ability", "name": unit.part_ability["name"], "element": int(unit.part_ability["element"]),
			"combo_type": CardData.ComboType.CHAIN}
	if not unit.skill_casts.is_empty():
		var cast := unit.skill_casts[0]
		return {"id": cast["id"], "name": cast["name"], "element": int(cast["element"]),
			"combo_type": _skill_type(sim, cast["combo_type"])}
	return {}


## The combo type a hero's skill has now: a ban can make a Detonate a Chain.
static func _skill_type(sim: BattleSim, type: int) -> int:
	return sim.ban_rules.skill_type(sim, type) if sim.ban_rules != null else type


static func is_holding(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim._held.has(unit)


static func _hero_entry(_sim: BattleSim, unit: BattleUnit, index: int) -> Dictionary:
	return unit.hero_skills[maxi(index, 0) % unit.hero_skills.size()]


static func _playable(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.can_act(unit) and not sim._is_jailed(unit)


static func _remove_card(sim: BattleSim, unit: BattleUnit, played: bool) -> void:
	sim._held.erase(unit)
	sim._emit("skill_gone", {"unit": unit.id, "played": played})


## A fallen unit loses its card and the full bar with it.
static func _drop_card(sim: BattleSim, unit: BattleUnit) -> void:
	unit.mana = 0
	sim._emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
	_remove_card(sim, unit, false)


## Fills the bar after a used card with the mana saved while it waited, as if it came in now: a
## full bar is ready again at once. Call it when the bar has the size of the next skill.
static func _start_bar(sim: BattleSim, unit: BattleUnit, saved: int) -> void:
	if saved <= 0 or sim.finished or not unit.is_alive() or unit.max_mana <= 0:
		return
	if unit.companion:
		_fill(sim, unit, saved)
	else:
		add_mana(sim, unit, saved)


## `saved`: the mana it gained while the card waited, the start of the next bar.
static func _cast_held(sim: BattleSim, unit: BattleUnit, saved: int, aim: Vector2 = BattleSim.NO_AIM) -> void:
	unit.mana = 0
	sim._emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
	var ordered := sim.ordered_target(unit)
	if ordered != null:
		unit.target = ordered
	if unit.target == null or not unit.target.is_alive():
		var foes := sim.living(BattleSim.Team.ENEMY)
		if unit.is_commander or unit.companion:
			unit.target = null if foes.is_empty() else sim._closest_to_source(unit, foes)
		else:
			unit.target = sim._find_target(unit)
	_cast_or_walk(sim, unit, aim, saved)
	if not sim._casting.has(unit): # Else the walk hands it out after the cast.
		_start_bar(sim, unit, saved)


## Casts now, or, when the aim is out of reach, first walks there. `saved`: mana for the next
## bar, which only starts filling after the cast.
static func _cast_or_walk(sim: BattleSim, unit: BattleUnit, aim: Vector2, saved: int) -> void:
	if sim._cast_range(unit) < INF and not sim.skill_aim(unit).is_empty():
		# Counting the card can kill or move the one it was aimed at: then aim again.
		if aim != BattleSim.NO_AIM and sim.skill_aim_targets(unit, aim).is_empty():
			aim = BattleSim.NO_AIM
		var wanted := sim.best_skill_aim(unit) if aim == BattleSim.NO_AIM else aim
		if wanted != BattleSim.NO_AIM:
			var plan := sim.cast_plan(unit, wanted)
			if not plan["in_range"] and plan["possible"]:
				# Counted now, as if it was cast: the delayed cast keeps this Mult.
				sim._casting[unit] = {"free": aim == BattleSim.NO_AIM, "aim": wanted, "factor": sim.mult.hit_value() if sim._mult_override < 0.0 else sim._mult_override, "saved": saved, "until": sim.tick + BattleSim.CAST_WALK_MAX_TICKS,
					"next": float(sim.tick), "chosen": sim._chosen}
				unit.mana = 0
				sim._emit("mana", {"unit": unit.id, "mana": 0, "max_mana": unit.max_mana})
				sim._emit("cast_walk", {"unit": unit.id, "cell": plan["cell"], "aim": wanted})
				return
			if not plan["in_range"]:
				aim = BattleSim.NO_AIM
	sim.cast_all(unit, {}, aim)


static func is_walking_to_cast(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim._casting.has(unit) and not sim._casting[unit].has("queued")


static func _walk_to_cast(sim: BattleSim, unit: BattleUnit) -> void:
	var entry: Dictionary = sim._casting[unit]
	if sim.tick < entry["until"]:
		if sim.tick < entry["next"]:
			return
		# The enemies walked away from the aim: follow them instead of hitting nobody. A skill
		# nobody aimed is cast from here as soon as that hits anyone.
		if entry["free"] or sim.skill_aim_targets(unit, entry["aim"]).is_empty():
			var again := _follow_aim(sim, unit, entry["chosen"])
			if again != BattleSim.NO_AIM:
				entry["aim"] = again
		var plan := sim.cast_plan(unit, entry["aim"])
		if not plan["in_range"] and plan["possible"]:
			var step_to := MoveRules._path_step(sim, unit, plan["cell"], true)
			if step_to != unit.cell:
				entry["next"] = maxf(entry["next"] + BattleSim.CAST_WALK_TICKS, sim.tick + 1.0)
				sim.place_unit(unit, step_to)
			return
	sim._casting.erase(unit)
	var aim: Vector2 = entry["aim"]
	# Out of reach (time is up) or nobody there any more: the best aim from here, or nothing.
	if not sim._in_reach(unit.cell, aim, CastAim._aim_range(sim, unit)) or sim.skill_aim_targets(unit, aim).is_empty():
		aim = BattleSim.NO_AIM
	sim._mult_override = entry["factor"]
	sim._chosen = entry["chosen"]
	sim.cast_all(unit, {}, aim)
	sim._chosen = null
	sim._mult_override = -1.0
	_start_bar(sim, unit, entry["saved"])


## The new aim of a walking hero: at the enemy the player picked while it lives, else the best one.
static func _follow_aim(sim: BattleSim, unit: BattleUnit, chosen: BattleUnit) -> Vector2:
	if chosen != null and chosen.is_alive() and sim.skill_aim_targets(unit, Vector2(chosen.cell)).has(chosen):
		return Vector2(chosen.cell)
	return sim.best_skill_aim(unit)
