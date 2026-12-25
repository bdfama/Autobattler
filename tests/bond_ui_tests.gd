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
	var rules: GameRules = t.root.get_node("CardDB").rules
	var hearts := rules.hearts_enabled
	var lib_hearts: bool = t.lib.rules.hearts_enabled
	rules.hearts_enabled = true
	t.lib.rules.hearts_enabled = true
	await _test_talk()
	await _test_love()
	await _test_bond_card()
	await _test_reward_gains()
	await _test_skill_fx()
	rules.hearts_enabled = hearts
	t.lib.rules.hearts_enabled = lib_hearts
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
	state.world_picks = 1 # Two hero slots.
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
		t.check(screen.deck.held() == screen.hand.size() - 1, "it takes no place in the hand")
		screen.energy = 10
		t.check(screen.cast(card), "the bond card can be played")
		t.check(not screen.hand.has(card) and not screen.discard.has(card) and not screen.pile.has(card)
			and not state.deck.has(card), "never in the deck or discard")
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
	var view: Control = screen._hand_view.card_of(state.bond_card())
	t.check(view.get("dimmed") and view.tooltip_text == screen._bond.NOT_READY, "greyed without its hero")
	t.check(screen._bond.castable(screen.hand).is_empty(), "nothing to wait for")
	screen.free()


func _test_reward_gains() -> void:
	var heroes := _camp()
	for node: int in state.map.size():
		if state.map[node].type == MapNode.Type.FIGHT:
			state.current_node = node
			break
	state.last_bond_gains.assign([heroes[0]])
	var hearts: bool = state.rules.hearts_enabled
	state.rules.hearts_enabled = true
	var screen: Control = load("res://scenes/screens/shop.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	t.check(_find(screen, "Gain_%d" % heroes[0].uid) != null, "the shop shows who grew closer")
	screen.free()
	state.rules.hearts_enabled = hearts
	state.last_bond_gains.clear()


## Hand-made events of every bond skill through BondFx: nothing stays behind on a token.
func _test_skill_fx() -> void:
	var heroes := _camp()
	state.place_hero(heroes[0], Vector2i(3, 8))
	state.place_hero(heroes[1], Vector2i(2, 7))
	for node: int in state.map.size():
		if state.map[node].type == MapNode.Type.FIGHT:
			state.current_node = node
			break
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen._start_fight()
	screen.set_process(false)
	var fx: Node2D = screen._bond_fx
	var mine: Array[String] = []
	var foes: Array[String] = []
	for id: String in screen._tokens:
		(foes if screen._tokens[id].is_enemy() else mine).append(id)
	t.check(mine.size() >= 2 and not foes.is_empty(), "a fight to draw on")
	var files := DirAccess.get_files_at("res://data/bonds")
	for file in files:
		var data: BondData = load("res://data/bonds/" + file.trim_suffix(".remap"))
		var id := String(data.id)
		# How the effect stops: its end, the hero falling, or the end of the fight.
		for way: String in ["bond_end", "died", "clear"]:
			var targets: Array = [foes[0], foes[-1]]
			if id in ["bloom_engine", "tidebloom", "lumenleaf", "mosswarden", "pyroclast", "nullwing"]:
				targets = [mine[0], mine[1], "player"]
			var cells: Array[Vector2i] = [screen._tokens[foes[0]].cell]
			fx.handle({"type": "bond", "unit": mine[0], "id": id, "name": data.skill_name, "element": 1,
				"targets": targets, "cells": cells, "seconds": 6.0})
			fx.advance(0.5)
			fx.handle({"type": "attack", "unit": mine[0], "target": foes[0]})
			for i in 3:
				fx.handle({"type": "bond_hit", "unit": mine[0], "id": id, "targets": [foes[0]], "cells": cells})
				fx.queue_redraw()
				await t.process_frame
				fx.advance(0.4)
			if id == "titan_relay":
				t.check(screen._tokens[mine[0]].grown() > 1.5, "titan_relay: the token grows")
			match way:
				"bond_end":
					fx.handle({"type": "bond_end", "unit": mine[0], "id": id})
				"died":
					fx.handle({"type": "died", "unit": mine[0]})
					if id in ["emberroot", "raincaller", "nullwing"]:
						fx.handle({"type": "bond_end", "unit": mine[0], "id": id})
				"clear":
					fx.clear()
			for i in 12:
				fx.advance(0.5)
			t.check(not fx.busy(), "%s, %s: nothing keeps running" % [id, way])
			for unit: String in mine + foes:
				var token: Control = screen._tokens[unit]
				var body: Control = token._body
				t.check(token.grown() == 1.0 and body.scale == Vector2.ONE and body.modulate == Color.WHITE
					and token.modulate == Color.WHITE and token.position.is_equal_approx(screen._board.token_position(token, token.cell)),
					"%s, %s: %s is as before" % [id, way, unit])
			t.check(screen._you_figure.modulate == Color.WHITE and screen._you_bar.modulate == Color.WHITE,
				"%s, %s: You are as before" % [id, way])
	screen.free()
