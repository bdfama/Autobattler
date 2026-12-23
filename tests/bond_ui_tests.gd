extends RefCounted
## The screens of the hearts: campfire talk and the bond card in a fight.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var state: Node
var saver: GDScript ## RunSave, loaded late: it needs the autoloads.


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	saver = load("res://scripts/autoload/run_save.gd")
	var save: Node = t.root.get_node("SaveManager")
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var run_file: String = saver.file_path
	saver.file_path = "user://test_bond_run.json"
	save.seen_chats.clear()
	await _test_talk()
	await _test_love()
	await _test_bond_card()
	await _test_reward_gains()
	saver.clear()
	saver.file_path = run_file
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	else:
		DirAccess.remove_absolute(player_file)
	save.load_game()


## A run at a campfire with these heroes in the deck.
func _camp(ids: Array = ["aegis_01", "pyroclast"]) -> Array[CardInstance]:
	if t.root.get_node("CardDB").library.encounters.is_empty():
		t.root.get_node("CardDB").reload()
	state.start_run(t.lib.classes[&"warrior"], 7)
	state.board.clear()
	state.deck.clear()
	var heroes: Array[CardInstance] = []
	for id: String in ids:
		var hero := CardInstance.new(t.card(id))
		hero.origin = state.offered_origin(hero.data)
		state.deck.append(hero)
		heroes.append(hero)
	for node: int in state.map.size():
		if state.map[node].type == MapNode.Type.REST:
			state.current_node = node
			break
	return heroes


func _rest_screen() -> Control:
	var screen: Control = load("res://scenes/screens/rest.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _find(screen: Control, pattern: String) -> Control:
	return screen.find_child(pattern, true, false) as Control


func _test_talk() -> void:
	var heroes := _camp()
	var screen := await _rest_screen()
	var button := _find(screen, "Talk_%d" % heroes[0].uid) as Button
	var tiles := _find(screen, "Option_rest").get_parent() as Control
	t.check(button != null and button.tooltip_text == "Talk to %s" % heroes[0].data.display_name, "a hero to talk to")
	button.pressed.emit()
	await t.process_frame
	var box := _find(screen, "TalkBox")
	t.check(box != null and not tiles.visible and _find(screen, "Answer_2") != null, "the talk replaces the tiles")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	box._input(cancel)
	await t.process_frame
	t.check(_find(screen, "TalkBox") == null and tiles.visible and state.can_talk(heroes[0]) and button.visible,
		"closing without an answer does not count")
	button.pressed.emit()
	await t.process_frame
	(_find(screen, "Answer_0") as Button).pressed.emit()
	await t.process_frame
	t.check(_find(screen, "Ok") != null and _find(screen, "Answer_0") == null, "a reply and OK")
	t.check(not state.can_talk(heroes[1]) and saver.summary().size() > 0, "the talk counts and is saved")
	(_find(screen, "Ok") as Button).pressed.emit()
	await t.process_frame
	t.check(tiles.visible and _find(screen, "TalkBox") == null and not button.visible, "tiles back, bubbles gone")
	screen.free()


func _test_love() -> void:
	var heroes := _camp(["briarwyn"])
	heroes[0].bond = BondData.CLOSE
	var screen := await _rest_screen()
	(_find(screen, "Talk_%d" % heroes[0].uid) as Button).pressed.emit()
	await t.process_frame
	(_find(screen, "Answer_0") as Button).pressed.emit()
	await t.process_frame
	t.check(heroes[0].bond == BondData.LOVE and _find(screen, "SkillCard") != null
		and _find(screen, "FloatingHeart") != null, "the love scene shows the shared skill")
	screen.free()


func _test_bond_card() -> void:
	var heroes := _camp()
	heroes[1].bond = BondData.LOVE
	state.place_hero(heroes[1], Vector2i(3, 8))
	for node: int in state.map.size():
		if state.map[node].type == MapNode.Type.FIGHT:
			state.current_node = node
			break
	for fight in 2:
		var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
		t.root.add_child(screen)
		await t.process_frame
		screen.hand.clear()
		screen._start_fight()
		var card: CardInstance = state.bond_card()
		t.check(screen.hand.has(card), "fight %d: the bond card is in the hand" % fight)
		t.check(screen._bond.held(screen.hand) == screen.hand.size() - 1, "it takes no place in the hand")
		screen.energy = 10
		var uses: int = card.uses_left
		t.check(screen.cast(card), "the bond card can be played")
		t.check(not screen.hand.has(card) and not screen.discard.has(card) and not screen.pile.has(card)
			and not state.deck.has(card) and card.uses_left == uses, "never in the deck or discard")
		t.check(not screen.sim.bond_ready(), "once per fight")
		for i in 40:
			screen._process(0.1)
		screen.free()
	# A card that can't be played is greyed and does not keep a lost fight waiting.
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen.hand.clear()
	screen._start_fight()
	for unit: BattleUnit in screen.sim.living(BattleSim.Team.PLAYER):
		unit.hp = 0
	screen._refresh_hand()
	var view: Control = screen._hand_views[screen.hand.find(state.bond_card())]
	t.check(view.get("dimmed") and view.tooltip_text == screen._bond.NOT_READY, "greyed without its hero")
	t.check(screen._bond.castable(screen.hand).is_empty(), "nothing to wait for")
	screen.free()


func _test_reward_gains() -> void:
	var heroes := _camp()
	state.last_bond_gains.assign([heroes[0]])
	var screen: Control = load("res://scenes/screens/reward.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	t.check(_find(screen, "Gain_%d" % heroes[0].uid) != null, "reward shows who grew closer")
	screen.free()
	state.last_bond_gains.clear()
