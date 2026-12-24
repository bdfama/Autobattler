extends RefCounted
## The choices announced on the Destination screen: minimap tags, card strips, countdown.
## Part of tests/run_tests.gd. Compares with RunState.choices_ahead, so map rules may change.

var t ## The test run: check() and lib.
var state: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	await t.process_frame
	var kit: GDScript = load("res://scripts/ui/choice_kit.gd") # Late: it needs the autoloads.
	t.check(kit.tag([{"id": &"relic"}]) == "", "no tag without a headline choice")
	t.check(kit.tag([{"id": &"hero"}, {"id": &"recruit"}]) == "2 heroes", "two heroes")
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
	var minimap: Control = screen.get_node("Minimap")
	for index: int in state.available_nodes():
		minimap.select(index)
		var chosen: Dictionary = state.choices_ahead(index)
		var general: Dictionary = state.choices_ahead()
		var onward: Dictionary = minimap.ahead_of([index] as Array[int])
		for other: int in minimap.shown():
			var list: Array = (chosen if onward.has(other) else general).get(other, [])
			var tag: Node = minimap.find_child("Tag_%d" % other, true, false)
			var want: String = kit.tag(list)
			t.check((tag == null) == (want == ""), "tag follows the data at stop %d" % other)
			if tag != null and want != "":
				t.check(tag.get_child(0).text == want, "tag text at stop %d" % other)
				t.check(tag.position.x + tag.get_combined_minimum_size().x <= minimap._positions[other].x + 128.0 - 18.0
						and (state.map[other].type != MapNode.Type.BOSS
						or tag.position.x + tag.get_combined_minimum_size().x <= minimap._positions[other].x + 44.0), "tag stays in view")
				t.check(tag.get_combined_minimum_size().x <= 92.0, "tag fits between floors: %s" % want)
			var button: Button = minimap.find_child("Node_%d" % other, true, false)
			t.check(button.tooltip_text.contains("You choose: ") == not list.is_empty(), "tooltip line at stop %d" % other)
	for index: int in state.available_nodes():
		var card: Node = screen.find_child("Card_%d" % index, true, false)
		var list: Array = state.choices_ahead(index).get(index, [])
		for big: bool in [true, false]:
			card.set_big(big, true)
			var wanted: Array = list if big else kit.headlines(list)
			var strip: Control = card.find_child("Choices", true, false)
			t.check((strip == null) == wanted.is_empty(), "strip only with choices")
			if strip == null:
				continue
			for choice: Dictionary in wanted:
				t.check(strip.find_child("Choice_%s" % choice["id"], true, false) != null,
						"strip shows %s" % choice["id"])
			t.check(strip.size.y <= 96.0, "strip is at most 3 lines and a heading")
	var countdown: Control = screen.get_node("HeroCountdown")
	var places: int = state.places_to_hero_pick()
	t.check(countdown.visible == (places > 0), "countdown shows while a pick is coming")
	if places > 1:
		var words: Label = countdown.find_child("Value", true, false)
		t.check(words.text == "New slot + hero in %d places" % places, "countdown text")
	screen.free()
