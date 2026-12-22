extends Control
## Build the starting deck from unlocked cards. Click a card to add it, click a deck row or its "−" to remove it.

const FILTERS: Array[String] = ["All", "Nature heroes", "Mech heroes", "Skills", "Spells"]

var deck: Array[CardData] = []
var player_class: PlayerClassData
var _root: Control
var _scroll_value: int = 0
var _list_scroll_value: int = 0
## Why the last click did nothing (deck full, copy limit). Cleared by the next change.
var _notice: String = ""
## Which cards the collection shows (one of FILTERS).
var _filter: String = "All"


func _ready() -> void:
	_select_class(CardDB.get_class_data(StringName(SaveManager.last_class)))


func _select_class(p_class: PlayerClassData) -> void:
	player_class = p_class
	deck = SaveManager.get_deck(player_class)
	_scroll_value = 0
	_list_scroll_value = 0
	_notice = ""
	_build()


func _build() -> void:
	if _root != null:
		var old_scroll := _root.find_child("Collection", true, false) as ScrollContainer
		if old_scroll != null:
			_scroll_value = old_scroll.scroll_vertical
		var old_list := _root.find_child("DeckList", true, false) as ScrollContainer
		if old_list != null:
			_list_scroll_value = old_list.scroll_vertical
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

	var filters := HBoxContainer.new()
	filters.position = Vector2(24, 66)
	filters.add_theme_constant_override("separation", 8)
	_root.add_child(filters)
	for filter in FILTERS:
		var tab := UiKit.button(filter, _set_filter.bind(filter), 130)
		tab.custom_minimum_size.y = 0
		tab.add_theme_font_size_override("font_size", 15)
		tab.toggle_mode = true
		tab.button_pressed = filter == _filter
		filters.add_child(tab)

	var scroll := ScrollContainer.new()
	scroll.name = "Collection"
	scroll.position = Vector2(24, 108)
	scroll.size = Vector2(900, 596)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for card in CardDB.unlocked_cards():
		if not _shown(card):
			continue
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
	var hint := UiKit.label("Click a card to add it, click − to remove it", 14, UiKit.MUTED)
	side.add_child(hint)
	var list_scroll := ScrollContainer.new()
	list_scroll.name = "DeckList"
	list_scroll.custom_minimum_size = Vector2(340, 440)
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(list_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.clip_text = true
		row.pressed.connect(_remove.bind(card))
		var minus := UiKit.button("−", _remove.bind(card), 40)
		minus.name = "Remove"
		minus.custom_minimum_size.y = 0
		minus.tooltip_text = "Remove one %s" % card.display_name
		var line := HBoxContainer.new()
		line.add_child(row)
		line.add_child(minus)
		list.add_child(line)
	list_scroll.set_deferred("scroll_vertical", _list_scroll_value)
	var status := _notice if _notice != "" else (error if error != "" else "Deck is ready.")
	var message := UiKit.label(status, 14, Color("ff8a8a") if error != "" or _notice != "" else Color("7fd69c"))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(message)
	var save := UiKit.button("Save deck", _save, 340)
	save.disabled = error != ""
	side.add_child(save)
	side.add_child(UiKit.button("Reset to starter deck", func() -> void:
		deck = SaveManager.starting_deck(player_class)
		_build(), 340))
	side.add_child(UiKit.button("Back", _back, 340))


func _set_filter(filter: String) -> void:
	_filter = filter
	_build()
	(_root.find_child("Collection", true, false) as ScrollContainer).set_deferred("scroll_vertical", 0)


func _shown(card: CardData) -> bool:
	match _filter:
		"Nature heroes":
			return card.kind == CardData.Kind.HERO and card.unit.hero_type == UnitData.HeroType.NATURE
		"Mech heroes":
			return card.kind == CardData.Kind.HERO and card.unit.hero_type == UnitData.HeroType.MECH
		"Skills":
			return card.is_gear()
		"Spells":
			return card.is_castable()
	return true


func _add(card: CardData) -> void:
	var limit := CardDB.rules.max_spell_copies if card.is_castable() else 1
	if deck.count(card) >= limit:
		_notice = "%s: at most %d in a deck." % [card.display_name, limit]
	elif deck.size() >= CardDB.rules.deck_size:
		_notice = "Deck is full. Click − to remove a card first."
	else:
		deck.append(card)
		_notice = ""
	_build()


func _remove(card: CardData) -> void:
	deck.erase(card)
	_notice = ""
	_build()


## Leaving keeps the last saved deck, so ask first when there are changes to lose.
func _back() -> void:
	if _has_changes():
		_confirm_leave()
	else:
		EventBus.go_to("main_menu")


func _has_changes() -> bool:
	var ids := func(cards: Array[CardData]) -> Array:
		var out := cards.map(func(c: CardData) -> String: return String(c.id))
		out.sort()
		return out
	return ids.call(deck) != ids.call(SaveManager.get_deck(player_class))


func _confirm_leave() -> void:
	var overlay := ColorRect.new()
	overlay.name = "LeaveDialog"
	overlay.color = Color(0, 0, 0, 0.8)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(overlay)
	var column := UiKit.centered_column(overlay)
	var error := CardDB.library.validate_deck(deck)
	column.add_child(UiKit.title("Deck not saved"))
	var reason := error if error != "" else "Your changes are not saved yet."
	for text: String in [reason, "Leaving keeps your last saved deck."]:
		var label := UiKit.label(text, 18, UiKit.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	if error == "":
		column.add_child(UiKit.button("Save and leave", _save, 320))
	column.add_child(UiKit.button("Keep editing", overlay.queue_free, 320))
	column.add_child(UiKit.button("Leave without saving", func() -> void: EventBus.go_to("main_menu"), 320))


func _save() -> void:
	SaveManager.set_deck(player_class, deck)
	EventBus.go_to("main_menu")


func _switch_class(other: PlayerClassData) -> void:
	SaveManager.set_last_class(other)
	_select_class(other)
