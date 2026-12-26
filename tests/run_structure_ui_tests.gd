extends RefCounted
## Screens of the run structure: the picks on the map, hero places and the deck counts.

var t: SceneTree


func _init(p_tree: SceneTree) -> void:
	t = p_tree


func run() -> void:
	var state := t.root.get_node("RunState")
	var db := t.root.get_node("CardDB")
	var save := t.root.get_node("SaveManager")
	var warrior: PlayerClassData = db.library.classes[&"warrior"]
	state.start_run(warrior, 7)
	await _test_picks(state)
	await _test_deck_tab(save, warrior)
	await _test_places(state)
	state.active = false


func _open(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


func _test_picks(state: Node) -> void:
	var map := await _open("res://scenes/screens/map.tscn")
	t.check(map.get_node_or_null("PickScreen") == null and state.next_pick().is_empty(), "no start skill pick")
	t.check(state.heroes().size() == 1, "the hero comes with the deck")
	var found := map.get_children().filter(func(n: Node) -> bool: return n is LevelUpPicker)
	t.check(not found.is_empty(), "the map opens the choice of the hero of the deck")
	if found.is_empty():
		await _close(map)
		return
	var levels: Node = found[0]
	t.check(state.pending_level_ups[0]["options"].size() == 4 and levels.find_children("Word", "Label", true, false).size() == 4,
		"the hero of the deck has 4 choices: PASSIVEs, a SKILL and a CARD")
	while state.has_pending_level_up():
		levels._pick(0)
	await t.process_frame
	t.check(state.heroes().back().perks.size() == 1, "and it has it")
	t.check(map.get_node_or_null("PickScreen") == null, "no pick screen after the choice")
	await _close(map)


func _test_deck_tab(save: Node, warrior: PlayerClassData) -> void:
	var before: String = save.last_class
	save.last_class = "warrior"
	var screen := await _open("res://scenes/screens/player_setup.tscn")
	screen.deck = save.starting_deck(warrior)
	screen.show_tab(1)
	var words: Array = []
	for i in 4:
		words.append((screen.find_child("Kind_%d" % i, true, false) as Button).text)
	t.check(words == ["All", "Hero 1/1", "Item 1/1", "Cards 11"], "the counts apart: %s" % [words])
	t.check((screen.find_child("DeckCount", true, false) as Label).text == "Deck 13/13", "and the whole deck")
	var own: CardData = warrior.own_cards[0]
	var tile := screen.find_child("Card_%s" % own.id, true, false)
	var row := screen.find_child("Own_%s" % own.id, true, false) as Button
	t.check(row != null and (tile.get_node("Own") as Control).visible and not (tile.get_node("Minus") as Control).visible,
		"own cards are marked and have no minus")
	row.pressed.emit()
	t.check(screen.deck.size() == 13 and screen.deck.has(own), "own cards can't be removed")
	save.last_class = before
	await _close(screen)


func _test_places(state: Node) -> void:
	while state.heroes().size() <= state.board_limit():
		var owned: Array = state.heroes().map(func(c: CardInstance) -> CardData: return c.data)
		state.acquire(t.lib.active_cards().filter(func(c: CardData) -> bool:
			return ContentLibrary.is_hero(c) and not owned.has(c) and state.can_acquire(c))[0])
		state.pending_level_ups.clear()
	for i in state.map.size():
		if state.map[i].type == MapNode.Type.FIGHT:
			state.current_node = i
			break
	state.board.clear()
	var screen := await _open("res://scenes/screens/battle.tscn")
	var energy: int = screen.energy
	screen._prep.open_place()
	var bench: Array = state.bench()
	for i in state.board_limit():
		screen._prep.auto_place(bench[i])
	var extra: CardInstance = state.bench()[0]
	t.check(state.board.size() == state.board_limit() and not screen._prep.auto_place(extra), "no hero beyond the limit")
	t.check(screen.energy == energy, "heroes are free")
	var title := "Heroes %d/%d" % [state.board_limit(), state.board_limit()]
	t.check(screen._heroes_button.text == title, "the places are counted: %s" % screen._heroes_button.text)
	var cell: Vector2i = state.board.keys()[0]
	var other: CardInstance = state.board[cell]
	if not state.can_merge_heroes(other, extra):
		screen._prep._on_drop(cell, {"card": extra})
		t.check(state.board.get(cell) == extra and not state.is_on_board(other), "a bench hero swaps with one on the board")
	# No merge before the first fight: a pair that could merge only swaps, and the screen says why.
	extra = state.bench()[0]
	other = state.board[cell]
	extra.origin = CardInstance.Origin.NATURE
	other.origin = CardInstance.Origin.MECH
	state.merges_left = 0
	screen._prep._on_drop(cell, {"card": extra})
	await t.process_frame
	await t.process_frame
	t.check(state.board.get(cell) == extra and extra.part == null and screen._hint.text == state.NO_MERGE_LEFT, "no merge left: %s" % screen._hint.text)
	await _close(screen)
