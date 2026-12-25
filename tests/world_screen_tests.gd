extends RefCounted
## The world screen (four fight cards, skip, run bar), the Heal service and the Mage's merge room.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var bus: Node
var _went: Array[String] = []


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	bus = t.root.get_node("EventBus")


func run() -> void:
	await t.process_frame
	var heard := func(screen: String) -> void: _went.append(screen)
	bus.screen_requested.connect(heard)
	await _test_cards()
	await _test_skip_gold()
	await _test_skip_offers()
	await _test_run_bar()
	await _test_heal()
	await _test_merge_room()
	bus.screen_requested.disconnect(heard)
	state.active = false


func _start(class_id: StringName = &"warrior", at: int = -1) -> void:
	state.start_run(t.lib.classes[class_id], 9)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()
	for i in at + 1:
		state.current_node = i
		state.visited.append(i)
	_went.clear()


func _open(scene: String = "map") -> Control:
	var screen: Control = load("res://scenes/screens/%s.tscn" % scene).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


func _text(node: Node, child: String) -> String:
	return (node.find_child(child, true, false) as Label).text


func _press(node: Node, child: String) -> void:
	(node.find_child(child, true, false) as Button).pressed.emit()


func _test_cards() -> void:
	_start(&"warrior", 0)
	var screen := await _open()
	var roles: Array = []
	var states: Array = []
	for i in 4:
		var card: DestinationCard = screen.get_node("Card_%d" % i)
		roles.append(_text(card, "Role"))
		states.append(card.state)
		t.check(card.position.x >= 0 and card.position.x + card.size.x <= 1280 and card.position.y + card.size.y <= 576,
				"card %d on screen" % i)
		var column: Control = card.get_node("Column")
		t.check(column.get_combined_minimum_size().y <= card.room(), "card %d: the text fits (%s)" % [i, column.get_combined_minimum_size()])
	t.check(roles == ["Fight 1", "Fight 2", "Epic", "Boss"], "roles: %s" % [roles])
	t.check(states == [&"won", &"next", &"later", &"later"], "states: %s" % [states])
	t.check(_text(screen.get_node("Card_0"), "State") == "Won", "a won fight says so")
	t.check(screen.find_children("Fight", "Button", true, false).size() == 1, "one Fight button")
	t.check(screen.get_node("Card_1").find_child("Skip", true, false) != null, "fight 2 can be skipped when next")
	t.check(screen.get_node("Card_3").find_child("BossRule", true, false) != null, "the boss card has the rule")
	t.check(screen.get_node("Card_3").find_child("Extras", true, false) != null, "room for one more line")
	t.check(screen.find_child("Minimap", true, false) == null, "no minimap")
	(screen.get_node("Card_2") as Button).pressed.emit()
	t.check(_went.is_empty(), "a later card can't be fought")
	(screen.get_node("Card_1") as Button).pressed.emit()
	t.check(_went == ["battle"] and state.current_node == 1, "a click on the next card fights")
	await _close(screen)
	_start()
	screen = await _open()
	t.check(_text(screen.get_node("Card_1"), "SkipBonus").begins_with("Skip for: "), "the bonus shows from the start")
	t.check(screen.find_child("Skip", true, false) == null, "no skip button before fight 2 is next")
	await _close(screen)


func _test_skip_gold() -> void:
	_start(&"warrior", 0)
	state.skip_bonus = {"id": &"gold"}
	var gold: int = state.gold
	var screen := await _open()
	t.check(_text(screen.get_node("Card_1"), "SkipBonus") == "Skip for: %d gold" % state.rules.skip_gold, "gold bonus said")
	_press(screen, "Skip")
	t.check(state.gold == gold + state.rules.skip_gold and state.skipped == [1] and _went == ["map"], "skip for gold")
	await _close(screen)
	screen = await _open()
	t.check(_text(screen.get_node("Card_1"), "State") == "Skipped" and screen.get_node("Card_2").state == &"next",
			"the skipped card and the next one")
	await _close(screen)


func _test_skip_offers() -> void:
	for bonus: Array in [[&"relic", &"", "FreeChoice"], [&"pack", &"heroes", "PackPicker"], [&"pack", &"cards", "PackPicker"],
			[&"pack", &"recipes", "RecipePagePicker"]]:
		_start(&"warrior", 0)
		state.skip_bonus = {"id": bonus[0], "pack": bonus[1]} if bonus[1] != &"" else {"id": bonus[0]}
		var screen := await _open()
		_press(screen, "Skip")
		t.check(not state.skip_offer.is_empty() and _went == ["map"], "skip for %s leaves a choice" % [bonus])
		await _close(screen)
		screen = await _open() # As after loading a save.
		var popup: Node = screen.get_node_or_null(String(bonus[2]))
		t.check(popup != null, "%s: the choice opens on the map" % bonus[2])
		if popup == null:
			await _close(screen)
			continue
		_went.clear()
		var relics: int = state.relics.size()
		if bonus[2] == "RecipePagePicker":
			_press(popup, "Page_0")
		else:
			var tiles := popup.find_children("*", "Button", true, false).filter(
					func(b: Node) -> bool: return b is OfferTile)
			(tiles[0] as Button).pressed.emit()
			_press(popup.find_child("OfferPopup", true, false), "Take")
		await t.process_frame
		for child in screen.get_children():
			if child is LevelUpPicker:
				child.finished.emit()
		t.check(state.skip_offer.is_empty() and _went.has("map"), "%s %s: taken" % [bonus[2], bonus[1]])
		if bonus[0] == &"relic":
			t.check(state.relics.size() == relics + 1, "the relic is yours")
		state.pending_level_ups.clear()
		await _close(screen)
	# Leaving the choice.
	_start(&"warrior", 0)
	state.skip_bonus = {"id": &"relic"}
	state.skip_fight()
	var relics: int = state.relics.size()
	var screen := await _open()
	_press(screen.get_node("FreeChoice"), "CloseChoice")
	t.check(state.skip_offer.is_empty() and state.relics.size() == relics, "take nothing drops the offer")
	await _close(screen)


func _test_run_bar() -> void:
	_start()
	var screen := await _open()
	var bar: Control = screen.get_node("WorldBar")
	t.check(bar.get_child_count() == 4, "four worlds")
	t.check(bar.get_node("World_1/Dots").get_meta("states") == [&"now", &"ahead", &"ahead", &"ahead"], "world 1 dots")
	t.check(bar.get_node("World_1").has_node("Boss") and bar.get_node("World_2").has_node("Unknown"), "only this boss is known")
	t.check(_text(bar.get_node("World_1"), "Gives") == "2nd hero slot", "what the first boss gives")
	await _close(screen)
	_start()
	state.act = 4
	state._generate_map()
	screen = await _open()
	bar = screen.get_node("WorldBar")
	t.check(bar.get_node("World_1/Dots").get_meta("states") == [&"done", &"done", &"done", &"done"], "a past world is done")
	t.check(range(1, 5).all(func(w: int) -> bool: return bar.get_node("World_%d" % w).has_node("Boss")), "beaten bosses show")
	t.check(_text(bar.get_node("World_4"), "Gives") == "5th hero slot", "the last slot")
	await _close(screen)
	state.act = 5
	state._generate_map()
	screen = await _open()
	t.check(screen.get_node("WorldBar").get_child_count() == 1, "Eternal shows this world only")
	await _close(screen)


func _test_heal() -> void:
	_start(&"warrior", 0)
	state.gold = 500
	state.hp = state.max_hp
	var screen := await _heal_shop()
	var heal := screen.find_child("Heal", true, false) as Button
	t.check(heal.disabled and heal.tooltip_text.contains("Nobody is hurt"), "heal is off when nobody is hurt")
	await _close(screen)
	state.hp = 10
	screen = await _heal_shop()
	_press(screen, "Heal")
	t.check(state.hp > 10 and state.gold == 500 - state.rules.heal_price, "heal costs gold and heals")
	t.check(_text(screen.find_child("Hp", true, false), "Value") == "%d/%d" % [state.hp, state.max_hp], "the header follows")
	await _close(screen)
	state.hp = 10
	state.gold = 0
	screen = await _heal_shop()
	heal = screen.find_child("Heal", true, false) as Button
	t.check(heal.disabled and heal.tooltip_text.contains("Not enough gold"), "heal is off without gold")
	await _close(screen)


## A shop whose one service is Heal.
func _heal_shop() -> Control:
	var screen := await _open("shop")
	screen._service = &"heal"
	screen._build()
	await t.process_frame
	return screen


func _test_merge_room() -> void:
	_start(&"mage")
	var host := Control.new()
	t.root.add_child(host)
	var picker: Control = load("res://scripts/ui/spell_merge_picker.gd").open(host)
	t.check(_text(picker, "Room") == "Merged spells 0/%d" % state.spell_merge_limit(), "merge room: %s" % _text(picker, "Room"))
	picker.free()
	var limit: int = state.rules.start_spell_merges
	var most: int = state.rules.max_spell_merges
	state.rules.start_spell_merges = 0
	state.rules.max_spell_merges = 0
	picker = load("res://scripts/ui/spell_merge_picker.gd").open(host)
	t.check(picker.find_child("Room", true, false) != null and picker._hint.text == state.NO_SPELL_ROOM, "full: says why")
	picker.free()
	var team := TeamScreen.open(host, TeamScreen.Tab.DECK)
	await t.process_frame
	t.check(_text(team, "MergeRoom").ends_with(state.NO_SPELL_ROOM), "the deck tab says why too")
	state.rules.start_spell_merges = limit
	state.rules.max_spell_merges = most
	host.free()
