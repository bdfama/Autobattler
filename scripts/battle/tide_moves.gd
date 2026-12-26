class_name TideMoves
extends MoveBook
## Water and Earth CARDs and ULTIMATEs of HeroMoves that need none of its fight state.


func _cast_shatter(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._dual(sim, made, [foe] as Array[BattleUnit], _amount(made, "damage_power") * (2 if has_debuff(foe) else 1), made["magic"])
	return [foe]


func _cast_cryo_frame(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foes := _foes(sim)
	_show(core, sim, made, foes, 1.0)
	core._last(sim, made, &"zero", 1.0, [], {"ice": {}})
	for foe in foes:
		foe.stun_immune_ticks = 0
		# Bosses halve a stun, but the ice holds them the whole turn too.
		sim.stun(foe, sim.turn_ticks() * (2 if foe.is_boss else 1))
	core._hit(sim, made, foes, "damage_power")
	return foes


func _cast_downpour(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _line(sim, front.cell, false)
	_show(core, sim, made, hit)
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_raincaller(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _foes(sim), 1.0)
	core._last(sim, made, &"monsoon", NEVER / 1000.0, [], {"more": 0})


func _cast_repair_bloom(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var friend := _friend(sim, made)
	_show(core, sim, made, [friend])
	sim.heal(friend, _amount(made, "heal_power"), made["unit"])
	sim.add_status(friend, BattleUnit.Status.REGEN, int(made["data"].value("regen")))


func _cast_harvest(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for unit: BattleUnit in _team(sim) + [sim.commander]:
		var regen := unit.get_status(BattleUnit.Status.REGEN)
		if regen > 0:
			sim.heal(unit, regen * BattleUnit.REGEN_POWER, made["unit"])


func _cast_bloom_engine(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var over := 0
	_show(core, sim, made, _team(sim))
	for hero in HealRules.with_you(sim, _team(sim)):
		over += sim.heal(hero, _amount(made, "heal_power"), made["unit"])
	var foes := _foes(sim)
	if over > 0 and not foes.is_empty():
		core.step(sim, made, "swarm", foes, foes.map(func(u: BattleUnit) -> Vector2i: return u.cell))
		core._dual(sim, made, foes, maxi(roundi(float(over) / foes.size()), 1), true)


func _cast_briar_shot(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _shoot_row(core, sim, made)


func _shoot_row(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _line(sim, front.cell, true)
	core._announce(sim, made, hit, _cells_of_row(sim, front.cell.y), 0.0)
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_root_snare(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	foe.flags["snared"] = {"unit": made["unit"], "until": sim.tick + sim.turn_ticks_left()}
	_stun(sim, foe)
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_briarwyn(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var hit := _shoot_row(core, sim, made)
	if not hit.is_empty():
		core._last(sim, made, &"thorns", NEVER / 1000.0, _cells_of_row(sim, hit[0].cell.y))
	return hit


func _cast_thorn_burst(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var near := _near(sim, unit.cell, int(made["data"].value("reach")))
	var amount := roundi(HeroRules.thorns(unit) * BattleUnit.THORNS_POWER * made["data"].value("times"))
	_show(core, sim, made, near)
	if amount > 0:
		core._dual(sim, made, near, amount, false)
	return near
