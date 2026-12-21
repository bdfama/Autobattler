extends SceneTree
## Headless tests. Run from the project folder:
##   godot --headless --path . -s tests/run_tests.gd
## Exit code 0 = all passed.

var _failures: int = 0
var _checks: int = 0
var lib := ContentLibrary.new()


func _initialize() -> void:
	lib.load_all()
	_test_content_loads()
	_test_card_descriptions()
	_test_damage_and_block()
	_test_statuses()
	_test_sim_is_deterministic()
	_test_sim_finishes()
	_test_balance_report()
	print("\n%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + what)


func _hero() -> HeroData:
	return lib.heroes[&"wanderer"]


func _deck_of(hero: HeroData) -> Array[CardInstance]:
	var deck: Array[CardInstance] = []
	for card in hero.starting_deck:
		deck.append(CardInstance.new(card))
	return deck


func _enemies_of(encounter_id: StringName) -> Array[EnemyData]:
	return (lib.encounters[encounter_id] as EncounterData).enemies


func _test_content_loads() -> void:
	check(lib.cards.size() >= 10, "at least 10 cards load")
	check(lib.heroes.has(&"wanderer"), "hero wanderer exists")
	for card: CardData in lib.cards.values():
		check(not card.effects.is_empty(), "card %s has effects" % card.id)
		for effect in card.effects:
			check(effect != null, "card %s has no empty effect slots" % card.id)
	for enemy: EnemyData in lib.enemies.values():
		check(not enemy.actions.is_empty(), "enemy %s has actions" % enemy.id)
	for kind in EncounterData.Kind.values():
		var found := false
		for e: EncounterData in lib.encounters.values():
			found = found or e.kind == kind
		check(found, "an encounter of kind %s exists" % EncounterData.Kind.keys()[kind])


func _test_card_descriptions() -> void:
	var strike: CardData = lib.cards[&"strike"]
	check(strike.build_description(0) == "Deal 6 damage.", "strike text: " + strike.build_description(0))
	check(strike.build_description(1) == "Deal 9 damage.", "upgraded strike text: " + strike.build_description(1))
	var wildfire: CardData = lib.cards[&"wildfire"]
	check(wildfire.build_description(0).contains("to all enemies"), "wildfire mentions all enemies")


func _test_damage_and_block() -> void:
	var sim := CombatSim.new(_hero(), 70, _deck_of(_hero()), _enemies_of(&"goblin"), 1)
	var goblin := sim.enemies[0]
	sim.gain_block(goblin, 4)
	sim.deal_damage(sim.hero, goblin, 6)
	check(goblin.block == 0, "block is used up")
	check(goblin.hp == goblin.max_hp - 2, "damage after block: %d" % goblin.hp)
	sim.add_status(sim.hero, Combatant.Status.STRENGTH, 2)
	sim.deal_damage(sim.hero, goblin, 6)
	check(goblin.hp == goblin.max_hp - 10, "strength adds damage: %d" % goblin.hp)


func _test_statuses() -> void:
	var sim := CombatSim.new(_hero(), 70, _deck_of(_hero()), _enemies_of(&"goblin"), 1)
	var goblin := sim.enemies[0]
	sim.add_status(goblin, Combatant.Status.BURN, 3)
	sim._tick_statuses(goblin)
	check(goblin.hp == goblin.max_hp - 3, "burn deals stacks as damage")
	check(goblin.get_status(Combatant.Status.BURN) == 2, "burn loses one stack")


func _test_sim_is_deterministic() -> void:
	var a := CombatSim.new(_hero(), 70, _deck_of(_hero()), _enemies_of(&"slimes"), 42).run()
	var b := CombatSim.new(_hero(), 70, _deck_of(_hero()), _enemies_of(&"slimes"), 42).run()
	check(JSON.stringify(a) == JSON.stringify(b), "same seed gives the same fight")


func _test_sim_finishes() -> void:
	for id: StringName in lib.encounters:
		var events := CombatSim.new(_hero(), 70, _deck_of(_hero()), _enemies_of(id), 7).run()
		check(events.back()["type"] == "combat_end", "fight %s ends with combat_end" % id)


## Not a pass/fail test: prints win rates of the starting deck per encounter.
func _test_balance_report() -> void:
	print("\nStarting deck win rate (100 seeds, full HP):")
	for id: StringName in lib.encounters:
		var wins := 0
		var hp_left := 0
		for s in 100:
			var end: Dictionary = CombatSim.new(_hero(), 70, _deck_of(_hero()), _enemies_of(id), s).run().back()
			if end["winner"] == "hero":
				wins += 1
				hp_left += int(end["hero_hp"])
		print("  %-16s %3d%%  avg HP left %d" % [id, wins, hp_left / maxi(wins, 1)])
