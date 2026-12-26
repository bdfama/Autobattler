class_name FireMoves
extends MoveBook
## Fire CARDs and ULTIMATEs of HeroMoves that need none of its fight state.


func _cast_heatwave(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _near(sim, front.cell, 1).filter(func(u: BattleUnit) -> bool: return u.cell.y <= front.cell.y)
	_show(core, sim, made, hit)
	for foe: BattleUnit in hit:
		sim.add_status(foe, BattleUnit.Status.BURN, _amount(made, "burn_power"))
	return _typed(hit)


func _cast_stoke(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var foe := _most(sim, BattleUnit.Status.BURN)
	if foe == null:
		return
	_show(core, sim, made, [foe])
	if foe.get_status(BattleUnit.Status.BURN) > 0:
		StatusRules.double_burn(sim, foe, foe.get_status(BattleUnit.Status.BURN))


func _cast_pyroclast(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var turns: float = made["data"].value("turns")
	_show(core, sim, made, [made["unit"]], turns)
	core._last(sim, made, &"siege", turns, [], {"dies_with": true})


func _cast_burning_charge(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var front := _target(sim, made)
	if front == null:
		return []
	var hit := _line(sim, front.cell, true)
	_show(core, sim, made, hit)
	core.move_near(sim, unit, Vector2(front.cell) + Vector2(0, 1))
	core._hit(sim, made, hit, "damage_power")
	sim.add_mod(unit, "move:burning_charge", {"speed": 1.0}, 1.0)
	return hit


func _cast_raise_the_banner(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for hero in _team(sim):
		sim.add_mod(hero, "move:raise_the_banner", {"speed": made["data"].value("attacks")}, 1.0)


func _cast_wildspark(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var all: Array[BattleUnit] = []
	var last := -1
	for run in int(made["data"].value("runs")):
		var foes := _foes(sim)
		if foes.is_empty() or sim.finished or not unit.is_alive():
			break
		var column := core._fullest_line(sim, foes, unit, false, last)
		last = column
		var line := _line(sim, Vector2i(column, 0), false)
		if run == 0:
			_show(core, sim, made, line)
		else:
			core.step(sim, made, "run", line, line.map(func(u: BattleUnit) -> Vector2i: return u.cell))
		core._hit(sim, made, line, "damage_power")
		all.append_array(line)
		if unit.is_alive() and not sim.finished:
			core.move_near(sim, unit, Vector2(column, BattleSim.PLAYER_FIRST_ROW))
			unit.target = null
		if line.all(func(u: BattleUnit) -> bool: return u.is_alive()):
			break
	return all


func _cast_overdrive(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	_pay_hp(sim, unit, made["data"].value("cost"), "Redline")
	_attack_now(sim, unit, maxi(int(unit.hits_per_turn()), 1), foe)
	return [foe]


func _cast_blood_fuel(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	unit.flags["fueled"] = sim.turn
	_show(core, sim, made, [unit])
	_pay_hp(sim, unit, made["data"].value("cost"), "Blood Fuel")
	sim.request_energy(int(made["data"].value("energy")))


func _cast_hellcoil(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var turns: float = made["data"].value("turns")
	_show(core, sim, made, [unit], turns)
	core._last(sim, made, &"overheat", turns, [],
		{"haste": made["data"].value("haste"), "kills": unit.stats["kills"], "dies_with": true, "undying": true})


func _cast_ember_seed(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	sim.add_status(foe, BattleUnit.Status.BURN, _amount(made, "burn_power"))
	return [foe]


func _cast_wildfire(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _most(sim, BattleUnit.Status.BURN)
	if foe == null:
		return []
	var near := _near(sim, foe.cell, 1)
	var burn := foe.get_status(BattleUnit.Status.BURN)
	_show(core, sim, made, near)
	core._hit(sim, made, near, "damage_power")
	for other in near:
		if other != foe and burn > 0 and other.is_alive() and not sim.finished:
			sim.add_status(other, BattleUnit.Status.BURN, burn)
	return near


func _cast_emberroot(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return core._wildfire_seed(sim, made)
