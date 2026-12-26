class_name DeckEditorView
extends Control
## The one deck editor (Deck tab of the Player setup and "Build deck" in the main menu): big cards
## with filters and sorting at the left, the deck at the right. The grid is built once per Player;
## adding, filtering and sorting only change, show and move what is there.
## The screen adds its own buttons with `add_action` and listens to `deck_changed`.

signal deck_changed
## A tab of the other Player was pressed (only with class tabs).
signal class_chosen(player_class: PlayerClassData)
## A pasted code of another Player; `made` as DeckShare.read gives it.
signal other_class_pasted(made: Dictionary)

const SORTS: Array[String] = ["cost", "name", "element", "rarity"]
const GROUP_NAMES: Array[String] = ["Damage", "Healing", "Buffs", "Debuffs"] ## CardData.SpellGroup 1..4.
const CARD_WIDTH := 168.0
const CARD_SIZE := Vector2(CARD_WIDTH, CARD_WIDTH * 1.5)
## The count and the "−" hang a little under the card.
const TILE := Vector2(CARD_WIDTH, CARD_WIDTH * 1.5 + 14.0)
const COLUMNS := 5
const GRID := Rect2(16, 124, 912, 590)
const SIDE := Rect2(940, 8, 326, 704)
const SIDE_WIDTH := 306.0
const ROW_HEIGHT := 32.0
const RED := Color("ff8a8a")
## The head in each big picture (PlayerClassData.big_art).
const HEADS := {&"warrior": Rect2(136, 2, 116, 116), &"mage": Rect2(130, 56, 120, 120)}

## Kept for the whole session.
static var sort_key: String = "cost"
static var sort_reversed: bool = false

var player_class: PlayerClassData
var deck: Array[CardData] = []
## Words the shown cards must have.
var query: String = ""
## What the last click, copy or paste did.
var notice: String = ""
## -1 = all, else DeckGroups.Group. It opens on the cards: most of a deck.
var _kind: int = DeckGroups.Group.CARDS
var _elements: Array[CardData.Element] = []
var _group: CardData.SpellGroup = CardData.SpellGroup.NONE
var _refused: bool = false
var _class_tabs: bool = false
var _actions: Array[Button] = []
var _needs_valid: Array[Button] = []
var _tiles: Dictionary = {} ## CardData -> Control
var _top: Control
var _grid: GridContainer
var _empty: Label
var _count: Label
var _list: VBoxContainer
var _note: Label
var _code_box: Control
var _button_row: HBoxContainer
var _action_row: HBoxContainer
var _search: LineEdit
var _preview: Control


func setup(p_class: PlayerClassData, p_deck: Array[CardData], class_tabs: bool = false) -> DeckEditorView:
	name = "DeckEditor"
	player_class = p_class
	deck = p_deck
	_class_tabs = class_tabs
	size = Vector2(1280, 720)
	TealTheme.install()
	ScreenBackdrop.add_to(self)
	_top = Control.new()
	_top.name = "Top"
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)
	_build_filters()
	_build_grid_area()
	_build_side()
	SaveManager.locks_changed.connect(_on_locks_changed)
	_build_class()
	return self


## Every card a deck of this class could ever hold, locked ones included.
static func collection(p_class: PlayerClassData) -> Array:
	return CardDB.all_cards().filter(func(c: CardData) -> bool: return c.kind != CardData.Kind.CURSE and c.fits_class(p_class.id))


static func usable(card: CardData, p_class: PlayerClassData) -> bool:
	return DeckGroups.is_own(p_class, card) or SaveManager.can_use_in_deck(card, p_class)


## A button of the screen, below the deck. `needs_valid`: off while the deck is not complete.
func add_action(button: Button, needs_valid: bool = false) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 46)
	_action_row.add_child(button)
	_actions.append(button)
	if needs_valid:
		_needs_valid.append(button)
	_sync()


## Another Player: the cards are built again.
func set_class(p_class: PlayerClassData, p_deck: Array[CardData]) -> void:
	player_class = p_class
	deck = p_deck
	notice = ""
	set_query("")
	_build_class()


func set_deck(cards: Array[CardData]) -> void:
	deck = cards
	_sync()


## A deck from "My decks", "Help me build" or a code.
func load_deck(cards: Array[CardData], text: String) -> void:
	deck = cards
	notice = text
	_refused = false
	set_query("")
	_changed()


func paste_code(text: String) -> void:
	var made := DeckShare.read(text)
	if made["ok"] and made["player_class"] == player_class:
		load_deck(made["deck"], made["notice"])
		return
	notice = made["notice"]
	_refused = not made["ok"]
	if made["ok"]:
		other_class_pasted.emit(made)
	else:
		_sync()


## Says in the deck column why something did not happen.
func refuse(text: String) -> void:
	notice = text
	_refused = true
	_sync()


func add(card: CardData) -> void:
	if not usable(card, player_class):
		_open_locked(card)
		return
	var why := DeckGroups.refusal(deck, player_class, card)
	if why != "":
		refuse(why)
		return
	DeckGroups.add(deck, player_class, card)
	notice = ""
	Sfx.play("card")
	_changed()


func remove(card: CardData) -> void:
	if DeckGroups.is_own(player_class, card):
		refuse("%s: %s." % [card.display_name, DeckGroups.OWN_NOTE.to_lower()])
		return
	if not deck.has(card):
		return
	deck.erase(card)
	notice = ""
	Sfx.play("card")
	_changed()


func set_query(text: String) -> void:
	query = text
	if _search.text != text:
		_search.text = text
	_filter()


## -1 = all, else DeckGroups.Group.
func set_kind(kind: int) -> void:
	_kind = kind
	_filter()


func toggle_element(element: CardData.Element) -> void:
	if element in _elements:
		_elements.erase(element)
	else:
		_elements.append(element)
	_filter()


## The active group again shows all.
func toggle_group(group: CardData.SpellGroup) -> void:
	_group = CardData.SpellGroup.NONE if group == _group else group
	_filter()


## The active one again reverses.
func set_sort(key: String) -> void:
	sort_reversed = not sort_reversed if key == sort_key else false
	sort_key = key
	_sort()
	_sync()


## The cards in the grid that pass the filters, in order.
func shown_cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	for tile: Control in _grid.get_children():
		if tile.visible:
			cards.append(tile.get_meta("card"))
	return cards


# --- Building ---


func _build_filters() -> void:
	var row := HBoxContainer.new()
	row.name = "Filters"
	row.position = Vector2(16, 80)
	row.add_theme_constant_override("separation", 3)
	add_child(row)
	for element: CardData.Element in CardData.ELEMENTS:
		var b := _toggle("Element_%d" % element, "", toggle_element.bind(element), 34)
		b.tooltip_text = "Show %s cards" % CardData.element_name(element)
		var picture := MultView.element_icon(element, 22)
		picture.position = Vector2(6, 7)
		picture.size = Vector2(22, 22)
		b.add_child(picture)
		row.add_child(b)
	row.add_child(_gap(9))
	for i in GROUP_NAMES.size():
		var b := _toggle("Group_%d" % (i + 1), GROUP_NAMES[i], toggle_group.bind(i + 1), 0)
		b.tooltip_text = "Show only %s spells" % GROUP_NAMES[i].to_lower().trim_suffix("s")
		row.add_child(b)
	row.add_child(_gap(9))
	var words := UiKit.label("Sort", 17, UiKit.MUTED)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(words)
	row.add_child(_gap(2))
	for key in SORTS:
		var b := _toggle("Sort_%s" % key, key.capitalize(), set_sort.bind(key), 0)
		b.tooltip_text = "Sort by %s; click again to reverse" % key
		row.add_child(b)


func _build_grid_area() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Collection"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.position = GRID.position
	scroll.size = GRID.size
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.name = "Cards"
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 13)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_empty = UiKit.label("No card fits these filters.", 20, UiKit.MUTED)
	_empty.name = "Empty"
	_empty.position = GRID.position + Vector2(0, 40)
	_empty.size = Vector2(GRID.size.x, 30)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_empty)


func _build_side() -> void:
	var panel := Panel.new()
	panel.position = SIDE.position
	panel.size = SIDE.size
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.96), UiKit.TRIM, 2))
	add_child(panel)
	var column := VBoxContainer.new()
	column.name = "Side"
	column.position = SIDE.position + Vector2(10, 10)
	column.size = Vector2(SIDE_WIDTH, SIDE.size.y - 20)
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_count = UiKit.heading("", 24, UiKit.GOLD)
	_count.name = "DeckCount"
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(_count)
	var scroll := ScrollContainer.new()
	scroll.name = "DeckList"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 1)
	scroll.add_child(_list)
	_note = UiKit.label("", 15, UiKit.GOLD)
	_note.name = "Notice"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(SIDE_WIDTH, 36)
	_note.max_lines_visible = 2
	_note.clip_text = true
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(_note)
	_code_box = HBoxContainer.new()
	_code_box.custom_minimum_size.y = 40
	column.add_child(_code_box)
	_button_row = HBoxContainer.new()
	_button_row.add_theme_constant_override("separation", 8)
	column.add_child(_button_row)
	var shelf := UiKit.button("My decks", func() -> void: DeckShelf.open(self, player_class, deck, load_deck), 0)
	shelf.name = "MyDecks"
	shelf.tooltip_text = "Keep this deck under a name, or load one you kept."
	_add_shelf_button(shelf)
	_action_row = HBoxContainer.new()
	_action_row.add_theme_constant_override("separation", 8)
	column.add_child(_action_row)


## Everything that belongs to one Player: the top bar and the cards.
func _build_class() -> void:
	_drop(_top)
	_drop(_grid)
	_tiles.clear()
	_build_top()
	for card: CardData in collection(player_class):
		var tile := _tile(card)
		_tiles[card] = tile
		_grid.add_child(tile)
	_set_helper()
	_sort()
	_filter()
	_sync()


func _add_shelf_button(b: Button) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button_row.add_child(b)


## "Help me build" is only there for a Player with one hero.
func _set_helper() -> void:
	var old := _button_row.get_node_or_null("HelpMeBuild")
	if old != null:
		_button_row.remove_child(old)
		old.queue_free()
	if player_class.hero_limit != 1:
		return
	var helper := UiKit.button("Help me build", func() -> void: DeckHelperView.open(self, player_class, load_deck), 0)
	helper.name = "HelpMeBuild"
	helper.tooltip_text = "Build a deck in three steps: hero, item, starter cards."
	_add_shelf_button(helper)


func _build_top() -> void:
	var frame := Panel.new()
	frame.position = Vector2(16, 6)
	frame.size = Vector2(68, 68)
	frame.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.GOLD, 2))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_child(frame)
	var head := AtlasTexture.new()
	head.atlas = player_class.big_art
	head.region = HEADS.get(player_class.id, Rect2(112, 0, 120, 120))
	var face := TextureRect.new()
	face.name = "Portrait"
	face.texture = head
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.position = Vector2(6, 6)
	face.size = Vector2(56, 56)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(face)
	var row := HBoxContainer.new()
	row.position = Vector2(96, 22)
	row.add_theme_constant_override("separation", 3)
	_top.add_child(row)
	if _class_tabs:
		for other: PlayerClassData in CardDB.all_classes():
			var tab := _toggle("Class_%s" % other.id, other.display_name, func() -> void: class_chosen.emit(other), 82)
			tab.button_pressed = other == player_class
			tab.tooltip_text = "Edit the %s deck" % other.display_name
			row.add_child(tab)
	else:
		var title := UiKit.heading("%s deck" % player_class.display_name, 28, UiKit.GOLD)
		title.name = "Title"
		title.custom_minimum_size.x = 167
		row.add_child(title)
	row.add_child(_gap(10))
	for i in 4:
		var kind: int = [-1, DeckGroups.Group.HEROES, DeckGroups.Group.SKILLS, DeckGroups.Group.CARDS][i]
		var tab := _toggle("Kind_%d" % i, "All", set_kind.bind(kind), 50)
		tab.set_meta("kind", kind)
		row.add_child(tab)
	_search = DeckShare.search_field(query, 268, set_query)
	_search.position = Vector2(GRID.end.x - 268, 20)
	_search.size = Vector2(268, 40)
	_top.add_child(_search)


func _tile(card: CardData) -> Control:
	var tile := Control.new()
	tile.name = "Card_%s" % card.id
	tile.custom_minimum_size = TILE
	tile.set_meta("card", card)
	if not card.is_combat_card(): # No frame of its own: a plate makes it a tile.
		var plate := Panel.new()
		plate.size = CARD_SIZE
		plate.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 1))
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(plate)
	var view := CardView.new()
	view.look = CardLook.for_class(player_class)
	view.width = CARD_WIDTH
	view.setup(card, 1, true)
	view.name = "View"
	view.pressed.connect(add.bind(card))
	tile.add_child(view)
	var rim := DeckParts.gold_rim(CARD_SIZE)
	rim.name = "Rim"
	tile.add_child(rim)
	var lock := DeckParts.padlock(3)
	# Over the picture, clear of the rules text.
	lock.position = Vector2((CARD_WIDTH - lock.size.x) / 2.0, (84.0 if card.is_combat_card() else 40.0) - lock.size.y / 2.0).round()
	tile.add_child(lock)
	var badge := OfferTile.plate(UiKit.OUTLINE, Color("ffd76a"), 5)
	badge.name = "Count"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = Vector2(8, TILE.y - 28)
	badge.add_child(UiKit.heading("", 18, UiKit.GOLD))
	tile.add_child(badge)
	var minus := UiKit.button("−", remove.bind(card), 40)
	minus.name = "Minus"
	minus.focus_mode = Control.FOCUS_NONE
	minus.add_theme_font_size_override("font_size", 28)
	minus.tooltip_text = "Take one %s out" % card.display_name
	minus.custom_minimum_size = Vector2(40, 30)
	minus.position = Vector2(CARD_WIDTH - 48, TILE.y - 30)
	minus.size = Vector2(40, 30)
	tile.add_child(minus)
	var own := OfferTile.plate(Color("ffd76a"), UiKit.OUTLINE, 5)
	own.name = "Own"
	own.tooltip_text = DeckGroups.OWN_NOTE
	own.add_child(UiKit.heading("Own", 16, Color("1c1200")))
	own.position = Vector2(CARD_WIDTH - 48, TILE.y - 28)
	tile.add_child(own)
	for part: Control in [rim, lock, badge, minus, own]:
		part.z_index = 1 # A hovered card raises itself.
	return tile


# --- What changes ---


func _changed() -> void:
	_sync()
	deck_changed.emit()


func _on_locks_changed() -> void:
	_sort()
	_sync()


## Card states, the tabs, the deck list, the code and the buttons; the grid stays as it is.
func _sync() -> void:
	_hide_preview()
	for card: CardData in _tiles:
		var tile: Control = _tiles[card]
		var count := deck.count(card)
		var limit := DeckGroups.limit(player_class, card)
		var own := DeckGroups.is_own(player_class, card)
		var locked := not usable(card, player_class)
		(tile.get_node("View") as CardView).dimmed = locked # What is in the deck stays bright.
		(tile.get_node("Padlock") as Control).visible = locked
		(tile.get_node("Rim") as Control).visible = count > 0
		(tile.get_node("Count") as Control).visible = count > 0
		(tile.get_node("Count").get_child(0) as Label).text = "%d/%d" % [count, limit]
		(tile.get_node("Minus") as Control).visible = count > 0 and not own
		(tile.get_node("Own") as Control).visible = own
	_sync_top()
	_sync_list()
	var problem := CardDB.library.validate_deck(deck, player_class)
	_count.text = "Deck %d/%d" % [deck.size(), player_class.deck_size()]
	_count.add_theme_color_override("font_color", UiKit.GOLD if problem == "" else RED)
	_count.tooltip_text = problem
	_note.text = notice if notice != "" else problem
	_note.tooltip_text = _note.text
	_note.add_theme_color_override("font_color", RED if _refused and notice != "" or notice == "" else UiKit.GOLD)
	for button in _actions:
		if button in _needs_valid:
			button.disabled = problem != ""
			button.tooltip_text = problem
	_refused = false
	_drop(_code_box)
	var bar := DeckCodeBar.new().setup(deck, player_class, int(SIDE_WIDTH))
	bar.copied.connect(func(text: String) -> void:
		notice = text
		_sync())
	bar.pasted.connect(paste_code)
	_code_box.add_child(bar)


func _sync_top() -> void:
	for i in 4:
		var tab := _top.find_child("Kind_%d" % i, true, false) as Button
		var kind: int = tab.get_meta("kind")
		tab.text = "All" if kind < 0 else DeckGroups.text(deck, kind, player_class)
		tab.set_pressed_no_signal(kind == _kind)
	for element: CardData.Element in CardData.ELEMENTS:
		(find_child("Element_%d" % element, true, false) as Button).set_pressed_no_signal(element in _elements)
	for i in GROUP_NAMES.size():
		(find_child("Group_%d" % (i + 1), true, false) as Button).set_pressed_no_signal(_group == i + 1)
	for key in SORTS:
		var b := find_child("Sort_%s" % key, true, false) as Button
		b.text = key.capitalize() + ((" ▼" if sort_reversed else " ▲") if key == sort_key else "")
		b.set_pressed_no_signal(key == sort_key)


func _sync_list() -> void:
	_drop(_list)
	var cards: Array = []
	for card in deck:
		if not cards.has(card):
			cards.append(card)
	cards.sort_custom(_before)
	for card: CardData in cards:
		var own := DeckGroups.is_own(player_class, card)
		var b := DeckParts.row(card, deck.count(card), Vector2(SIDE_WIDTH - 12, ROW_HEIGHT), 26, "Own" if own else "")
		b.name = ("Own_%s" if own else "Row_%s") % card.id
		b.pressed.connect(remove.bind(card))
		b.mouse_entered.connect(_show_preview.bind(card, b))
		b.mouse_exited.connect(_hide_preview)
		_list.add_child(b)


func _filter() -> void:
	var any := false
	for card: CardData in _tiles:
		var fits := (_kind < 0 or DeckGroups.group_of(card) == _kind) \
			and (_elements.is_empty() or card.element in _elements) \
			and (_group == CardData.SpellGroup.NONE or card.is_castable() and UiKit.spell_group_of(card) == _group) \
			and DeckShare.matches(card, query)
		(_tiles[card] as Control).visible = fits
		any = any or fits
	_empty.visible = not any
	_sync_top()


func _sort() -> void:
	var cards: Array = _tiles.keys()
	cards.sort_custom(_before)
	for i in cards.size():
		_grid.move_child(_tiles[cards[i]], i)


## Locked cards last; then heroes, items, cards; then the chosen sort.
func _before(a: CardData, b: CardData) -> bool:
	var locked_a := not usable(a, player_class)
	if locked_a != (not usable(b, player_class)):
		return not locked_a
	var rank := [2, 1, 0] # DeckGroups.Group: cards, skills, heroes.
	if DeckGroups.group_of(a) != DeckGroups.group_of(b):
		return rank[DeckGroups.group_of(a)] < rank[DeckGroups.group_of(b)]
	var key_a: Variant = _key(a)
	var key_b: Variant = _key(b)
	if key_a != key_b:
		return (key_a < key_b) != sort_reversed
	if a.cost != b.cost:
		return a.cost < b.cost
	return a.display_name < b.display_name if a.display_name != b.display_name else String(a.id) < String(b.id)


func _key(card: CardData) -> Variant:
	match sort_key:
		"name":
			return card.display_name
		"element":
			var at := CardData.ELEMENTS.find(card.element)
			return at if at >= 0 else CardData.ELEMENTS.size()
		"rarity":
			return UiKit.RARITY_GRADE[card.rarity] if UiKit.has_rarity(card) else 0
	return card.cost


# --- Popups ---


## The card of a deck row, large, left of the deck.
func _show_preview(card: CardData, row: Control) -> void:
	_hide_preview()
	var view := CardView.new()
	view.look = CardLook.for_class(player_class)
	view.setup(card, 1, false)
	view.name = "Preview"
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.z_index = 5
	view.position = Vector2(SIDE.position.x - CardView.FULL_SIZE.x - 8,
		clampf(row.global_position.y - global_position.y - 130.0, 8.0, 720.0 - CardView.FULL_SIZE.y - 8.0))
	if not card.is_combat_card():
		var plate := Panel.new()
		plate.size = CardView.FULL_SIZE
		plate.show_behind_parent = true
		plate.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 2))
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.add_child(plate)
	add_child(view)
	_preview = view


func _hide_preview() -> void:
	if is_instance_valid(_preview):
		remove_child(_preview)
		_preview.queue_free()
	_preview = null


## What a locked card is and how to get it.
func _open_locked(card: CardData) -> void:
	var overlay := ColorRect.new()
	overlay.name = "LockedPopup"
	overlay.color = Color(0, 0, 0, 0.8)
	overlay.size = size
	overlay.z_index = 20
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_close_locked(overlay))
	add_child(overlay)
	var column := UiKit.group(UiKit.centered_column(overlay), 10, 20)
	var title := UiKit.heading("Locked", 24, UiKit.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var view := CardView.new()
	view.look = CardLook.for_class(player_class)
	view.setup(card, 1, false)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(view)
	if UnlockRules.is_deed(card, CardDB.unlock_goals):
		column.add_child(DeedProgress.new().setup(card, 260))
	elif SaveManager.can_buy(card):
		var buy := UiKit.icon_button("Unlock", "gem", str(card.unlock_cost_gems), UiKit.GLOW, func() -> void:
			if SaveManager.try_unlock(card):
				_close_locked(overlay)
				notice = "%s unlocked." % card.display_name
				_on_locks_changed(), 260, "", SaveManager.gems >= card.unlock_cost_gems)
		buy.name = "Unlock"
		column.add_child(buy)
		var gems := UiKit.label("You have %d gems." % SaveManager.gems, 15, UiKit.MUTED)
		gems.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(gems)
	else:
		var how := UiKit.label("Find it in a run and survive that world.", 17, UiKit.MUTED)
		how.name = "HowToGet"
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(how)
	var close := UiKit.button("Close", _close_locked.bind(overlay), 260)
	close.name = "ClosePopup"
	column.add_child(close)


func _close_locked(overlay: Control) -> void:
	remove_child(overlay)
	overlay.queue_free()


func _input(event: InputEvent) -> void:
	var popup := get_node_or_null("LockedPopup") as Control
	if popup != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_locked(popup)


# --- Small parts ---


## A low toggle button with little room beside its text, so the filters fit on one row.
func _toggle(node_name: String, text: String, on_pressed: Callable, width: int) -> Button:
	var b := UiKit.button(text, on_pressed, width)
	b.name = node_name
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 36
	for state: Array in [["normal", "button", UiKit.TRIM], ["hover", "button_on", UiKit.GOLD],
			["pressed", "button_on", UiKit.GOLD], ["hover_pressed", "button_on", UiKit.GOLD]]:
		var style := PixelFrame.create(UiKit.INSET, state[2]).picture(state[1])
		style.set_content_margin_all(4)
		style.content_margin_left = 8
		style.content_margin_right = 8
		b.add_theme_stylebox_override(state[0], style)
	return b


func _gap(width: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.x = width
	return gap


func _drop(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
