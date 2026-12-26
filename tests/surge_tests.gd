extends RefCounted
## The element surges (ElementSurges). Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var was := HeroMoveData.enabled
	HeroMoveData.enabled = true
	test_fire()
	test_earth()
	test_water()
	test_light()
	test_dark()
	test_dark_needs_dark()
	test_lightning()
	test_gwyn()
	HeroMoveData.enabled = was


func fight(active := true) -> BattleSim:
	var hero := CardInstance.new(t.card("pyroclast"), 2)
	hero.items.append(CardInstance.new(t.card("fire_nova")))
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, [{"card": hero, "cell": Vector2i(3, 5)}],
		t.lib.encounters[&"imp_legion"], 3, [] as Array[RelicData], 5)
	for unit in sim.living(BattleSim.Team.ENEMY):
		t._clear_defenses(unit)
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		unit.attack = 0
	sim.surges.active = active
	sim.hold_skills = true
	sim.start()
	sim.take_events()
	return sim


## One tick of the running turn; its events.
func tick(sim: BattleSim) -> Array[Dictionary]:
	sim.end_turn()
	return sim.step()


func surged(events: Array[Dictionary], element: int) -> bool:
	return events.any(func(e: Dictionary) -> bool: return e["type"] == "surge" and e["element"] == element)


func test_fire() -> void:
	var sim := fight()
	var foes := sim.living(BattleSim.Team.ENEMY)
	foes[0].statuses[BattleUnit.Status.BURN] = 49
	t.check(not surged(tick(sim), CardData.Element.FIRE), "49 Burn is not enough")
	var near := sim.surges.closeness(CardData.Element.FIRE)
	t.check(near > 0.9 and near < 1.0, "closeness: %f" % near)
	foes[0].statuses[BattleUnit.Status.BURN] = 50
	var events := tick(sim)
	t.check(surged(events, CardData.Element.FIRE) and sim.surges.done(CardData.Element.FIRE), "Firestorm")
	t.check(foes[1].get_status(BattleUnit.Status.BURN) == 50 and foes[0].get_status(BattleUnit.Status.BURN) == 50,
		"the others get as much Burn")
	t.check(not surged(tick(sim), CardData.Element.FIRE) and foes[1].get_status(BattleUnit.Status.BURN) == 50,
		"once per fight")
	t.check(sim.surges.closeness(CardData.Element.FIRE) == 0.0, "no glow once done")


func test_earth() -> void:
	var sim := fight()
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	sim.units[0].statuses[BattleUnit.Status.THORNS] = 60
	var events := tick(sim)
	t.check(surged(events, CardData.Element.EARTH) and HIGH_HP - foe.hp >= 60, "Thorns hit every enemy: %d" % (HIGH_HP - foe.hp))


func test_water() -> void:
	var sim := fight()
	sim.units[0].block = 6
	t.check(surged(tick(sim), CardData.Element.WATER), "Deep Freeze")
	t.check(sim.living(BattleSim.Team.ENEMY).all(func(u: BattleUnit) -> bool: return u.stun_ticks > 0), "all Stunned")


func test_light() -> void:
	var sim := fight()
	var hero := sim.units[0]
	hero.stats["healing"] = 150
	t.check(surged(tick(sim), CardData.Element.LIGHT), "Sunrise")
	sim.lose_hp(hero, HIGH_HP * 10, "Test")
	t.check(hero.is_alive() and hero.hp == hero.max_hp, "the hero stays with full HP")
	sim.lose_hp(hero, HIGH_HP * 10, "Test")
	t.check(not hero.is_alive(), "only once")


func test_dark() -> void:
	var sim := fight()
	var hero := sim.units[0]
	var foes := sim.living(BattleSim.Team.ENEMY)
	sim.add_status(foes[0], BattleUnit.Status.POISON, 1)
	sim.lose_hp(foes[0], HIGH_HP * 10, "Test")
	t.check(not surged(tick(sim), CardData.Element.DARK), "one death is not enough")
	sim.add_status(foes[1], BattleUnit.Status.POISON, 1)
	sim.lose_hp(foes[1], HIGH_HP * 10, "Test")
	var events := tick(sim)
	t.check(surged(events, CardData.Element.DARK) and sim.is_holding(hero), "Soul Rush readies the SKILL")


func test_dark_needs_dark() -> void:
	var sim := fight()
	for foe in sim.living(BattleSim.Team.ENEMY).slice(0, 2):
		sim.lose_hp(foe, HIGH_HP * 10, "Burn")
	t.check(not surged(tick(sim), CardData.Element.DARK), "enemies that burned to death don't count for Dark")


func test_lightning() -> void:
	var sim := fight()
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	sim.counts.cards_this_turn = 6
	var events := tick(sim)
	t.check(surged(events, CardData.Element.LIGHTNING) and foe.hp < HIGH_HP, "Thunderhead strikes")
	t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "draw_request" and e["count"] == 2)
		and events.any(func(e: Dictionary) -> bool: return e["type"] == "energy_request" and e["amount"] == 2),
		"draws 2 and gives 2 energy")
	sim.counts.cards_this_turn = 8
	t.check(not surged(tick(sim), CardData.Element.LIGHTNING), "once per fight")


func test_gwyn() -> void:
	var sim := fight(false)
	sim.units[0].block = 6
	sim.counts.cards_this_turn = 6
	t.check(not tick(sim).any(func(e: Dictionary) -> bool: return e["type"] == "surge")
		and sim.surges.closeness(CardData.Element.WATER) == 0.0, "Gwyn's fights never surge")
