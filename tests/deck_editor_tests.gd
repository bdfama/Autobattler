extends RefCounted
## The deck editor in both screens: sorting, filters, adding, removing, limits, locked cards, the
## scroll place and the layout, for both Players. Used by run_tests.gd.

const SCREEN := Rect2(0, 0, 1280, 720)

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
	var kept := {}
	for key: String in ["ignore_locks", "saved_decks", "unlocked_cards", "gems", "last_class"]:
		var value: Variant = _save.get(key)
		kept[key] = value.duplicate() if value is Dictionary or value is PackedStringArray else value
	_save.saved_decks = {}
	DeckEditorView.sort_key = "cost"
	DeckEditorView.sort_reversed = false
	for player: PlayerClassData in _db.all_classes():
		_save.ignore_locks = true
		_save.last_class = String(player.id)
		var builder: Control = await _open("res://scenes/screens/deck_builder.tscn")
		await _test_layout(builder.editor, "%s, main menu" % player.id)
		await _test_sort(builder.editor, player)
		_test_filters(builder.editor)
		await _test_deck(builder.editor, player)
		await _test_scroll_and_typing(builder.editor)
		_test_locked(builder.editor, player)
		await _close(builder)
		await _test_setup(player)
	await _test_builder_leaving()
	DeckEditorView.sort_key = "cost"
	DeckEditorView.sort_reversed = false
	if backup != "":
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
		_save.load_game()
	else:
		DirAccess.remove_absolute(path)
	for key: String in kept:
		_save.set(key, kept[key])


func _open(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	await t.process_frame
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


## Everything outside the two scrolling lists is on screen, and the two columns do not overlap.
func _test_layout(editor: DeckEditorView, what: String) -> void:
	await t.process_frame
	var out: Array = editor.find_children("*", "Button", true, false) + editor.find_children("*", "LineEdit", true, false)
	out = out.filter(func(c: Control) -> bool:
		return c.is_visible_in_tree() and not _scrolled(c, editor) and not SCREEN.encloses(c.get_global_rect()))
	t.check(out.is_empty(), "%s stays on screen: %s" % [what, out.map(func(c: Control) -> String: return "%s %s" % [c.name, c.get_global_rect()])])
	var side := (editor.find_child("Side", true, false) as Control).get_global_rect()
	t.check(SCREEN.encloses(side), "%s: the deck column fits: %s" % [what, side])
	for node_name: String in ["Filters", "Collection", "Search"]:
		var rect := (editor.find_child(node_name, true, false) as Control).get_global_rect()
		t.check(not rect.intersects(side), "%s: %s is left of the deck: %s" % [what, node_name, rect])


func _scrolled(control: Node, editor: Node) -> bool:
	var at := control.get_parent()
	while at != editor:
		if at is ScrollContainer:
			return true
		at = at.get_parent()
	return false


func _test_sort(editor: DeckEditorView, player: PlayerClassData) -> void:
	t.check(editor.shown_cards().all(func(c: CardData) -> bool: return DeckGroups.group_of(c) == DeckGroups.Group.CARDS), "%s: it opens on the cards" % player.id)
	_press(editor, "Kind_0")
	var all := editor.shown_cards()
	t.check(all.size() == DeckEditorView.collection(player).size(), "%s: All shows every card" % player.id)
	var groups := all.map(func(c: CardData) -> int: return 2 - DeckGroups.group_of(c))
	var in_order := groups.duplicate()
	in_order.sort()
	t.check(groups == in_order, "%s: heroes, then items, then cards" % player.id)
	var spells := func() -> Array:
		return editor.shown_cards().filter(func(c: CardData) -> bool: return DeckGroups.group_of(c) == DeckGroups.Group.CARDS)
	var keys := {
		"cost": func(c: CardData) -> Variant: return c.cost,
		"name": func(c: CardData) -> Variant: return c.display_name,
		"element": func(c: CardData) -> Variant: return (CardData.ELEMENTS.find(c.element) + CardData.ELEMENTS.size() + 1) % (CardData.ELEMENTS.size() + 1),
		"rarity": func(c: CardData) -> Variant: return UiKit.RARITY_GRADE[c.rarity] if UiKit.has_rarity(c) else 0,
	}
	for key: String in DeckEditorView.SORTS:
		var button := editor.find_child("Sort_%s" % key, true, false) as Button
		if DeckEditorView.sort_key != key:
			button.pressed.emit()
		var up: Array = spells.call().map(keys[key])
		var sorted := up.duplicate()
		sorted.sort()
		t.check(up == sorted and button.text.ends_with("▲"), "%s: sorted by %s" % [player.id, key])
		button.pressed.emit()
		var down: Array = spells.call().map(keys[key])
		sorted.reverse()
		t.check(down == sorted and button.text.ends_with("▼"), "%s: again reverses %s" % [player.id, key])
	var next := DeckEditorView.new().setup(player, _save.starting_deck(player))
	t.check(DeckEditorView.sort_key == "rarity" and DeckEditorView.sort_reversed, "the sort stays for the session")
	next.free()
	await t.process_frame
	editor.set_sort("cost")


func _test_filters(editor: DeckEditorView) -> void:
	var all := editor.shown_cards()
	_press(editor, "Element_%d" % CardData.Element.FIRE)
	_press(editor, "Element_%d" % CardData.Element.WATER)
	var two := editor.shown_cards()
	t.check(not two.is_empty() and two.all(func(c: CardData) -> bool: return c.element in [CardData.Element.FIRE, CardData.Element.WATER]), "two elements at once")
	_press(editor, "Element_%d" % CardData.Element.FIRE)
	_press(editor, "Element_%d" % CardData.Element.WATER)
	t.check(editor.shown_cards() == all, "no element shows all")
	for group: int in [1, 2, 3, 4]:
		_press(editor, "Group_%d" % group)
		t.check(editor.shown_cards().all(func(c: CardData) -> bool: return c.is_castable() and UiKit.spell_group_of(c) == group), "only spell group %d" % group)
	_press(editor, "Group_4")
	t.check(editor.shown_cards() == all, "the active group again shows all")
	for i in [1, 2, 3]:
		_press(editor, "Kind_%d" % i)
		var group: int = [DeckGroups.Group.HEROES, DeckGroups.Group.SKILLS, DeckGroups.Group.CARDS][i - 1]
		t.check(not editor.shown_cards().is_empty() and editor.shown_cards().all(func(c: CardData) -> bool: return DeckGroups.group_of(c) == group), "the kind tab %d" % i)
	_press(editor, "Kind_0")
	t.check(editor.shown_cards() == all, "All shows all")


func _test_deck(editor: DeckEditorView, player: PlayerClassData) -> void:
	editor.set_deck(_save.starting_deck(player))
	var save := editor.find_child("Save", true, false) as Button
	var card: CardData = editor.deck.filter(func(c: CardData) -> bool: return c.is_castable() and not player.own_cards.has(c))[0]
	var tile := editor.find_child("Card_%s" % card.id, true, false) as Control
	var before := editor.deck.count(card)
	_press(tile, "Minus")
	t.check(editor.deck.count(card) == before - 1 and save.disabled, "%s: the minus takes one out, the deck is not complete" % player.id)
	t.check((editor.find_child("DeckCount", true, false) as Label).text == "Deck %d/%d" % [player.deck_size() - 1, player.deck_size()], "and the count says so")
	_click(editor, card)
	t.check(editor.deck.count(card) == before and not save.disabled, "a click adds it again")
	t.check(tile == editor.find_child("Card_%s" % card.id, true, false), "the cards are not built again")
	t.check((tile.get_node("Rim") as Control).visible
			and (tile.get_node("Count").get_child(0) as Label).text == "%d/%d" % [before, DeckGroups.limit(player, card)], "rim and count on a card in the deck")

	var limit := DeckGroups.limit(player, card)
	editor.set_deck(player.own_cards.duplicate())
	for i in limit + 1:
		_click(editor, card)
	t.check(editor.deck.count(card) == limit, "no more than %d copies" % limit)
	t.check((editor.find_child("Notice", true, false) as Label).text == _db.library.copy_refusal(card, player), "the refusal is said in words")
	t.check(not (tile.get_node("View") as CardView).dimmed, "a card in the deck stays bright at its limit")
	(editor.find_child("Row_%s" % card.id, true, false) as Button).pressed.emit()
	t.check(editor.deck.count(card) == limit - 1, "a click on the row takes one out")

	if player.hero_limit == 1:
		editor.set_deck(_save.starting_deck(player))
		var other: CardData = DeckEditorView.collection(player).filter(func(c: CardData) -> bool:
			return ContentLibrary.is_hero(c) and not editor.deck.has(c))[0]
		_click(editor, other)
		t.check(editor.deck.has(other) and ContentLibrary.hero_count(editor.deck) == 1 and editor.deck.size() == player.deck_size(), "another hero takes its place")

	# A full list of different cards; 13 rows of David fit without scrolling.
	var deck: Array[CardData] = player.own_cards.duplicate()
	for found: CardData in DeckEditorView.collection(player):
		if deck.size() < player.deck_size() and not deck.has(found) and DeckGroups.refusal(deck, player, found) == "" \
				and not ContentLibrary.over_limit(deck, found, player):
			deck.append(found)
	editor.set_deck(deck)
	await t.process_frame
	await t.process_frame
	var list := editor.find_child("DeckList", true, false) as ScrollContainer
	var rows := list.get_child(0) as Control
	if player.hero_limit == 1:
		t.check(rows.size.y <= list.size.y, "%s: the whole deck shows at once: %f in %f" % [player.id, rows.size.y, list.size.y])
	await _test_layout(editor, "%s with a long list" % player.id)
	var row := rows.get_child(0) as Button
	row.mouse_entered.emit()
	var preview := editor.find_child("Preview", true, false) as Control
	t.check(preview != null and SCREEN.encloses(preview.get_global_rect()), "hovering a row shows the card large")
	row.mouse_exited.emit()
	t.check(editor.find_child("Preview", true, false) == null, "and it goes away")
	editor.set_deck(_save.starting_deck(player))


func _test_scroll_and_typing(editor: DeckEditorView) -> void:
	var scroll := editor.find_child("Collection", true, false) as ScrollContainer
	await t.process_frame
	scroll.scroll_vertical = 300
	var at := scroll.scroll_vertical
	var card: CardData = editor.deck.filter(func(c: CardData) -> bool: return c.is_castable() and not editor.player_class.own_cards.has(c))[0]
	editor.remove(card)
	editor.add(card)
	editor.set_sort("name")
	editor.set_sort("cost")
	editor.toggle_element(CardData.Element.FIRE)
	editor.toggle_element(CardData.Element.FIRE)
	await t.process_frame
	t.check(at > 0 and scroll.scroll_vertical == at, "adding, sorting and filtering keep the scroll place: %d, %d" % [at, scroll.scroll_vertical])
	var search := editor.find_child("Search", true, false) as LineEdit
	search.grab_focus()
	search.text = "fire"
	search.text_changed.emit("fire")
	t.check(editor.query == "fire" and search.has_focus() and search == editor.find_child("Search", true, false), "typing keeps the focus")
	editor.set_query("")


func _test_locked(editor: DeckEditorView, player: PlayerClassData) -> void:
	_save.gems = 0
	_save.unlocked_cards = PackedStringArray()
	_save.set_ignore_locks(false)
	var shown := editor.shown_cards()
	var locked := shown.map(func(c: CardData) -> bool: return not DeckEditorView.usable(c, player))
	var in_order := locked.duplicate()
	in_order.sort()
	t.check(locked.has(true) and locked == in_order, "%s: locked cards last" % player.id)
	var card: CardData = shown.filter(func(c: CardData) -> bool:
		return not DeckEditorView.usable(c, player) and _save.can_buy(c))[0]
	var tile := editor.find_child("Card_%s" % card.id, true, false)
	t.check((tile.get_node("Padlock") as Control).visible and (tile.get_node("View") as CardView).dimmed, "a locked card is dim with a padlock")
	_click(editor, card)
	var buy := editor.find_child("Unlock", true, false) as Button
	t.check(not editor.deck.has(card) and buy != null and buy.disabled, "it opens the popup; no gems, no unlock")
	_press(editor, "ClosePopup")
	_save.gems = card.unlock_cost_gems
	_click(editor, card)
	_press(editor, "Unlock")
	t.check(editor.find_child("LockedPopup", true, false) == null and not (tile.get_node("Padlock") as Control).visible, "gems open it at once")
	_save.set_ignore_locks(true)


func _test_setup(player: PlayerClassData) -> void:
	_save.last_class = String(player.id)
	var screen: Control = await _open("res://scenes/screens/player_setup.tscn")
	screen.show_tab(1)
	await t.process_frame
	await _test_layout(screen.editor, "%s, setup" % player.id)
	t.check(screen.find_child("Done", true, false) != null and not (screen.find_child("Tab_0", true, false) as Control).is_visible_in_tree()
			and screen.find_child("Class_%s" % player.id, true, false) == null, "%s: no tabs or Player tabs over the editor" % player.id)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	t.root.push_input(esc)
	await t.process_frame
	t.check(screen.editor == null and screen.tab == 0 and (screen.find_child("Tab_0", true, false) as Control).is_visible_in_tree(), "Esc goes back to the setup")
	await _close(screen)


func _test_builder_leaving() -> void:
	var player: PlayerClassData = _db.all_classes()[0]
	_save.saved_decks = {}
	_save.last_class = String(player.id)
	var builder: Control = await _open("res://scenes/screens/deck_builder.tscn")
	var editor: DeckEditorView = builder.editor
	var card: CardData = editor.deck.filter(func(c: CardData) -> bool: return c.is_castable() and not player.own_cards.has(c))[0]
	editor.remove(card)
	_press(builder, "Leave")
	t.check(builder.find_child("LeaveDialog", true, false) != null, "leaving with changes asks first")
	t.check(_save.get_deck(player).count(card) == editor.deck.count(card) + 1, "nothing is saved without Save deck")
	await _close(builder)


func _click(editor: DeckEditorView, card: CardData) -> void:
	(editor.find_child("Card_%s" % card.id, true, false).get_node("View") as CardView).pressed.emit()


func _press(node: Node, child: String) -> void:
	t.check(t._press(node, child), "button %s can be pressed" % child)
