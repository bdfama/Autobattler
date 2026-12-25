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
	await _test_picking(view, player, hero)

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
	t.check(_chosen(view) == [heroes[0].element] and _picked(view) == 0, "a new hero resets the elements and the picks")
	_press(view, "Previous")
	_press(view, "Previous")
	_press(view, "Hero_%s" % hero.id)
	_press(view, "Next")
	_press(view, "Tab_Other")
	_press(view, "Item_%s" % item.id)
	_press(view, "Next")
	var picks := _fill(view, player, hero)
	_press(view, "Previous")
	_press(view, "Item_%s" % others[0].id)
	_press(view, "Item_%s" % item.id)
	_press(view, "Next")
	t.check(_picked(view) == picks.size(), "going back to the item keeps the picks")
	_press(view, "Next")
	await t.process_frame
	var deck: Array[CardData] = screen.deck
	var problem: String = _db.library.validate_deck(deck, player)
	t.check(problem == "" and deck.has(hero) and deck.has(item), "%s: a valid deck with the choices: %s" % [script, problem])
	var expected: Array[CardData] = []
	expected.append_array(player.own_cards)
	expected.append_array([hero, item])
	expected.append_array(picks)
	t.check(_counts(deck) == _counts(expected), "%s: exactly the picked cards" % script)
	t.check(screen.find_child("DeckHelper", true, false) == null, "%s: the popup is gone" % script)
	await _close(screen)


## Step 3 on one element: empty at first, every open card, add, limit, full, remove, switching.
func _test_picking(view: Control, player: PlayerClassData, hero: CardData) -> void:
	var slots := DeckHelper.slots(player)
	var offered := DeckHelper.cards(player, [hero.element])
	var build := view.find_child("Next", true, false) as Button
	t.check(_picked(view) == 0 and build.disabled, "starts empty, nothing to build")
	t.check(str(slots) in build.tooltip_text, "the tooltip says how many are missing")
	t.check(offered.all(func(c: CardData) -> bool: return view.find_child("Card_%s" % c.id, true, false) != null),
		"every open card is in the grid")

	var card: CardData = offered[0]
	var limit: int = _db.library.max_copies(card, player)
	var scroll := view.find_child("Choices", true, false) as ScrollContainer
	await t.process_frame
	scroll.scroll_vertical = 40
	var scrolled := scroll.scroll_vertical
	_click(view, card)
	t.check(_picked(view) == 1 and view.find_child("Pick_%s" % card.id, true, false) != null, "a click adds a copy")
	t.check((view.find_child("Card_%s" % card.id, true, false).get_node("Count") as Control).visible, "the card shows its count")
	for i in limit:
		_click(view, card)
	t.check(_picked(view) == mini(limit, slots), "no more than the copy limit")
	var hint := view.find_child("Hint", true, false) as Label
	if limit < slots:
		t.check(hint.text == _db.library.copy_refusal(card, player), "the limit is explained")
	t.check(scroll == view.find_child("Choices", true, false) and scroll.scroll_vertical == scrolled, "a click keeps the scroll position")

	_press(view, "Pick_%s" % card.id)
	t.check(_picked(view) == mini(limit, slots) - 1, "a click on the row takes one out")
	var picks := _fill(view, player, hero)
	t.check(_picked(view) == slots and not build.disabled, "all slots filled")
	var spare: Array = offered.filter(func(c: CardData) -> bool: return not picks.has(c))
	if not spare.is_empty():
		_click(view, spare[0])
		t.check(_picked(view) == slots and ("all %d cards" % slots) in hint.text, "full is explained")

	_press(view, "Mode_1")
	t.check(_picked(view) == slots, "a second element keeps the picks")
	t.check((view.find_child("Choices", true, false) as ScrollContainer).scroll_vertical == 0, "new elements start at the top")
	_press(view, "Mode_0")
	t.check(_picked(view) == slots and _chosen(view) == [hero.element], "back to one keeps the element with the picks")
	var other: int = CardData.ELEMENTS.filter(func(e: int) -> bool: return e != hero.element)[0]
	_press(view, "Element_%d" % other)
	t.check(_picked(view) == 0 and (view.find_child("Next", true, false) as Button).disabled, "another element drops the picks")
	_press(view, "Element_%d" % hero.element)


## Picks cards of the hero's element until every slot is full; returns what is picked then.
func _fill(view: Control, player: PlayerClassData, hero: CardData) -> Array[CardData]:
	for card in DeckHelper.cards(player, [hero.element]):
		for i in _db.library.max_copies(card, player):
			if _picked(view) < DeckHelper.slots(player):
				_click(view, card)
	var picks: Array[CardData] = []
	for card in DeckHelper.cards(player, [hero.element]):
		var badge: Control = view.find_child("Card_%s" % card.id, true, false).get_node("Count")
		if badge.visible:
			for i in (badge.get_child(0) as Label).text.to_int():
				picks.append(card)
	return picks


func _click(view: Control, card: CardData) -> void:
	var face := view.find_child("Card_%s" % card.id, true, false)
	t.check(face != null, "card %s is shown" % card.id)
	if face != null:
		(face.get_node("View") as CardView).pressed.emit()


## The number in "Your cards 3/7".
func _picked(view: Control) -> int:
	return (view.find_child("PickCount", true, false) as Label).text.get_slice(" ", 2).get_slice("/", 0).to_int()


func _counts(cards: Array[CardData]) -> Dictionary:
	var counts := {}
	for card in cards:
		counts[card] = counts.get(card, 0) + 1
	return counts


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
