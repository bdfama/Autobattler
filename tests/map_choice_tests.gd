extends RefCounted
## The choices announced on the world screen: the fight cards and the countdown.
## Part of tests/run_tests.gd. Compares with RunState.choices_ahead, so map rules may change.

var t ## The test run: check() and lib.
var state: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	await t.process_frame
	var kit: GDScript = load("res://scripts/ui/choice_kit.gd") # Late: it needs the autoloads.
	t.check(kit.text({"id": &"reward", "count": 2}) == "2 skills or cards", "reward text")
	for seed_value in [5, 11, 23]:
		state.start_run(t.lib.classes[&"warrior"], seed_value)
		while not state.next_pick().is_empty():
			state.take_pick(0)
		state.pending_level_ups.clear()
		await _check_screen(kit)


func _check_screen(kit: GDScript) -> void:
	var screen: Control = load("res://scenes/screens/map.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	for index in state.map.size():
		var card: Control = screen.get_node("Card_%d" % index)
		var list: Array = state.choices_ahead(index if state.available_nodes().has(index) else -1).get(index, [])
		var boss: bool = state.map[index].type == MapNode.Type.BOSS
		for choice: Dictionary in list:
			if boss and choice["id"] in [&"relic", &"reward"]:
				continue
			t.check(card.find_child("Choice_%s" % choice["id"], true, false) != null, "card %d says %s" % [index, choice["id"]])
		t.check((card.find_child("ChestHint", true, false) != null) == boss, "only the boss card has the chest")
		t.check(card.tooltip_text.contains("You choose: ") == not list.is_empty(), "tooltip line of card %d" % index)
	var countdown: Control = screen.get_node("HeroCountdown")
	var places: int = state.places_to_hero_pick()
	t.check(countdown.visible == (places > 0), "countdown shows while a pick is coming")
	if places > 0:
		var words: Label = countdown.find_child("Value", true, false)
		t.check(words.text == ChoiceKit.slot_words() + " after the boss", "countdown text: %s" % words.text)
	screen.free()
