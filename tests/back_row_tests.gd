extends RefCounted
## Archers and mages (FightSetup.FAR) start at the back in every fight, on every field, in both rounds,
## reinforcements included. Part of tests/run_tests.gd.

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Back rows")
	var written: Array[String] = []
	var first: Array[String] = []
	var second: Array[String] = []
	var layouts: Array = BoardLayout.LAYOUTS.keys()
	var ids: Array = t.lib.encounters.keys()
	for i in ids.size():
		var encounter: EncounterData = t.lib.encounters[ids[i]]
		for slot in encounter.enemies:
			if slot.cell.y > FightSetup.last_row(slot.unit):
				written.append("%s: %s" % [ids[i], slot.unit.id])
		for j in layouts.size():
			var layout := BoardLayout.of(layouts[j])
			if _in_front(_sim(encounter, layout, j)):
				first.append("%s on %s" % [ids[i], layouts[j]])
			if (i + j) % 4 != 0: # Round 2 on a quarter of the fields per fight.
				continue
			var sim := _sim(t.lib.encounters[&"slimes"], layout, j)
			sim.use_next_round(encounter)
			sim.start()
			for unit in sim.living(BattleSim.Team.ENEMY):
				sim.lose_hp(unit, 1000000, "Test")
			sim.round_rules.settle(sim)
			if sim.round != 2 or _in_front(sim):
				second.append("%s on %s" % [ids[i], layouts[j]])
	t.check(written.is_empty(), "archers and mages are placed at the back: %s" % [written])
	t.check(first.is_empty(), "they start there in round 1: %s" % [first])
	t.check(second.is_empty(), "and in round 2: %s" % [second])


func _sim(encounter: EncounterData, layout: BoardLayout, seed_value: int) -> BattleSim:
	return BattleSim.new(t.lib.rules, 100000, 100000, [t._hero("mosswarden", Vector2i(3, 6))], encounter, 4,
		[] as Array[RelicData], seed_value, 2, null, {}, layout)


func _in_front(sim: BattleSim) -> bool:
	return sim.living(BattleSim.Team.ENEMY).any(func(u: BattleUnit) -> bool:
		return not sim.layout.has_cell(u.cell) or u.cell.y > FightSetup.last_row(u.data))
