extends RefCounted
## The fight rating and locked finds in the shop after a fight. Part of tests/run_tests.gd.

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
	save.ignore_locks = false
	save.saved_decks.clear()
	await _test_rating_line()
	await _pick_seed()
	await _test_locked_find()
	await _test_busiest()
	await _test_world_unlocks()
	await _test_offer_marks()
	await _test_unlocks_screen()
	await _test_ready_decks()
	await _test_trade()
	save.ignore_locks = locks
	save.unlocked_cards = unlocked
	save.saved_decks = decks
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(player_file):
		DirAccess.remove_absolute(player_file)


## A seed whose first reward holds exactly one locked card.
var _seed: int = 21


func _start() -> void:
	save.unlocked_cards = PackedStringArray()
	state.start_run(db.library.classes[&"warrior"], _seed)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()


## Wins a fight of `type` (the world's last boss for BOSS) and opens the shop.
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
	var screen: Control = load("res://scenes/screens/shop.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _find(screen: Control) -> CardData:
	for card: CardData in screen._free_offer(&"card").get("options", []):
		if FreeChoice.is_find(card):
			return card
	return null


func _take(screen: Control, card: CardData) -> void:
	screen._take_free(card, &"card")
	for child in screen.get_children():
		if child is LevelUpPicker:
			child.free()


## The text of a label in the current window (a rebuilt one is freed a frame later).
func _text(screen: Control, node_name: String) -> String:
	var found: Node = screen._root.find_child(node_name, true, false)
	return (found as Label).text if found != null else ""


func _pick_seed() -> void:
	for seed_value in range(21, 80):
		_seed = seed_value
		_start()
		var screen := await _win(MapNode.Type.FIGHT, 2, 30.0)
		var finds: Array = screen._free_offer(&"card").get("options", []).filter(FreeChoice.is_find)
		screen.free()
		if finds.size() == 1:
			return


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
	t.check(place.find_child("Locked", true, false) != null
			and note.find_children("*", "Label", true, false)[0].text == "New card!", "find screen: padlock and New card!")
	t.check(screen._choice.find_children("Locked", "PanelContainer", true, false).size() == 1, "find screen: only the locked card is marked")
	(place.find_child("Tile", true, false) as Button).pressed.emit()
	await t.process_frame
	var popup := screen.find_child("OfferPopup", true, false)
	var texts: Array = popup.find_children("*", "RichTextLabel", true, false).map(
			func(n: RichTextLabel) -> String: return n.get_parsed_text())
	t.check(texts.any(func(s: String) -> bool: return s == "Not unlocked yet. Survive this world to unlock it for your deck."),
			"find screen: the popup says why (%s)" % [texts])
	popup.free()
	_take(screen, find)
	await t.process_frame
	t.check(screen._message.ends_with("Survive this world to keep it.") and state.found_cards.has(find),
			"find screen: taking it says it is not kept yet")
	var team := TeamScreen.open(screen, TeamScreen.Tab.DECK)
	await t.process_frame
	t.check(team.find_children("Lock", "Control", true, false).size() == 1, "find screen: the deck marks it")
	screen.free()


## The rating, a curse and the longest message.
func _test_busiest() -> void:
	_start()
	var screen := await _win(MapNode.Type.FIGHT, 2, 30.0)
	state.last_curse_text = "The Epic cursed your deck: Heavy Burden"
	_take(screen, _find(screen))
	await t.process_frame
	await t.process_frame
	t.check(screen.find_child("RatingLine", true, false) != null and screen.find_child("Curse", true, false) != null,
			"find screen: rating and curse in the shop")
	t._check_on_screen(screen, "busiest shop")
	screen.free()


func _test_world_unlocks() -> void:
	_start()
	state.last_curse_text = ""
	var screen := await _win(MapNode.Type.FIGHT, 2, 30.0)
	var first := _find(screen)
	_take(screen, first)
	screen.free()
	screen = await _win(MapNode.Type.BOSS, 2, 30.0)
	t.check(_text(screen, "Unlocks") == "Unlocked for your deck: %s" % first.display_name, "find screen: the world's unlocks")
	var find := _find(screen)
	_take(screen, find)
	await t.process_frame
	t.check(_text(screen, "Unlocks") == "Unlocked for your deck: %s, %s" % [first.display_name, find.display_name]
			and not screen._message.contains("Survive"), "find screen: a boss find is unlocked at once")
	state.world_unlocks.assign(db.all_cards().slice(0, 5))
	screen._build()
	await t.process_frame
	t.check(_text(screen, "Unlocks").ends_with(" and 2 more"), "find screen: a long list is shortened")
	await t.process_frame
	t._check_on_screen(screen, "world boss shop with unlocks")
	screen.free()


## Every offer tile (shop, pack, pick, reward) carries the mark of a locked card.
func _test_offer_marks() -> void:
	_start()
	var locked := OfferTile.for_card(db.get_card(&"bloom_engine"), 1)
	var open := OfferTile.for_card(db.get_card(&"cryo_frame"), 1)
	var mark := locked.find_child("Locked", true, false) as Control
	t.check(mark != null and mark.tooltip_text.contains("Survive this world"), "offer: a locked hero is marked")
	t.check(open.find_child("Locked", true, false) == null, "offer: an open hero is not")
	locked.free()
	open.free()


func _test_unlocks_screen() -> void:
	save.unlocked_cards = PackedStringArray()
	var screen: Control = load("res://scenes/screens/unlocks.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	await t.process_frame
	var hero := screen.find_child("Card_bloom_engine", true, false)
	t.check(hero != null and hero.find_child("How", true, false) != null and hero.find_child("Unlock", true, false) == null,
			"unlocks: a locked hero without a price says how to get it")
	var bought := screen.find_child("Card_inferno", true, false)
	t.check(bought != null and bought.find_child("Unlock", true, false) != null, "unlocks: a card with a price is sold")
	var view := screen.get_viewport_rect()
	var scroll := screen.find_child("Scroll", true, false) as ScrollContainer
	var grid := screen.find_child("Locked", true, false) as Control
	t.check(view.encloses(scroll.get_global_rect()) and grid.size.y > scroll.size.y and grid.size.x <= scroll.size.x + 1.0,
			"unlocks: %d locked cards scroll on screen" % grid.get_child_count())
	screen.free()


func _test_trade() -> void:
	var spares: Dictionary = save.spares.duplicate()
	save.unlocked_cards = PackedStringArray()
	save.spares.clear()
	var owned: Array = db.all_cards().filter(func(c: CardData) -> bool: return c.is_castable() and save.owns(c))
	for card: CardData in owned.slice(0, 20):
		save.change_spares(card, 1)
	var card: CardData = owned[0]
	save.change_spares(card, 2)
	var screen: Control = load("res://scenes/screens/unlocks.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	(screen.find_child("Trade", true, false) as Button).pressed.emit()
	await t.process_frame
	await t.process_frame
	var view: Node = screen.find_child("TradeView", true, false)
	var scroll := view.find_child("Spares", true, false) as ScrollContainer
	var back := view.find_child("Back", true, false) as Control
	t.check(screen.get_viewport_rect().encloses(back.get_global_rect()) and screen.get_viewport_rect().encloses(scroll.get_global_rect()),
			"trade: many spares scroll on screen")
	for i in 2:
		view.pick(card)
	t.check((view.find_child("Confirm", true, false) as Button).disabled
			and view.find_child("Reason", true, false) != null, "trade: two picks can't trade, with a reason")
	view.pick(card)
	view.pick(card)
	t.check(view.picks.size() == 3 and not (view.find_child("Confirm", true, false) as Button).disabled,
			"trade: the same card three times")
	var won: CardData = view.trade()
	t.check(won != null and save.owns(won) and save.spare_count(card) == 0 and view.find_child("Reveal", true, false) != null,
			"trade: spares are used and the new card is shown")
	screen.free()
	save.spares = spares


func _test_ready_decks() -> void:
	save.unlocked_cards = PackedStringArray()
	var warrior: PlayerClassData = db.get_class_data(&"warrior")
	var host := Control.new()
	t.root.add_child(host)
	var shelf := DeckShelf.open(host, warrior, save.starting_deck(warrior), func(_c: Array[CardData], _s: String) -> void: pass)
	await t.process_frame
	var ready_made: Array = save.ready_decks(warrior)
	var right := true
	var blocked := 0
	for i in ready_made.size():
		var locked: int = save.locked_cards_in(save.ready_deck(warrior, ready_made[i]["name"]), warrior).size()
		var row := shelf.find_child("Ready_%d" % i, true, false)
		var text: String = (row.find_child("Text", true, false) as Label).text
		right = right and (row.find_child("Load", true, false) as Button).disabled == (locked > 0) \
				and (locked == 0 or text.begins_with("%d locked card" % locked))
		blocked += int(locked > 0)
	t.check(right and blocked > 0, "ready decks: locked ones say how many and can't be loaded (%d)" % blocked)
	host.free()
