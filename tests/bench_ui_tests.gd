extends RefCounted
## The bench places and Shield on screen. Part of tests/run_tests.gd ("bench ui").

var t ## The test run.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	var state: Node = t.root.get_node("RunState")
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	var places: Node = screen.find_child("BenchPlaces", true, false)
	var benched: CardInstance = state.bench()[0]
	t.check(places.visible and places.get_child_count() == state.rules.bench_places, "a place per bench seat")
	t.check(places.get_node("Place0").find_child("Title", true, false).text.begins_with(benched.base_name())
		and places.get_node("Place1").find_child("Title", true, false).text == "Bench 2: empty", "who sits there")
	screen._start_fight()
	t.check(not places.visible and screen.sim.bench_rules != null and not screen.sim.bench_rules.totals.is_empty(),
		"the fight gets the bench")
	t.check(screen._hint.text.begins_with("The bench is locked"), "and says it is locked")
	var unit: BattleUnit = screen.sim.units[0]
	ShieldRules.give(screen.sim, unit, 20)
	ShieldRules.give(screen.sim, screen.sim.commander, 30)
	screen._play._apply_events(screen.sim.take_events())
	t.check(screen._tokens[unit.id].shield_shown() == unit.shield and unit.shield > 0, "Shield on a hero")
	t.check(screen._you_bar.find_children("*", "Panel", true, false).size() > 0, "Shield on David")
	screen.free()
	state.deck.clear()
