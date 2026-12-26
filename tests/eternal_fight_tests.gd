extends RefCounted
## Composed Eternal fights in the sim: several Elites, an Elite beside a boss, no company.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	print("Eternal fights")
	_test_elites()
	_test_reinforcements()
	_test_boss()
	_test_rounds()


## A plain unit; `hp` tells the types apart.
func _unit(unit_name: String, hp: int) -> UnitData:
	var data := UnitData.new()
	data.id = StringName(unit_name)
	data.display_name = unit_name
	data.max_hp = hp
	data.attack = 1
	return data


func _slot(data: UnitData, column: int, elite: bool = false) -> EncounterSlot:
	var slot := EncounterSlot.new()
	slot.unit = data
	slot.level = 3
	slot.elite = elite
	slot.cell = Vector2i(column, 1)
	return slot


func _encounter(kind: EncounterData.Kind, slots: Array, with_mobs: bool = false) -> EncounterData:
	var made := EncounterData.new()
	made.kind = kind
	made.enemies.assign(slots)
	made.parts.assign([EncounterData.new()])
	made.with_mobs = with_mobs
	return made


func _sim(encounter: EncounterData) -> BattleSim:
	return BattleSim.new(t.lib.rules, 100000, 100000, [], encounter, 1, [] as Array[RelicData], 7, 4)


func _enemies(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


func _test_elites() -> void:
	var mob := _unit("mob", 90)
	var sim := _sim(_encounter(EncounterData.Kind.ELITE,
			[_slot(_unit("one", 50), 1, true), _slot(_unit("two", 40), 5, true), _slot(mob, 3)], true))
	var units := _enemies(sim)
	t.check(units[0].is_elite and units[1].is_elite and not units[2].is_elite and not units[2].is_boss,
			"eternal_fight: every elite slot is an Elite")
	t.check(sim.wisp_cards._is_big(sim, units[0]) and sim.wisp_cards._is_big(sim, units[1])
			and not sim.wisp_cards._is_big(sim, units[2]), "eternal_fight: no charm on an Elite, a tough mob is a mob")
	var paid: Array[int] = []
	for unit in [units[1], units[2]]:
		var before := sim.gold_rules.earned()
		var killer := BattleUnit.new()
		killer.id = "hero_0"
		killer.level = 1
		killer.data = _unit("bounty", 10)
		killer.data.hero_class = HeroClassData.new()
		killer.data.hero_class.kill_gold = 2
		sim.gold_rules.on_died(unit, killer)
		paid.append(sim.gold_rules.earned() - before)
	t.check(paid == [2 * t.lib.rules.gold_boss_factor, 2], "eternal_fight: the second Elite pays Elite bounty %s" % [paid])


func _test_reinforcements() -> void:
	var slots := [_slot(_unit("one", 50), 1, true), _slot(_unit("two", 40), 5, true)]
	t.check(_enemies(_sim(_encounter(EncounterData.Kind.ELITE, slots))).size() == 2,
			"eternal_fight: Elites without mobs stand alone")
	var mob := _unit("mob", 30)
	var units := _enemies(_sim(_encounter(EncounterData.Kind.ELITE, slots + [_slot(mob, 3)], true)))
	t.check(units.size() > 3 and units.slice(3).all(func(u: BattleUnit) -> bool: return u.data == mob and not u.is_elite),
			"eternal_fight: only mobs come as reinforcements")
	t.check(_enemies(_sim(_encounter(EncounterData.Kind.NORMAL, [_slot(mob, 3)]))).size() > 1,
			"eternal_fight: a mob fight still fills up")


func _boss_encounter() -> EncounterData:
	var made := _encounter(EncounterData.Kind.BOSS,
			[_slot(_unit("boss", 60), 3), _slot(_unit("former", 500), 1, true)])
	for encounter: EncounterData in t.lib.encounters.values():
		if encounter.rule != null:
			made.rule = encounter.rule
			break
	return made


func _test_boss() -> void:
	var encounter := _boss_encounter()
	var sim := _sim(encounter)
	var units := _enemies(sim)
	t.check(units.size() == 2 and units[0].is_boss and not units[0].is_elite and not units[1].is_boss
			and units[1].is_elite and sim.leader == units[0], "eternal_fight: only the first enemy is the boss")
	encounter.rule = null
	units = _enemies(_sim(encounter))
	t.check(units[1].is_boss and not units[0].is_boss, "eternal_fight: without a rule the toughest is the boss")


func _test_rounds() -> void:
	var sim := _sim(_encounter(EncounterData.Kind.NORMAL, [_slot(_unit("mob", 30), 3)]))
	sim.use_next_round(_boss_encounter())
	sim.start()
	for unit in _enemies(sim):
		sim.lose_hp(unit, 1000000, "Test")
	for i in 1000:
		if sim.round == 2 or sim.finished:
			break
		if sim.planning:
			sim.end_turn()
		sim.step()
	var units := _enemies(sim)
	t.check(sim.round == 2 and units.size() == 2 and units[0].is_boss and units[1].is_elite
			and not units[1].is_boss and sim.leader == units[0], "eternal_fight: round 2 marks boss and Elite")
