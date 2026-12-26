class_name RelicTurns
extends RefCounted
## What RelicRules does by the clock: fight start, end of the opening, end of a turn, encasing and waking.
## State of the fight stays in RelicRules.


static func on_start(relics: RelicRules, sim: BattleSim) -> void:
	relics.elements.on_start(sim, relics)
	relics._started = true
	relics.opening_end = sim.ticks(BattleSim.OPENING_TURNS)
	relics.refresh(sim)
	BuildRelics.on_start(sim, relics)
	var team := relics._heroes(sim)
	for relic in relics.rolled:
		sim.report_relic(relic)
	if relics.has(&"slow_motion"):
		relics._flash(sim, &"slow_motion")
	if relics.has(&"tether") and team.size() > 1:
		var strong := team[0]
		var weak := team[0]
		for unit in team:
			if unit.hp > strong.hp:
				strong = unit
			if unit.hp < weak.hp:
				weak = unit
		if strong != weak:
			relics._once["strong"] = strong.id
			relics._once["weak"] = weak.id
	if relics.has(&"glass_shield"):
		var as_glass_shield := relics._as(sim, &"glass_shield")
		for unit in team:
			sim.gain_block(unit)
			unit.flags["glass"] = unit.block > 0
		sim.restore_source(as_glass_shield)
		relics._flash(sim, &"glass_shield")
	if relics.has(&"shield_sword"):
		var as_shield_sword := relics._as(sim, &"shield_sword")
		for unit in team:
			sim.gain_block(unit)
		sim.restore_source(as_shield_sword)
	if relics.has(&"hibernation") and team.size() > 1:
		var sleeper := team[0]
		for unit in team:
			if unit.max_hp < sleeper.max_hp:
				sleeper = unit
		sleeper.flags["sleep"] = true
		_encase(relics, sim, sleeper, relics.val(&"hibernation", "turns"))
		relics._flash(sim, &"hibernation")
	if relics.has(&"bio_overclock"):
		for unit in team:
			if unit.is_merged():
				var as_bio_overclock := relics._as(sim, &"bio_overclock")
				sim.heal(unit, roundi(relics.val(&"bio_overclock", "heal")), unit)
				sim.restore_source(as_bio_overclock)
				for foe in relics._near(sim, unit, 3):
					sim.add_status(foe, BattleUnit.Status.WEAK, 1)
				relics._flash(sim, &"bio_overclock")


## The opening is over.
static func _on_late(relics: RelicRules, sim: BattleSim) -> void:
	var team := relics._heroes(sim)
	if relics.has(&"borrowed_time"):
		for unit in team:
			var loss := roundi(relics.val(&"borrowed_time", "cost_hp"))
			unit.flags["no_heal"] = sim.tick + sim.ticks(relics.val(&"borrowed_time", "cost_turns"))
			if loss > 0:
				sim.lose_hp(unit, loss, "Borrowed time")
		relics._flash(sim, &"borrowed_time")
	if relics.has(&"adrenaline") and not relics._once.has("opening_kill") and relics.val(&"adrenaline", "cost_weak") > 0.0:
		for unit in team:
			sim.add_status(unit, BattleUnit.Status.WEAK, int(relics.val(&"adrenaline", "cost_weak")))
	if relics.has(&"bunker"):
		_bunker(relics, sim, team)


static func _bunker(relics: RelicRules, sim: BattleSim, team: Array[BattleUnit]) -> void:
	var tank: BattleUnit = null
	for unit in team:
		if unit.data.unit_class == UnitData.UnitClass.SENTINEL and (tank == null or unit.hp > tank.hp):
			tank = unit
	if tank == null:
		return
	relics._flash(sim, &"bunker")
	for unit in team:
		if unit == tank:
			continue
		if sim.cells_apart(unit.cell, tank.cell) > 1:
			relics._move_next_to(sim, unit, tank)
		relics.add_timed(sim, unit, "block", relics.val(&"bunker", "block"), -1.0)
		relics.add_timed(sim, unit, "speed", -relics.val(&"bunker", "cost_attacks"), -1.0)


## What relics do once per turn, when it ends.
static func on_turn_end(relics: RelicRules, sim: BattleSim) -> void:
	if sim.finished:
		return
	relics.elements.draw_enemies(sim, relics)
	relics.elements.storm(sim, relics)
	if sim.finished:
		return
	var turn := sim.turn
	var opening := relics.is_opening(sim)
	var team := relics._heroes(sim)
	if relics.has(&"sanctuary") and not opening and relics.val_or(&"toxic_asset", "cost_no_cleanse") == 0.0 \
			and team.any(func(u: BattleUnit) -> bool: return u.data.unit_class == UnitData.UnitClass.CLERIC) \
			and relics._ready_for(sim, "sanctuary", relics.val(&"sanctuary", "every")):
		for unit in team:
			relics._cleanse(sim, unit)
		relics._flash(sim, &"sanctuary")
	if relics.has(&"shifting_sands") and turn % int(relics.val(&"shifting_sands", "every")) == 0 and team.size() > 1:
		var as_shifting_sands := relics._as(sim, &"shifting_sands")
		_shuffle(relics, sim, team)
		sim.restore_source(as_shifting_sands)
	if relics.has(&"panic_button") and not opening:
		for unit in sim.units:
			if unit.is_alive():
				var key := "taken" if unit.team == BattleSim.Team.ENEMY else "cost_taken"
				relics.add_timed(sim, unit, "hurt", relics.val(&"panic_button", key), -1.0)
				relics.add_timed(sim, unit, "extra_heal", -relics.val(&"panic_button", "healed"), -1.0)
		relics._flash(sim, &"panic_button")
	if relics.has(&"drone") and turn % int(relics.val(&"drone", "every")) == 0:
		for unit in team:
			if relics.is_type(unit, UnitData.HeroType.MECH):
				unit.flags["drone"] = true
		relics._flash(sim, &"drone")
	if relics.has(&"overheal"):
		for unit in team:
			var stored: float = unit.flags.get("overheal", 0.0)
			if stored >= 1.0:
				unit.flags["overheal"] = 0.0
				var as_overheal := relics._as(sim, &"overheal")
				RelicHits._blast(relics, sim, unit, stored * relics.val(&"overheal", "share") / 100.0, CardData.Element.LIGHT, 2)
				sim.restore_source(as_overheal)
				relics._flash(sim, &"overheal")
	for unit in team:
		if unit.flags.has("hologram"):
			sim.lose_hp(unit, maxi(roundi(relics.val_or(&"phoenix_chip", "cost_drain")), 0), "Hologram")
	NeutralRelics.on_turn_end(sim, relics, team)
	relics._expire_timed(sim)


static func _shuffle(relics: RelicRules, sim: BattleSim, team: Array[BattleUnit]) -> void:
	var cells: Array[Vector2i] = []
	for unit in team:
		cells.append(unit.cell)
	cells.append(cells.pop_front())
	for i in team.size():
		sim.place_unit(team[i], cells[i])
		sim.gain_block(team[i])
		relics.add_timed(sim, team[i], "crit", relics.val(&"shifting_sands", "crit"), 1.0)
		team[i].attack_cooldown += sim.ticks(relics.val(&"shifting_sands", "cost_delay"))
	relics._flash(sim, &"shifting_sands")


## An invulnerable hero that nobody targets and that does nothing until it wakes.
static func _encase(relics: RelicRules, sim: BattleSim, unit: BattleUnit, turns: float) -> void:
	unit.flags["wake"] = sim.tick + sim.ticks(turns)
	for foe in sim.living(BattleSim.Team.ENEMY):
		if foe.target == unit:
			foe.target = null


static func _wake(relics: RelicRules, sim: BattleSim, unit: BattleUnit) -> void:
	if unit.flags.has("sleep"):
		unit.flags.erase("sleep")
		var as_hibernation := relics._as(sim, &"hibernation")
		sim.gain_block(unit)
		sim.restore_source(as_hibernation)
		relics.add_timed(sim, unit, "str", relics.val(&"hibernation", "power"), -1.0)
		if unit.max_mana > 0:
			sim.add_mana(unit, unit.max_mana)
	elif unit.flags.has("phoenix"):
		unit.flags.erase("phoenix")
		unit.flags["hologram"] = true
		unit.hp = clampi(roundi(relics.val(&"phoenix_chip", "hp")), 1, unit.max_hp)
		sim.report_hp(unit, "Phoenix", unit.hp)
		relics.add_timed(sim, unit, "speed", relics.val(&"phoenix_chip", "attacks"), -1.0)
	elif unit.flags.has("pod"):
		unit.flags.erase("pod")
		var as_stasis_pod := relics._as(sim, &"stasis_pod")
		sim.heal(unit, roundi(relics.val(&"stasis_pod", "heal")), unit)
		sim.restore_source(as_stasis_pod)
		if unit.max_mana > 0:
			sim.add_mana(unit, int(unit.max_mana * relics.val(&"stasis_pod", "hp") / 100.0))
