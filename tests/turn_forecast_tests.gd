extends RefCounted
## TurnForecast: what your side can lose in the turn being planned, and what the "died" event tells.
## Part of tests/run_tests.gd.

var t ## The test run: check(), lib, _sim(), _hero().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Turn forecast")
	_test_comes_true()
	_test_summons()
	_test_sources()
	_test_died()
	_test_plan_uses_defense()


## Without crits the forecast is what happens, and looking changes nothing (the twin never looks).
func _test_comes_true() -> void:
	for encounter: String in ["slimes", "goblin_warband", "golem_pair", "storm_pack", "moth_empress", "worldeater"]:
		var sim := _fight(encounter)
		var twin := _fight(encounter)
		for turn in 8:
			if sim.finished:
				break
			sim.take_events()
			twin.take_events()
			var forecast := TurnForecast.of(sim)
			var events := sim.run_turn()
			t.check(str(events) == str(twin.run_turn()), "%s turn %d: the forecast changes nothing" % [encounter, turn + 1])
			var lost := {}
			var died := {}
			for event: Dictionary in events:
				if event["type"] == "turn_end":
					break
				if event["type"] in ["damage", "lose_hp"]:
					lost[event["target"]] = int(lost.get(event["target"], 0)) + event["amount"]
				elif event["type"] == "died":
					died[event["unit"]] = true
			for id: String in forecast:
				var row: Dictionary = forecast[id]
				t.check(row["total"] == lost.get(id, 0) and row["falls"] == died.has(id), "%s turn %d %s: said %d %s, lost %d %s"
					% [encounter, turn + 1, id, row["total"], row["falls"], lost.get(id, 0), died.has(id)])


func _fight(encounter: String) -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 2), t._hero("aegis_01", Vector2i(2, 6), 2)], encounter, 7)
	sim.hold_skills = true
	sim.use_marks(1)
	sim.start()
	for unit in sim.units:
		unit.crit_chance = 0
	return sim


## A summoned unit that is hit sends a shorter event: the forecast still ends and puts everything back.
func _test_summons() -> void:
	var sim := _fight("goblin_warband")
	var spirit := SpiritEffect.new()
	spirit.elder = true # Every enemy attacks it.
	var made := spirit.summon(sim, 0, FightSources.source(&"spell", &"test", "Test", sim.commander), CardData.Element.EARTH)
	var before := made.hp
	var hit := false
	for turn in 3:
		if not made.is_alive() or sim.finished:
			break
		var hp := made.hp
		TurnForecast.of(sim)
		t.check(not sim.forecasting and sim.planning and made.hp == hp, "with a Spirit, turn %d: all is put back" % (turn + 1))
		sim.run_turn()
		hit = hit or made.hp < before
	t.check(hit, "the Spirit was hit")


func _test_sources() -> void:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 1)], "slimes")
	sim.start()
	var hero := sim.units[0]
	hero.hp = 1000
	hero.max_hp = 1000
	hero.statuses[BattleUnit.Status.BURN] = 2
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.mana = foe.max_mana
	var forecast := TurnForecast.of(sim)
	t.check(forecast.has("player") and forecast.has(hero.id), "David and the hero are in it")
	var kinds := {}
	var total := 0
	for source: Dictionary in forecast[hero.id]["sources"]:
		kinds[source["kind"]] = true
		total += source["damage"]
		t.check(source["hits"] > 0 and source["name"] != "" and (source["unit"] == "" or source["unit"].begins_with("enemy")),
			"a source is filled in: %s" % source)
	t.check(total == forecast[hero.id]["total"] and kinds.has(&"skill") and kinds.has(&"status"), "skill and Burn: %s" % [forecast[hero.id]])
	t.check(hero.hp == 1000 and hero.get_status(BattleUnit.Status.BURN) == 2 and sim.planning and not sim.forecasting,
		"everything is back")
	hero.block = 10
	var skills: Array = TurnForecast.of(sim)[hero.id]["sources"].filter(func(s: Dictionary) -> bool: return s["kind"] == &"skill")
	t.check(skills.is_empty(), "stopped skills don't count")
	sim.turn = sim.world_end_start()
	sim.commander.hp = 1
	var late: Dictionary = TurnForecast.of(sim)["player"]
	t.check(late["sources"].any(func(s: Dictionary) -> bool: return s["kind"] == &"world_end") or late["falls"], "World End: %s" % late)


func _test_died() -> void:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 1)], "slimes")
	sim.start()
	var hero := sim.units[0]
	hero.hp = 1
	sim.commander.hp = 1
	sim.take_events()
	sim.lose_hp(hero, 9, "Burn")
	sim.lose_hp(sim.commander, 4, "Trap")
	var died := sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "died")
	t.check(died.size() == 2 and died[0]["cause"] == "Burn" and died[0]["amount"] == 9 and died[0].has("by")
		and died[1]["cause"] == "Trap" and died[1]["amount"] == 4, "died says by, cause and amount: %s" % [died])


func _test_plan_uses_defense() -> void:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 1)], "slimes")
	var hero := sim.units[0]
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	hero.kit = true
	hero.skill_armor = 0
	var bare := EnemyPlans.hit(sim, foe, hero, 100.0, true)
	hero.skill_armor = 50
	t.check(EnemyPlans.hit(sim, foe, hero, 100.0, true) <= bare / 2 + 1, "an announced attack counts DEFENSE")
