extends RefCounted
## The fight rating and locked finds on the reward screen. Part of tests/run_tests.gd.

var t ## The test run: check() and root.
var state: Node
var db: Node
var save: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")
	save = t.root.get_node("SaveManager")


func run() -> void:
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var locks: bool = save.ignore_locks
	var unlocked: PackedStringArray = save.unlocked_cards.duplicate()
	var decks: Dictionary = save.saved_decks.duplicate()
	var chance: Array[float] = db.rules.rating_locked_chance.duplicate()
	save.ignore_locks = false
	save.saved_decks.clear()
	db.rules.rating_locked_chance = [1.0, 1.0, 1.0, 1.0] as Array[float]
	await _test_rating_line()
	await _test_locked_find()
	await _test_busiest()
	await _test_world_unlocks()
	db.rules.rating_locked_chance = chance
	save.ignore_locks = locks
	save.unlocked_cards = unlocked
	save.saved_decks = decks
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(player_file):
		DirAccess.remove_absolute(player_file)


func _start() -> void:
	save.unlocked_cards = PackedStringArray()
	state.start_run(db.library.classes[&"warrior"], 21)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()


## Wins a fight of `type` (the world's last boss for BOSS) and opens the reward screen.
func _win(type: MapNode.Type, turns: int, seconds: float) -> Control:
	var at := 0
	if type == MapNode.Type.BOSS:
		for node: MapNode in state.map:
			if node.type == type and node.floor_index == state.act_floors() - 1:
				at = node.index
	else:
		state.map[0].type = type
		for node: MapNode in state.map:
			if state.map[0].encounter == null and node.encounter != null:
				state.map[0].encounter = node.encounter
	state.current_node = at
	if turns > 0:
		state.note_pace(turns, seconds)
	state.finish_battle("player", PlayerHp.to_points(state.hp))
	var screen: Control = load("res://scenes/screens/reward.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


## Past the chest and the buff tile or totem, to the cards.
func _to_choices(screen: Control) -> void:
	for child in screen.get_children():
		if child is ChestView or child is CharmPicker or child is RecipePagePicker:
			child.free()
	state.tile_offer.clear()
	state.totem_offer.clear()
	screen._build()
	await t.process_frame


func _find(screen: Control) -> CardData:
	for card: CardData in screen._cards:
		if screen._is_find(card):
			return card
	return null


## The text of a label in the current window (a rebuilt one is freed a frame later).
func _text(screen: Control, node_name: String) -> String:
	var found: Node = screen._root.find_child(node_name, true, false)
	return (found as Label).text if found != null else ""


func _test_rating_line() -> void:
	_start()
	var screen := await _win(MapNode.Type.FIGHT, 2, 64.0)
	var line := screen.find_child("RatingLine", true, false) as Control
	t.check(line != null and _text(screen, "Letter") == "S" and _text(screen, "Pace") == "2 turns, 1:04"
			and _text(screen, "Why") == "Better class, better cards" and line.tooltip_text.contains("best odds"),
			"find screen: the rating of a quick fight")
	screen.free()
	_start()
	screen = await _win(MapNode.Type.FIGHT, 9, 900.0)
	line = screen.find_child("RatingLine", true, false) as Control
	t.check(line != null and _text(screen, "Letter") == "C" and line.tooltip_text.begins_with("Class B: win in 3 turns or less and 2:16 or less."),
			"find screen: C names what B needs (%s)" % (line.tooltip_text if line != null else ""))
	screen.free()
	for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.BOSS]:
		_start()
		screen = await _win(type, 2 if type == MapNode.Type.BOSS else 0, 30.0)
		await _to_choices(screen)
		t.check(screen.find_child("RatingLine", true, false) == null, "find screen: no line for a boss or an unrated fight")
		screen.free()


func _test_locked_find() -> void:
	_start()
	var screen := await _win(MapNode.Type.FIGHT, 2, 30.0)
	var find := _find(screen)
	t.check(find != null, "find screen: a locked card is offered")
	if find == null:
		screen.free()
		return
	var place := screen.find_child("Reward_%s" % find.id, true, false)
	var note := place.find_child("Note", true, false)
	t.check(note.find_child("Lock", true, false) != null
			and note.find_children("*", "Label", true, false)[0].text == "New card!", "find screen: padlock and New card!")
	t.check(screen.find_children("Lock", "Control", true, false).size() == 1, "find screen: only the locked card is marked")
	(place.find_child("Tile", true, false) as Button).pressed.emit()
	await t.process_frame
	var popup := screen.find_child("OfferPopup", true, false)
	var texts: Array = popup.find_children("*", "RichTextLabel", true, false).map(
			func(n: RichTextLabel) -> String: return n.get_parsed_text())
	t.check(texts.any(func(s: String) -> bool: return s == "Not unlocked yet. Survive this world to unlock it for your deck."),
			"find screen: the popup says why (%s)" % [texts])
	popup.free()
	screen._pick_card(find)
	await t.process_frame
	t.check(screen._message.ends_with("Survive this world to keep it.") and state.found_cards.has(find),
			"find screen: taking it says it is not kept yet")
	var team := TeamScreen.open(screen, TeamScreen.Tab.DECK)
	await t.process_frame
	t.check(team.find_children("Lock", "Control", true, false).size() == 1, "find screen: the deck marks it")
	screen.free()


## Elite, 5 cards, 3 relics, a curse, the rating and the longest message.
func _test_busiest() -> void:
	_start()
	var screen := await _win(MapNode.Type.ELITE, 2, 30.0)
	state.last_curse_text = "The elite cursed your deck: Heavy Burden"
	screen._pick_card(_find(screen))
	for child in screen.get_children():
		if child is LevelUpPicker:
			child.free()
	await t.process_frame
	await t.process_frame
	for child in screen.get_children():
		if child is CharmPicker or child is RecipePagePicker:
			child.free()
	var frame := screen._root.find_child("RewardFrame", true, false) as Control
	var area := Rect2(0, 0, 1280, 720)
	t.check(screen.find_child("RatingLine", true, false) != null and area.encloses(frame.get_global_rect()),
			"find screen: the busiest frame stays on screen (%s)" % frame.get_global_rect())
	t._check_on_screen(screen, "busiest elite reward")
	screen.free()


func _test_world_unlocks() -> void:
	_start()
	state.last_curse_text = ""
	var screen := await _win(MapNode.Type.FIGHT, 2, 30.0)
	var first := _find(screen)
	screen._pick_card(first)
	screen.free()
	screen = await _win(MapNode.Type.BOSS, 2, 30.0)
	await _to_choices(screen)
	t.check(_text(screen, "Unlocks") == "Unlocked for your deck: %s" % first.display_name, "find screen: the world's unlocks")
	var find := _find(screen)
	screen._pick_card(find)
	await t.process_frame
	t.check(_text(screen, "Unlocks") == "Unlocked for your deck: %s, %s" % [first.display_name, find.display_name]
			and not screen._message.contains("Survive"), "find screen: a boss find is unlocked at once")
	state.world_unlocks.assign(db.all_cards().slice(0, 5))
	screen._build()
	await t.process_frame
	t.check(_text(screen, "Unlocks").ends_with(" and 2 more"), "find screen: a long list is shortened")
	await t.process_frame
	t._check_on_screen(screen, "world boss reward with unlocks")
	screen.free()
