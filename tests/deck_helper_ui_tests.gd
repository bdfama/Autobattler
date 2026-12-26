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

	# A new hero and the item keep the picks.
	var picks := _picks_shown(view, player)
	_press(view, "Previous")
	_press(view, "Item_%s" % others[0].id)
	_press(view, "Previous")
	_press(view, "Hero_%s" % heroes[0].id)
	_press(view, "Next")
	_press(view, "Next")
	t.check(_picked(view) == picks.size(), "another hero keeps the picks")
	_press(view, "Previous")
	_press(view, "Previous")
	_press(view, "Hero_%s" % hero.id)
	_press(view, "Next")
	_press(view, "Tab_Other")
	_press(view, "Item_%s" % item.id)
	_press(view, "Next")
	t.check(_picks_shown(view, player) == picks, "the same picks after going back")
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


## Step 3: all cards at the start, add, limit, full, remove, filter, search, a deck of three elements.
func _test_picking(view: Control, player: PlayerClassData, hero: CardData) -> void:
	var slots := DeckHelper.slots(player)
	var offered := DeckHelper.cards(player, _elements(CardData.ELEMENTS))
	var build := view.find_child("Next", true, false) as Button
	t.check(_picked(view) == 0 and build.disabled, "starts empty, nothing to build")
	t.check(str(slots) in build.tooltip_text, "the tooltip says how many are missing")
	t.check(_shown(view) == offered and _chosen(view).is_empty(), "every open card of all elements, on All")
	var hint := view.find_child("Hint", true, false) as Label
	t.check(hint.text.begins_with("Tip: one element"), "the tip without picks")

	var card: CardData = offered[0]
	var limit: int = _db.library.max_copies(card, player)
	var scroll := view.find_child("Choices", true, false) as ScrollContainer
	await t.process_frame
	scroll.scroll_vertical = 40
	var scrolled := scroll.scroll_vertical
	_click(view, card)
	t.check(_picked(view) == 1 and view.find_child("Pick_%s" % card.id, true, false) != null, "a click adds a copy")
	t.check((_tile_of(view, card).get_node("Count") as Control).visible, "the card shows its count")
	for i in limit:
		_click(view, card)
	t.check(_picked(view) == mini(limit, slots), "no more than the copy limit")
	if limit < slots:
		t.check(hint.text == _db.library.copy_refusal(card, player), "the limit is explained")
	t.check(scroll == view.find_child("Choices", true, false) and scroll.scroll_vertical == scrolled, "a click keeps the scroll position")
	_press(view, "Pick_%s" % card.id)
	t.check(_picked(view) == mini(limit, slots) - 1, "a click on the row takes one out")
	_empty(view, player)

	# Earth first, then the filter on Fire and Water.
	var earth := _first_of(offered, CardData.Element.EARTH)
	_click(view, earth)
	_press(view, "Element_%d" % CardData.Element.FIRE)
	t.check(_chosen(view) == [CardData.Element.FIRE] and _shown(view) == DeckHelper.cards(player, _elements([CardData.Element.FIRE])), "only Fire")
	t.check(scroll.scroll_vertical == 0, "a filter starts at the top")
	_press(view, "Element_%d" % CardData.Element.WATER)
	var both := DeckHelper.cards(player, _elements([CardData.Element.WATER, CardData.Element.FIRE]))
	t.check(_shown(view) == both, "Fire and Water")
	t.check(_picked(view) == 1 and view.find_child("Pick_%s" % earth.id, true, false) != null, "the pick outside the filter stays listed")
	_press(view, "Element_%d" % CardData.Element.FIRE)
	t.check(_chosen(view) == [CardData.Element.WATER], "an active one is removed")
	_press(view, "Element_%d" % CardData.Element.WATER)
	t.check(_shown(view) == offered, "none active is All")
	_press(view, "Element_%d" % CardData.Element.FIRE)
	_press(view, "Filter_All")
	t.check(_shown(view) == offered and _chosen(view).is_empty() and _picked(view) == 1, "All removes the filter")

	var search := view.find_child("Search", true, false) as LineEdit
	search.text_changed.emit(earth.display_name.to_lower())
	t.check(earth in _shown(view) and _shown(view).size() < offered.size(), "the search filters")
	search.text_changed.emit("")
	t.check(_shown(view) == offered and _picked(view) == 1, "an empty search shows all")

	# The tip follows the picks; three elements still make a deck.
	_empty(view, player)
	_click(view, _first_of(offered, CardData.Element.FIRE))
	_click(view, _first_of(offered, CardData.Element.WATER))
	t.check("are opposites" in hint.text, "praise for two opposites")
	_click(view, earth)
	t.check("Bridge" in hint.text, "a third element gets the warning")
	for other in offered:
		for i in _db.library.max_copies(other, player):
			if _picked(view) < slots:
				_click(view, other)
	t.check(_picked(view) == slots and not build.disabled, "all slots filled")
	var spare: Array = offered.filter(func(c: CardData) -> bool: return not _picks_shown(view, player).has(c))
	_click(view, spare[0])
	t.check(_picked(view) == slots and ("all %d cards" % slots) in hint.text, "full is explained")


func _elements(list: Array) -> Array[CardData.Element]:
	var elements: Array[CardData.Element] = []
	elements.assign(list)
	return elements


func _first_of(cards: Array[CardData], element: CardData.Element) -> CardData:
	return cards.filter(func(c: CardData) -> bool: return c.element == element)[0]


func _tile_of(view: Control, card: CardData) -> Control:
	return view.find_child("Card_%s" % card.id, true, false) as Control


## The cards in the grid, in order.
func _shown(view: Control) -> Array[CardData]:
	var cards: Array[CardData] = []
	for tile in view.find_child("Cards", true, false).get_children():
		cards.append(tile.get_meta("card"))
	return cards


## One entry per picked copy, from the counts on the cards (no filter active).
func _picks_shown(view: Control, player: PlayerClassData) -> Array[CardData]:
	var picks: Array[CardData] = []
	for card in DeckHelper.cards(player, _elements(CardData.ELEMENTS)):
		var badge: Control = _tile_of(view, card).get_node("Count")
		if badge.visible:
			for i in (badge.get_child(0) as Label).text.to_int():
				picks.append(card)
	return picks


func _empty(view: Control, player: PlayerClassData) -> void:
	for card in _picks_shown(view, player):
		_press(view, "Pick_%s" % card.id)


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
