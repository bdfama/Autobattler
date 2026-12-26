class_name SkillMoves
extends MoveBook
## SKILLs of items and the new SKILLs of HeroMoves that need none of its fight state.


func _cast_fire_nova(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foes := _foes(sim)
	_show(core, sim, made, foes)
	core._hit(sim, made, foes, "damage_power")
	for foe in foes:
		if foe.is_alive() and not sim.finished:
			sim.add_status(foe, BattleUnit.Status.BURN, int(made["data"].value("burn")))
	return foes


func _cast_frost_shard(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _bolt(core, sim, made, BattleUnit.Status.SILENCE, 1)


func _cast_holy_ray(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _bolt(core, sim, made, BattleUnit.Status.BLIND, 1)


func _cast_shadow_bolt(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	return _bolt(core, sim, made, BattleUnit.Status.POISON, int(made["data"].value("poison")))


func _bolt(core: FusionRules, sim: BattleSim, made: Dictionary, status: BattleUnit.Status, stacks: int) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	if foe.is_alive() and not sim.finished:
		sim.add_status(foe, status, stacks)
	return [foe]


func _cast_whirlwind(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var near := _near(sim, unit.cell, 1)
	if near.is_empty() and _target(sim, made) != null:
		near.append(_target(sim, made))
	_show(core, sim, made, near)
	core.line_cast = made
	for i in int(made["data"].value("times")):
		for foe in near:
			if foe.is_alive() and unit.is_alive() and not sim.finished:
				sim._attack(unit, foe)
	core.line_cast = {}
	return near


func _cast_smoke_bomb(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	_show(core, sim, made, [unit])
	unit.flags["smoke"] = sim.tick + sim.turn_ticks_left()


func _cast_comet(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := sim.chosen_foe()
	var reach := int(made["data"].value("reach"))
	if foe == null:
		var most := 0
		for other in _foes(sim):
			if _near(sim, other.cell, reach).size() > most:
				most = _near(sim, other.cell, reach).size()
				foe = other
	if foe == null:
		return []
	var hit := _near(sim, foe.cell, reach)
	core._announce(sim, made, hit, [foe.cell], 0.0)
	core._dual(sim, made, hit, _amount(made, "damage_power") + _amount(made, "more_power") * sim.counts.other_cards(sim, made["unit"]), true)
	return hit


func _cast_mana_surge(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	sim.request_energy(1)
	sim.request_draw(1)


func _cast_shield_toss(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	var team := _team(sim)
	if not team.is_empty() and not sim.finished:
		sim.gain_block(sim._ranked(team, Effect.Target.WEAKEST_ALLY))
	return [foe]


func _cast_bear_trap(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	_stun(sim, foe)
	foe.flags["trapped"] = true
	return [foe]


func _cast_take_aim(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	made["unit"].flags["aimed"] = made["data"].value("times")


func _cast_sanctuary(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	var near := _team(sim).filter(func(u: BattleUnit) -> bool:
		return BattleSim.cells_apart(u.cell, unit.cell) <= int(made["data"].value("reach")))
	_show(core, sim, made, near)
	for hero: BattleUnit in near:
		sim.heal(hero, _amount(made, "heal_power"), unit)
		sim.add_status(hero, BattleUnit.Status.REGEN, int(made["data"].value("regen")))


func _cast_purify(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, _team(sim))
	for hero in _team(sim):
		var gone := int(hero.stun_ticks > 0)
		for status: BattleUnit.Status in BattleSim.DEBUFF_STATUSES:
			gone += int(status != BattleUnit.Status.POISON and hero.get_status(status) > 0)
		sim.cleanse(hero)
		if gone > 0:
			sim.heal(hero, _amount(made, "heal_power") * gone, made["unit"])


func _cast_blessing(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var friend := _friend(sim, made)
	_show(core, sim, made, [friend])
	friend.flags["blessed"] = true
