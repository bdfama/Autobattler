extends RefCounted
## Strong and weak on the screens: one stat block, the world's element, weak tags and marks.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	var blocks: GDScript = load("res://scripts/ui/hero_stat_block.gd") # Not by name: UI needs the autoloads first.
	var matchup: GDScript = load("res://scripts/ui/matchup.gd")
	state.start_run(t.lib.classes[&"warrior"], 1)
	var stats := {&"hp": 30, &"attack": 5, &"magic": 4, &"defense": 3, &"crit": 10, &"attacks": 2}
	var names: Array = blocks.rows(stats).map(func(row: Array) -> String: return row[0])
	t.check(names == ["HP", "ATTACK", "MAGIC", "DEF", "CRIT", "APT"], "the six stats in order: %s" % [names])

	var encounters: Array = state.map.map(func(n: MapNode) -> EncounterData: return n.encounter)
	var found: Dictionary = matchup.world_elements(encounters)
	t.check(not found["elements"].is_empty() and found["count"] <= found["total"], "the world has a main element")

	var map: Control = load("res://scripts/screens/map_screen.gd").new()
	t.root.add_child(map)
	t.check(map.find_child("WorldElement", true, false) != null, "the map says it")
	map.free()

	var sim := BattleSim.new(state.rules, 1, 1, [], encounters[0], 1, [], 0)
	for unit in sim.units:
		var weak: Array = matchup.weak_to(sim, unit)
		t.check(weak.all(func(e: int) -> bool: return BattleSim.element_factor(state.rules, e, unit.element) > 1.0),
			"%s: weak to what hits it harder" % unit.display_name)

	var token := UnitToken.new().setup("Foe", CardData.Element.FIRE, null, 1, true)
	token.set_weak_to([CardData.Element.WATER])
	token.set_matchup(1)
	t.check(token.find_child("WeakTag", true, false) != null and token.find_child("Matchup", true, false).visible, "tag and arrow")
	token.set_matchup(0)
	t.check(not token.find_child("Matchup", true, false).visible, "the arrow goes")
	token.free()
