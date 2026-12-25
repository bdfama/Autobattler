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
	var picks := map.get_node_or_null("PickScreen")
	t.check(picks != null, "the map starts with the picks")
	if picks == null:
		return
	t.check(picks.find_child("Pick_2", true, false) != null and picks.find_child("SkipPick", true, false) == null,
		"three heroes, no skipping")
	var heroes: int = state.heroes().size()
	picks.take(0)
	var levels: Node = picks.get_child(-1)
	t.check(levels is LevelUpPicker and state.pending_level_ups[0]["options"].size() == 3 and levels.find_children("Word", "Label", true, false).size() == 3,
		"a hero that joins has a SKILL or PASSIVE to choose")
	while state.has_pending_level_up():
		levels._pick(0)
	t.check(state.heroes().back().perks.size() == 1, "and it has it")
	t.check(state.heroes().size() == heroes + 1 and state.next_pick()["kind"] == &"deck_skill", "the hero is taken, the skill follows")
	picks.take(1)
	await t.process_frame
	t.check(state.next_pick().is_empty() and map.get_node_or_null("PickScreen") == null, "the screen closes after the last pick")
	state.rest_recruit()
	var again := load("res://scripts/ui/pick_screen.gd").open_pick(map) as Control
	t.check(again != null and again.find_child("SkipPick", true, false) != null, "a recruit can be skipped")
	again.skip()
	t.check(state.next_pick().is_empty(), "skipped")
	await _close(map)


func _test_deck_tab(save: Node, warrior: PlayerClassData) -> void:
	var before: String = save.last_class
	save.last_class = "warrior"
	var screen := await _open("res://scenes/screens/player_setup.tscn")
	screen.deck = save.starting_deck(warrior)
	screen.show_tab(1)
	var words: Array = []
	for i in 4:
		words.append((screen.find_child("Filter_%d" % i, true, false) as Button).text)
	t.check(words == ["In deck 19", "Heroes 5", "Skills 3", "Cards 11"], "the counts apart: %s" % [words])
	var own: CardData = warrior.own_cards[0]
	screen.shown_card = own
	screen.refresh()
	t.check(screen.find_child("OwnNote", true, false) != null and screen.find_child("Minus", true, false) == null,
		"own cards can't be removed")
	save.last_class = before
	await _close(screen)


func _test_places(state: Node) -> void:
	while state.heroes().size() <= state.board_limit():
		state.rest_recruit()
		state.take_pick(0)
		state.pending_level_ups.clear()
	for i in state.map.size():
		if state.map[i].type == MapNode.Type.FIGHT:
			state.current_node = i
			break
	state.board.clear()
	var screen := await _open("res://scenes/screens/battle.tscn")
	var energy: int = screen.energy
	screen.open_place()
	var bench: Array = state.bench()
	for i in state.board_limit():
		screen.auto_place(bench[i])
	var extra: CardInstance = state.bench()[0]
	t.check(state.board.size() == state.board_limit() and not screen.auto_place(extra), "no hero beyond the limit")
	t.check(screen.energy == energy, "heroes are free")
	var title := "Heroes %d/%d" % [state.board_limit(), state.board_limit()]
	t.check(screen._heroes_button.text == title, "the places are counted: %s" % screen._heroes_button.text)
	var cell: Vector2i = state.board.keys()[0]
	var other: CardInstance = state.board[cell]
	if not state.can_merge_heroes(other, extra):
		screen._on_drop(cell, {"card": extra})
		t.check(state.board.get(cell) == extra and not state.is_on_board(other), "a bench hero swaps with one on the board")
	# No merge before the first fight: a pair that could merge only swaps, and the screen says why.
	extra = state.bench()[0]
	other = state.board[cell]
	extra.origin = CardInstance.Origin.NATURE
	other.origin = CardInstance.Origin.MECH
	state.merges_left = 0
	screen._on_drop(cell, {"card": extra})
	await t.process_frame
	await t.process_frame
	t.check(state.board.get(cell) == extra and extra.part == null and screen._hint.text == state.NO_MERGE_LEFT, "no merge left: %s" % screen._hint.text)
	await _close(screen)
