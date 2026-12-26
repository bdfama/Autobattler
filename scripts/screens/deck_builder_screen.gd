extends Control
## Build the starting deck from unlocked cards. Click a card to add it, click a deck row or its "−" to remove it.

const FILTERS: Array[String] = ["All", "Nature heroes", "Mech heroes", "Skills", "Spells"]

## Sub-filters under "Spells"; index = CardData.SpellGroup (0 = all).
const GROUPS: Array[String] = ["All spells", "Damage", "Healing", "Buffs", "Debuffs"]

var deck: Array[CardData] = []
var player_class: PlayerClassData
var _root: Control
var _list_scroll_value: int = 0
## Why the last click did nothing (deck full, copy limit). Cleared by the next change.
var _notice: String = ""
## Which cards the collection shows (one of FILTERS).
var _filter: String = "All"
var _group: CardData.SpellGroup = CardData.SpellGroup.NONE
## -1 = every element.
var _element: int = -1
## The collection is built once; filters and deck changes only update these.
var _views: Dictionary = {} ## CardData -> CardView
var _class_tabs: Array[Button] = []
var _filter_tabs: Array[Button] = []
var _group_tabs: Array[Button] = []
var _sub_filters: HBoxContainer
var _scroll: ScrollContainer
## Words the shown cards must have, in the collection and in the deck list.
var _query: String = ""


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_build_collection()
	_select_class(CardDB.get_class_data(StringName(SaveManager.last_class)))


func _select_class(p_class: PlayerClassData) -> void:
	PlayerClassData.viewed = p_class
	player_class = p_class
	deck = SaveManager.get_deck(player_class)
	_list_scroll_value = 0
	_notice = ""
	_apply_filter()
	_build()


## Heroes, then skills, then spells; each by cost, then name.
static func sorted_cards(cards: Array) -> Array:
	var rank := func(c: CardData) -> int:
		return 0 if c.kind == CardData.Kind.HERO else (1 if c.is_gear() else 2)
	var out := cards.duplicate()
	out.sort_custom(func(a: CardData, b: CardData) -> bool:
		if rank.call(a) != rank.call(b):
			return rank.call(a) < rank.call(b)
		return a.cost < b.cost if a.cost != b.cost else a.display_name < b.display_name)
	return out


func _build_collection() -> void:
	var top := HBoxContainer.new()
	top.position = Vector2(24, 12)
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	top.add_child(UiKit.label("Build deck", 32, UiKit.GOLD))
	for other in CardDB.all_classes():
		var tab := UiKit.button(other.display_name, _switch_class.bind(other), 140)
		tab.toggle_mode = true
		tab.set_meta("class", other)
		tab.tooltip_text = "Edit the %s deck" % other.display_name
		top.add_child(tab)
		_class_tabs.append(tab)

	var filters := HBoxContainer.new()
	filters.position = Vector2(24, 66)
	filters.add_theme_constant_override("separation", 8)
	add_child(filters)
	for filter in FILTERS:
		var tab := _tab(filter, _set_filter.bind(filter), 118)
		filters.add_child(tab)
		_filter_tabs.append(tab)

	filters.add_child(DeckShare.search_field("", 210, _set_query))

	_sub_filters = HBoxContainer.new()
	_sub_filters.name = "SpellFilters"
	_sub_filters.position = Vector2(24, 108)
	_sub_filters.add_theme_constant_override("separation", 8)
	add_child(_sub_filters)
	for i in GROUPS.size():
		var tab := _tab(GROUPS[i], _set_group.bind(i), 110)
		_sub_filters.add_child(tab)
		_group_tabs.append(tab)
	var elements := OptionButton.new()
	elements.name = "Element"
	elements.custom_minimum_size.x = 180
	elements.add_item("All elements")
	for element: int in CardData.Element.values():
		elements.add_item(CardData.element_name(element))
	elements.item_selected.connect(func(index: int) -> void: _set_element(index - 1))
	_sub_filters.add_child(elements)

	_scroll = ScrollContainer.new()
	_scroll.name = "Collection"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_scroll.add_child(grid)
	for card: CardData in sorted_cards(_collection_cards()):
		var view := CardView.new().setup(card, 1, true, true)
		view.pressed.connect(_add.bind(card))
		grid.add_child(view)
		_views[card] = view


## Every unlocked card, plus the locked ones a class starts with (_shown keeps those to that class).
func _collection_cards() -> Array:
	var cards: Array = CardDB.unlocked_cards()
	for other in CardDB.all_classes():
		for card: CardData in other.starting_deck:
			if not cards.has(card):
				cards.append(card)
	return cards


func _tab(text: String, on_pressed: Callable, width: int) -> Button:
	var tab := UiKit.button(text, on_pressed, width)
	tab.custom_minimum_size.y = 0
	tab.toggle_mode = true
	return tab


## Shows the cards of the chosen filters and places the scroll area under the tabs.
func _apply_filter() -> void:
	for i in FILTERS.size():
		_filter_tabs[i].set_pressed_no_signal(FILTERS[i] == _filter)
	for i in _group_tabs.size():
		_group_tabs[i].set_pressed_no_signal(i == _group)
	_sub_filters.visible = _filter == "Spells"
	var top := 150.0 if _sub_filters.visible else 108.0
	_scroll.position = Vector2(24, top)
	_scroll.size = Vector2(900, 704 - top)
	for card: CardData in _views:
		(_views[card] as CardView).visible = _shown(card)


## Updates what depends on the deck: class tabs, card states and the deck panel.
func _build() -> void:
	if _root != null:
		var old_list := _root.find_child("DeckList", true, false) as ScrollContainer
		if old_list != null:
			_list_scroll_value = old_list.scroll_vertical
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	for tab in _class_tabs:
		tab.set_pressed_no_signal(tab.get_meta("class") == player_class)
	for card: CardData in _views:
		var view: CardView = _views[card]
		var count := deck.count(card)
		var limit := DeckGroups.limit(player_class, card)
		view.dimmed = count >= limit
		view.tooltip_text = "In deck: %d/%d. Click to add." % [count, limit]
		if count < limit and ContentLibrary.over_limit(deck, card, player_class):
			view.tooltip_text = "Click to make this your %s." % ("item" if card.is_gear() else "hero")

	var side := VBoxContainer.new()
	side.position = Vector2(932, 20)
	side.custom_minimum_size = Vector2(330, 0)
	side.add_theme_constant_override("separation", 4)
	_root.add_child(side)
	var error := CardDB.library.validate_deck(deck, player_class)
	side.add_child(UiKit.label("%s deck  %d/%d" % [player_class.display_name, deck.size(), player_class.deck_size()], 24, UiKit.GOLD if error == "" else Color("ff8a8a")))
	var totals := HBoxContainer.new()
	totals.name = "Counts"
	totals.add_theme_constant_override("separation", 14)
	side.add_child(totals)
	for group: DeckGroups.Group in DeckGroups.Group.values():
		var total := UiKit.label(DeckGroups.text(deck, group, player_class), 16, UiKit.INK)
		total.name = "Total_%d" % group
		totals.add_child(total)
	var counts := {}
	for card in deck:
		counts[card] = counts.get(card, 0) + 1
	var list_scroll := ScrollContainer.new()
	list_scroll.name = "DeckList"
	list_scroll.custom_minimum_size = Vector2(340, 372)
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(list_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(list)
	var sorted: Array = counts.keys().filter(func(c: CardData) -> bool: return DeckShare.matches(c, _query))
	sorted.sort_custom(func(a: CardData, b: CardData) -> bool:
		if DeckGroups.is_own(player_class, a) != DeckGroups.is_own(player_class, b):
			return DeckGroups.is_own(player_class, a)
		return a.kind < b.kind if a.kind != b.kind else a.display_name < b.display_name)
	if sorted.is_empty() and _query != "":
		list.add_child(UiKit.label("Nothing in your deck has this.", 16, UiKit.MUTED))
	for card: CardData in sorted:
		var row := Button.new()
		# Gear and heroes cost no energy.
		var cost := "" if card.is_gear() or (card.kind == CardData.Kind.HERO and not card.is_totem()) else ", %d" % card.cost
		row.text = "%dx  %s  (%s%s)" % [counts[card], card.display_name, CardData.kind_name(card.kind), cost]
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.tooltip_text = "Click to remove one"
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.clip_text = true
		row.pressed.connect(_remove.bind(card))
		if DeckGroups.is_own(player_class, card):
			row.text = "%dx  %s  (your own)" % [counts[card], card.display_name]
			row.tooltip_text = DeckGroups.OWN_NOTE
			row.name = "Own_%s" % card.id
			list.add_child(row)
			continue
		var minus := UiKit.button("−", _remove.bind(card), 40)
		minus.name = "Remove"
		minus.custom_minimum_size.y = 0
		minus.tooltip_text = "Remove one %s" % card.display_name
		var line := HBoxContainer.new()
		line.add_child(row)
		line.add_child(minus)
		list.add_child(line)
	list_scroll.set_deferred("scroll_vertical", _list_scroll_value)
	var status := _notice if _notice != "" else error
	var message := UiKit.label(status, 14, UiKit.WORSE if error != "" else UiKit.INK)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.visible = status != ""
	side.add_child(message)
	var bar := DeckCodeBar.new().setup(deck, player_class, 340)
	bar.copied.connect(func(text: String) -> void:
		_notice = text
		_build())
	bar.pasted.connect(paste_code)
	side.add_child(bar)
	var save := UiKit.primary_button("Save deck", _save, 340)
	save.disabled = error != ""
	side.add_child(save)
	var shelf := UiKit.button("My decks", _open_shelf, 340)
	shelf.name = "MyDecks"
	shelf.tooltip_text = "Keep this deck under a name, or load one you kept."
	side.add_child(shelf)
	if player_class.hero_limit == 1:
		_add_helper(side, shelf)
	side.add_child(UiKit.button("Back", _back, 340))


func _set_filter(filter: String) -> void:
	_filter = filter
	_refilter()


func _set_group(group: int) -> void:
	_group = group as CardData.SpellGroup
	_refilter()


func _set_query(query: String) -> void:
	_query = query
	_refilter()
	_build()


## A loaded deck only counts after "Save deck", like every change here.
func _open_shelf() -> void:
	DeckShelf.open(self, player_class, deck, _load_deck)


func _load_deck(loaded: Array[CardData], text: String) -> void:
	deck = loaded
	_notice = text
	_build()


## "Help me build" shares the row of "My decks".
func _add_helper(side: VBoxContainer, shelf: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	side.add_child(row)
	side.move_child(row, shelf.get_index())
	shelf.reparent(row)
	var helper := UiKit.button("Help me build", func() -> void: DeckHelperView.open(self, player_class, _load_deck), 166)
	helper.name = "HelpMeBuild"
	helper.tooltip_text = "Build a deck in three steps: hero, item, starter cards."
	shelf.custom_minimum_size.x = 166
	row.add_child(helper)


## Puts the deck of the code in the editor; it only counts after "Save deck".
func paste_code(text: String) -> void:
	var made := DeckShare.read(text)
	if made["ok"]:
		if made["player_class"] != player_class:
			_switch_class(made["player_class"])
		deck = made["deck"]
	_notice = made["notice"]
	_build()


func _set_element(element: int) -> void:
	_element = element
	_refilter()


func _refilter() -> void:
	_apply_filter()
	_scroll.set_deferred("scroll_vertical", 0)


func _shown(card: CardData) -> bool:
	if not card.fits_class(player_class.id) or not DeckShare.matches(card, _query) \
			or not SaveManager.can_use_in_deck(card, player_class):
		return false
	match _filter:
		"Nature heroes":
			return card.kind == CardData.Kind.HERO and card.unit.hero_type == UnitData.HeroType.NATURE
		"Mech heroes":
			return card.kind == CardData.Kind.HERO and card.unit.hero_type == UnitData.HeroType.MECH
		"Skills":
			return card.is_gear()
		"Spells":
			return card.is_castable() \
				and (_group == CardData.SpellGroup.NONE or UiKit.spell_group_of(card) == _group) \
				and (_element < 0 or card.element == _element)
	return true


func _add(card: CardData) -> void:
	_notice = DeckGroups.refusal(deck, player_class, card)
	if _notice == "":
		DeckGroups.add(deck, player_class, card)
	_build()


func _remove(card: CardData) -> void:
	if DeckGroups.is_own(player_class, card):
		return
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
	var error := CardDB.library.validate_deck(deck, player_class)
	column.add_child(UiKit.title("Deck not saved"))
	var reason := error if error != "" else "Your changes are not saved yet."
	for text: String in [reason, "Leaving keeps your last saved deck."]:
		var label := UiKit.label(text, 18, UiKit.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	if error == "":
		column.add_child(UiKit.primary_button("Save and leave", _save, 320))
	column.add_child(UiKit.button("Keep editing", overlay.queue_free, 320))
	column.add_child(UiKit.button("Leave without saving", func() -> void: EventBus.go_to("main_menu"), 320))


func _save() -> void:
	SaveManager.set_deck(player_class, deck)
	EventBus.go_to("main_menu")


func _switch_class(other: PlayerClassData) -> void:
	SaveManager.set_last_class(other)
	_select_class(other)
