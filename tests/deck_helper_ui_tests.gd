extends RefCounted
## The deck helper popup: its three steps with real button presses in both deck screens. Used by run_tests.gd.

var t: SceneTree
var _save: Node
var _db: Node


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_save = t.root.get_node("SaveManager")
	_db = t.root.get_node("CardDB")
	if _db.library.classes.is_empty():
		_db.reload()
	var path: String = _save.SAVE_PATH
	var backup := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var last: String = _save.last_class
	for script: String in ["deck_builder_screen", "player_setup_screen"]:
		await _test_screen(script, &"warrior")
		await _test_screen(script, &"mage")
	if backup != "":
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
		_save.load_game()
	else:
		DirAccess.remove_absolute(path)
	_save.last_class = last


func _test_screen(script: String, class_id: StringName) -> void:
	var player: PlayerClassData = _db.get_class_data(class_id)
	_save.last_class = String(class_id)
	var screen: Control = load("res://scripts/screens/%s.gd" % script).new()
	t.root.add_child(screen)
	await t.process_frame
	if script == "player_setup_screen":
		screen.show_tab(1) # Deck.
		await t.process_frame
	var button := screen.find_child("HelpMeBuild", true, false) as Button
	if player.hero_limit != 1:
		t.check(button == null, "%s: no helper for %s" % [script, player.player_name])
		await _close(screen)
		return
	t.check(button != null, "%s: a button for %s" % [script, player.player_name])
	if button == null:
		await _close(screen)
		return

	# Esc closes only the popup.
	button.pressed.emit()
	await t.process_frame
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	t.root.push_input(esc)
	await t.process_frame
	await t.process_frame
	t.check(screen.find_child("DeckHelper", true, false) == null and screen.is_inside_tree(), "%s: Esc closes the popup" % script)

	(screen.find_child("HelpMeBuild", true, false) as Button).pressed.emit()
	await t.process_frame
	var view: Control = screen.find_child("DeckHelper", true, false)
	var heroes := DeckHelper.heroes(player)
	var hero: CardData = heroes[heroes.size() - 1]
	_press(view, "Hero_%s" % hero.id)
	_press(view, "Next")
	await t.process_frame
	_press(view, "Tab_Other")
	var others := DeckHelper.items(player, hero, false)
	var item: CardData = others[others.size() - 1]
	_press(view, "Item_%s" % item.id)
	_press(view, "Next")
	await t.process_frame

	_press(view, "Mode_1")
	var opposite := DeckHelper.opposite(hero.element)
	t.check(_chosen(view) == _sorted([hero.element, opposite]), "two starts on the hero's element and its opposite")
	var extra: Array = CardData.ELEMENTS.filter(func(e: int) -> bool: return e != hero.element and e != opposite)
	_press(view, "Element_%d" % extra[0])
	t.check(_chosen(view) == _sorted([opposite, extra[0]]), "a third element replaces the oldest")
	_press(view, "Element_%d" % extra[0])
	t.check(_chosen(view).size() == 2, "never fewer than two")
	t.check("not opposites" in (view.find_child("Hint", true, false) as Label).text, "the hint warns about the break")
	_press(view, "Mode_2")
	t.check(_chosen(view).size() == CardData.ELEMENTS.size(), "all elements")

	# Another hero starts the item and the elements over.
	_press(view, "Previous")
	_press(view, "Previous")
	_press(view, "Hero_%s" % heroes[0].id)
	_press(view, "Next")
	_press(view, "Next")
	t.check(_chosen(view) == [heroes[0].element], "a new hero resets the elements")
	_press(view, "Previous")
	_press(view, "Previous")
	_press(view, "Hero_%s" % hero.id)
	_press(view, "Next")
	_press(view, "Tab_Other")
	_press(view, "Item_%s" % item.id)
	_press(view, "Next")
	_press(view, "Next")
	await t.process_frame
	var deck: Array[CardData] = screen.deck
	var problem: String = _db.library.validate_deck(deck, player)
	t.check(problem == "" and deck.has(hero) and deck.has(item), "%s: a valid deck with the choices: %s" % [script, problem])
	t.check(screen.find_child("DeckHelper", true, false) == null, "%s: the popup is gone" % script)
	await _close(screen)


func _press(view: Control, node_name: String) -> void:
	var button := view.find_child(node_name, true, false) as Button
	t.check(button != null and not button.disabled, "button %s can be pressed" % node_name)
	if button != null:
		button.pressed.emit()


## The element buttons that are down.
func _chosen(view: Control) -> Array:
	return CardData.ELEMENTS.filter(func(e: int) -> bool:
		var button := view.find_child("Element_%d" % e, true, false) as Button
		return button != null and button.button_pressed)


func _sorted(elements: Array) -> Array:
	return CardData.ELEMENTS.filter(func(e: int) -> bool: return e in elements)


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame
