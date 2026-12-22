extends Control
## Build the starting deck from unlocked cards. Click a card to add it, click a deck row to remove it.

var deck: Array[CardData] = []
var player_class: PlayerClassData
var _root: Control
var _scroll_value: int = 0


func _ready() -> void:
	_select_class(CardDB.get_class_data(StringName(SaveManager.last_class)))


func _select_class(p_class: PlayerClassData) -> void:
	player_class = p_class
	deck = SaveManager.get_deck(player_class)
	_scroll_value = 0
	_build()


func _build() -> void:
	if _root != null:
		var old_scroll := _root.find_child("Collection", true, false) as ScrollContainer
		if old_scroll != null:
			_scroll_value = old_scroll.scroll_vertical
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var rules := CardDB.rules

	var top := HBoxContainer.new()
	top.position = Vector2(24, 12)
	top.add_theme_constant_override("separation", 12)
	_root.add_child(top)
	top.add_child(UiKit.label("Build deck", 32, UiKit.GOLD))
	for other in CardDB.all_classes():
		var tab := UiKit.button(other.display_name, _switch_class.bind(other), 140)
		tab.toggle_mode = true
		tab.button_pressed = other == player_class
		tab.tooltip_text = "Edit the %s deck" % other.display_name
		top.add_child(tab)

	var scroll := ScrollContainer.new()
	scroll.name = "Collection"
	scroll.position = Vector2(24, 72)
	scroll.size = Vector2(900, 632)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for card in CardDB.unlocked_cards():
		var view := CardView.new().setup(card, 1, true, true)
		var count := deck.count(card)
		var limit := rules.max_spell_copies if card.is_castable() else 1
		if count >= limit:
			view.dimmed = true
		view.tooltip_text += "\nIn deck: %d/%d" % [count, limit]
		view.pressed.connect(_add.bind(card))
		grid.add_child(view)
	scroll.scroll_vertical = _scroll_value

	var side := VBoxContainer.new()
	side.position = Vector2(932, 20)
	side.custom_minimum_size = Vector2(330, 0)
	side.add_theme_constant_override("separation", 4)
	_root.add_child(side)
	var error := CardDB.library.validate_deck(deck)
	side.add_child(UiKit.label("%s deck %d/%d" % [player_class.display_name, deck.size(), rules.deck_size], 24, UiKit.GOLD if error == "" else Color("ff8a8a")))
	var counts := {}
	for card in deck:
		counts[card] = counts.get(card, 0) + 1
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(340, 470)
	side.add_child(list_scroll)
	var list := VBoxContainer.new()
	list_scroll.add_child(list)
	var sorted: Array = counts.keys()
	sorted.sort_custom(func(a: CardData, b: CardData) -> bool:
		return a.kind < b.kind if a.kind != b.kind else a.display_name < b.display_name)
	for card: CardData in sorted:
		var row := Button.new()
		var cost := "" if card.is_gear() else ", %d" % card.cost # Gear is free to equip.
		row.text = "%dx  %s  (%s%s)" % [counts[card], card.display_name, CardData.kind_name(card.kind), cost]
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.tooltip_text = "Click to remove one"
		row.pressed.connect(_remove.bind(card))
		list.add_child(row)
	var message := UiKit.label(error if error != "" else "Deck is ready.", 14, Color("ff8a8a") if error != "" else Color("7fd69c"))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(message)
	var save := UiKit.button("Save deck", _save, 340)
	save.disabled = error != ""
	side.add_child(save)
	side.add_child(UiKit.button("Reset to starter deck", func() -> void:
		deck = SaveManager.starting_deck(player_class)
		_build(), 340))
	side.add_child(UiKit.button("Back", func() -> void: EventBus.go_to("main_menu"), 340))


func _add(card: CardData) -> void:
	var limit := CardDB.rules.max_spell_copies if card.is_castable() else 1
	if deck.count(card) < limit and deck.size() < CardDB.rules.deck_size:
		deck.append(card)
		_build()


func _remove(card: CardData) -> void:
	deck.erase(card)
	_build()


func _save() -> void:
	SaveManager.set_deck(player_class, deck)
	EventBus.go_to("main_menu")


func _switch_class(other: PlayerClassData) -> void:
	SaveManager.set_last_class(other)
	_select_class(other)
