class_name DuskMoves
extends MoveBook
## Dark and Light CARDs and ULTIMATEs of HeroMoves that need none of its fight state.


func _cast_night_kiss(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	sim.add_status(foe, BattleUnit.Status.POISON, int(made["data"].value("poison")))
	sim.add_status(foe, BattleUnit.Status.WEAK, int(made["data"].value("weak")))
	return [foe]


func _cast_wither(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _most(sim, BattleUnit.Status.POISON)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	var amount := _amount(made, "damage_power") * (2 if StatusRules.is_poisoned(foe) else 1)
	core._dual(sim, made, [foe] as Array[BattleUnit], amount, false)
	return [foe]


func _cast_gloomorchid(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := sim.chosen_foe()
	if foe == null:
		for other in _foes(sim):
			if foe == null or other.hp > foe.hp:
				foe = other
	if foe == null:
		return []
	_show(core, sim, made, [foe], 1.0)
	core._last(sim, made, &"kiss", 1.0, [], {"victim": foe, "taken": 0})
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_soul_drain(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	var team := _team(sim)
	if not team.is_empty() and not sim.finished:
		sim.heal(sim._ranked(team, Effect.Target.WEAKEST_ALLY), _amount(made, "damage_power"), made["unit"])
	return [foe]


func _cast_gravemind_unit(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := sim.chosen_foe()
	if foe == null:
		for other in _foes(sim):
			if not other.is_boss and (foe == null or other.attack > foe.attack):
				foe = other
	if foe == null:
		foe = _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	if foe.is_boss:
		core._dual(sim, made, [foe] as Array[BattleUnit], maxi(roundi(foe.attack * made["data"].value("boss")), 1), true)
		return [foe]
	var more := _amount(made, "more_power")
	core.take_over(sim, made, foe, 1.0)
	foe.attack += more
	core.step(sim, made, "takeover", [foe], [foe.cell])
	return [foe]


func _cast_backstab(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	sim.place_behind(made["unit"], foe)
	core._dual(sim, made, [foe] as Array[BattleUnit], _amount(made, "damage_power") * (2 if foe.hp >= foe.max_hp else 1), false)
	return [foe]


func _cast_nullwing(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]], 1.0)
	core._last(sim, made, &"twin", NEVER / 1000.0, [], {"dies_with": true})


func _cast_shield_up(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	sim.gain_block(made["unit"])


func _cast_shield_slam(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foe := _target(sim, made)
	if foe == null or unit.block <= 0:
		return []
	_show(core, sim, made, [foe])
	var used := unit.block
	unit.block = 0
	sim._emit("block", {"target": unit.id, "amount": -used, "block": 0})
	for i in used:
		core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_aegis_01(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim), 1.0)
	core._last(sim, made, &"bastion", NEVER / 1000.0)["hits"] = int(made["data"].value("hits"))


func _cast_lightburst(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for hero in _team(sim):
		sim.add_status(hero, BattleUnit.Status.STRENGTH, _amount(made, "strength_power"))


func _cast_sunbeam(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var friend := _friend(sim, made)
	var hit := _between(sim, made["unit"].cell, friend.cell)
	_show(core, sim, made, [friend] + hit)
	sim.heal(friend, _amount(made, "heal_power"), made["unit"])
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_pride(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var proud := _team(sim).filter(func(u: BattleUnit) -> bool: return u.hp >= u.max_hp and sim.can_act(u))
	_show(core, sim, made, proud)
	for hero: BattleUnit in proud:
		_attack_now(sim, hero, 1)


func _cast_solpetal(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim), 1.0)
	core._last(sim, made, &"dawn", 1.0)
