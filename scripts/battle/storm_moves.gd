class_name StormMoves
extends MoveBook
## Lightning CARDs and ULTIMATEs of HeroMoves that need none of its fight state.


func _cast_chain_arc(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var hit: Array[BattleUnit] = []
	var next := _target(sim, made)
	while next != null and hit.size() < int(made["data"].value("targets")):
		hit.append(next)
		var rest := _foes(sim).filter(func(u: BattleUnit) -> bool: return not hit.has(u))
		next = null if rest.is_empty() else sim._closest_to(_typed(rest), Vector2(hit[-1].cell))
	_show(core, sim, made, hit)
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_overcharge(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var unit: BattleUnit = made["unit"]
	_show(core, sim, made, [unit])
	sim.add_mod(unit, "move:overcharge", {"speed": made["data"].value("attacks")}, 1.0)
	unit.flags["overcharged"] = sim.tick + sim.turn_ticks_left()


func _cast_stormpiercer(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foes := _foes(sim)
	if foes.is_empty():
		return foes
	core._last(sim, made, &"eye", 1.0)
	return (core._sets[2] as FusionMech)._eye_of_the_storm(core, sim, made)


func _cast_thunderclap(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foe := _target(sim, made)
	if foe == null:
		return []
	core.move_near(sim, unit, Vector2(foe.cell) + Vector2(0, 1))
	var near := _near(sim, unit.cell, 1)
	if not near.has(foe):
		near.append(foe)
	_show(core, sim, made, near)
	core._hit(sim, made, near, "damage_power")
	for other in near:
		if other.is_alive() and not sim.finished:
			sim.add_status(other, BattleUnit.Status.SHOCK, 1)
	if unit.is_alive():
		sim.add_status(unit, BattleUnit.Status.STRENGTH, near.size() * int(made["data"].value("strength")))
	return near


func _cast_power_line(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	var friend := _friend(sim, made, true)
	if friend == null:
		return
	_show(core, sim, made, [friend])
	var points: int = made["unit"].strength_total()
	if points > 0:
		sim.add_mod(friend, "move:power_line", {"strength": float(points)}, 1.0)


func _cast_titan_relay(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var unit: BattleUnit = made["unit"]
	var foes := _foes(sim)
	if foes.is_empty():
		return foes
	var reach := 1 + maxi(unit.strength_total(), 0) / maxi(int(made["data"].value("step")), 1)
	var crater := foes[0].cell
	var most := -1
	for foe in foes:
		var count := _near(sim, foe.cell, reach).size()
		if count > most:
			most = count
			crater = foe.cell
	if sim.chosen_foe() != null:
		crater = sim.chosen_foe().cell
	var hit := _near(sim, crater, reach)
	core._announce(sim, made, hit, [crater], 0.0)
	core.move_near(sim, unit, Vector2(crater))
	unit.target = null
	core.step(sim, made, "land", hit, [crater])
	core._hit(sim, made, hit, "damage_power")
	return hit


func _cast_flash_step(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var foe := _target(sim, made)
	if foe == null:
		return []
	_show(core, sim, made, [foe])
	core.move_near(sim, made["unit"], Vector2(foe.cell) + Vector2(0, 1))
	made["unit"].target = foe
	core._hit(sim, made, [foe] as Array[BattleUnit], "damage_power")
	return [foe]


func _cast_spark_loop(core: FusionRules, sim: BattleSim, made: Dictionary) -> void:
	_show(core, sim, made, [made["unit"]])
	sim.request_draw(int(made["data"].value("cards")))


func _cast_voltstrider(core: FusionRules, sim: BattleSim, made: Dictionary) -> Array[BattleUnit]:
	var hit: Array[BattleUnit] = []
	var next := _target(sim, made)
	_show(core, sim, made, [] if next == null else [next])
	for i in clampi(sim.cards_played, 1, int(made["data"].value("most"))):
		if next == null or sim.finished:
			break
		core.step(sim, made, "blink", [next], [next.cell, next.cell])
		core._hit(sim, made, [next] as Array[BattleUnit], "damage_power")
		if not hit.has(next):
			hit.append(next)
		var foes := _foes(sim)
		next = null if foes.is_empty() else foes[(foes.find(next) + 1) % foes.size()]
	return hit
