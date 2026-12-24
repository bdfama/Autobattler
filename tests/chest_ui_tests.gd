extends RefCounted
## The boss chest on the reward screen and on the map. Part of tests/run_tests.gd.

var t ## The test run: check() and root.
var state: Node
var db: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")


func run() -> void:
	var save: Node = t.root.get_node("SaveManager")
	var decks: Dictionary = save.saved_decks.duplicate()
	save.saved_decks.clear()
	await _test_only_bosses()
	await _test_s_chest()
	await _test_old_save()
	await _test_map_card()
	save.saved_decks = decks


func _start(class_id: StringName = &"warrior") -> void:
	state.start_run(db.library.classes[class_id], 21)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()


## Wins a fight of `type` at the given pace and opens the reward screen.
func _win(type: MapNode.Type, turns: int, seconds: float) -> Control:
	state.current_node = 0
	state.map[0].type = type
	if state.map[0].encounter == null:
		for node: MapNode in state.map:
			if node.encounter != null:
				state.map[0].encounter = node.encounter
				break
	if turns > 0:
		state.note_pace(turns, seconds)
	state.finish_battle("player", PlayerHp.to_points(state.hp))
	var screen: Control = load("res://scenes/screens/reward.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _click(view: Control, at: Vector2 = Vector2(5, 5)) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = at
	view._gui_input(event)


func _text(node: Node, path: String) -> String:
	var found := node.find_child(path, true, false)
	if found == null:
		return ""
	return (found as Label).text if found is Label else (found.find_child("Text", true, false) as Label).text


func _test_only_bosses() -> void:
	for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE]:
		_start()
		var screen := await _win(type, 2, 30.0)
		t.check(screen.find_child("ChestView", true, false) == null and screen.find_child("RewardFrame", true, false) != null,
				"chest view: none after a normal or elite fight")
		screen.free()


func _test_s_chest() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		_start(class_id)
		var screen := await _win(MapNode.Type.BOSS, 2, 30.0)
		var view := screen.find_child("ChestView", true, false) as ChestView
		t.check(view != null and screen.find_child("RewardFrame", true, false) == null, "chest view: first, before the choices")
		if view == null:
			screen.free()
			continue
		var open := view.find_child("OpenChest", true, false) as Button
		t.check(view.state == ChestView.State.INTRO and not open.visible, "chest view: counts up first")
		_click(view)
		t.check(view.state == ChestView.State.CLOSED and open.visible and _text(view.find_child("Row_Turns", true, false), "Value") == "Turns 2"
				and _text(view.find_child("Row_Time", true, false), "Value") == "Time 0:30", "chest view: a click skips the count")
		_click(view, ChestView.CHEST_HIT.get_center())
		t.check(view.state == ChestView.State.OPENING, "chest view: a click on the chest opens it")
		_click(view)
		var take := view.find_child("TakeRewards", true, false) as Button
		t.check(view.state == ChestView.State.OPEN and take.visible, "chest view: a click skips the opening")
		t.check(_text(view, "Line_Relics") == "Choose 1 of 4 relics, all Rare or better" and _text(view, "Line_Cards") == "Choose 2 of 5 cards"
				and view.find_child("NextClass", true, false) == null, "chest view: the S contents, nothing above S")
		take.pressed.emit()
		await t.process_frame
		t.check(screen.find_child("ChestView", true, false) == null and screen.find_child("RewardFrame", true, false) != null,
				"chest view: then the choices")
		# The buff tile or totem and any popups come first; put them away.
		for child in screen.get_children():
			if child is CharmPicker or child is RecipePagePicker:
				child.free()
		state.tile_offer.clear()
		state.totem_offer.clear()
		screen._build()
		await t.process_frame
		await t.process_frame
		var relics := screen.find_children("Relic_*", "Control", true, false).filter(
				func(n: Node) -> bool: return n.find_child("Tile", true, false) != null)
		t.check(relics.size() == 4 and screen.find_children("Reward_*", "Control", true, false).size() == 5,
				"chest view: 4 relics and 5 cards for the %s" % class_id)
		t._check_on_screen(screen, "S chest choices, %s" % class_id)
		t.check(_text(screen, "RewardHeading") == "From your chest: choose 2", "chest view: the heading names the chest")
		screen._pick_card(screen._cards[0])
		await t.process_frame
		t.check(not screen._card_done and _text(screen, "RewardHeading") == "From your chest: choose 1 more", "chest view: two cards")
		screen.free()


func _test_old_save() -> void:
	_start()
	var screen := await _win(MapNode.Type.BOSS, 0, 0.0)
	var view := screen.find_child("ChestView", true, false) as ChestView
	view.skip()
	view.open()
	view.skip()
	t.check(view.find_child("Rows", true, false) == null and view.find_child("Line_Gold", true, false) == null
			and _text(view, "NextClass").begins_with("B would add: +20 gold"), "chest view: C without rows, B named")
	screen.free()


func _test_map_card() -> void:
	_start()
	state.current_node = 0
	state.map[0].type = MapNode.Type.FIGHT
	state.note_pace(3, 70.0)
	var boss: MapNode
	for node: MapNode in state.map:
		if node.type == MapNode.Type.BOSS:
			boss = node
			break
	var card := DestinationCard.new().setup(boss)
	t.root.add_child(card)
	card.set_big(true)
	await t.process_frame
	t.check(card.find_child("ChestHint", true, false) != null and _text(card, "ChestSoFar").ends_with(", 3 turns, 1:10")
			and not card.tooltip_text.contains("1 skill or card"), "chest view: the boss card says where you stand")
	card.free()
