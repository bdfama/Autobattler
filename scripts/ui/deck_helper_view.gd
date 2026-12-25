class_name DeckHelperView
extends ColorRect
## Builds a deck with you in three steps: hero, item, elements of the starter cards (DeckHelper).
## "Build my deck" hands the cards to the screen behind it, like a deck loaded from DeckShelf.
## Only for a Player with one hero.

enum Mode { ONE, TWO, ALL }

const STEPS: Array[String] = ["Hero", "Item", "Starter cards"]
const HEADS: Array[String] = ["Choose a hero", "Pick an item", "Pick your starter cards"]
const MODE_NAMES: Array[String] = ["One element", "Two elements", "All elements"]
const DONE := "Your deck is ready. Good luck!"
const WIDTH := 1140.0
const BODY_HEIGHT := 492.0
const HERO_TILE := Vector2(180, 208)
const HERO_FACE := 108.0
const ITEM_TILE := Vector2(134, 128)
const ITEM_GRID := 880.0
const CARD_WIDTH := 104.0

var _player_class: PlayerClassData
## Gets the cards and a line of text.
var _on_load: Callable
var _step: int = 0
var _hero: CardData
var _item: CardData
var _for_hero: bool = true
var _mode: Mode = Mode.ONE
## The chosen elements, the oldest choice first.
var _elements: Array[CardData.Element] = []
var _steps_row: HBoxContainer
var _body: VBoxContainer
var _nav: HBoxContainer
var _scroll_value: int = 0


static func open(parent: Control, player_class: PlayerClassData, on_load: Callable) -> DeckHelperView:
	var view := DeckHelperView.new()
	view._player_class = player_class
	view._on_load = on_load
	parent.add_child(view)
	return view


func _ready() -> void:
	TealTheme.install()
	name = "DeckHelper"
	color = Color(0, 0, 0, 0.85)
	z_index = 20
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Box"
	panel.add_theme_stylebox_override("panel", UiKit.big_panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	column.add_child(UiKit.title("Deck helper"))
	_steps_row = _row(32)
	column.add_child(_steps_row)
	_body = VBoxContainer.new()
	_body.name = "Body"
	_body.custom_minimum_size = Vector2(WIDTH, BODY_HEIGHT)
	_body.add_theme_constant_override("separation", 8)
	column.add_child(_body)
	_nav = _row(16)
	column.add_child(_nav)
	_choose_hero(DeckHelper.heroes(_player_class)[0])


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


## Q, E and Enter are for the screen behind it.
func _unhandled_key_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _refresh() -> void:
	var scroll := _body.find_child("Choices", true, false) as ScrollContainer
	_scroll_value = scroll.scroll_vertical if scroll != null else 0
	for box: Control in [_steps_row, _body, _nav]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for i in STEPS.size():
		var step := UiKit.heading("%d %s" % [i + 1, STEPS[i]], 18, UiKit.GOLD if i == _step else UiKit.MUTED)
		step.name = "Step_%d" % (i + 1)
		_steps_row.add_child(step)
	_body.add_child(_centered(UiKit.heading(HEADS[_step], 22, UiKit.INK)))
	match _step:
		0:
			_fill_heroes()
		1:
			_fill_items()
		2:
			_fill_cards()
	_fill_nav()


func _fill_nav() -> void:
	var close := UiKit.button("Close", queue_free, 200)
	close.name = "Close"
	_nav.add_child(close)
	var back := UiKit.button("Back", _go.bind(-1), 200)
	back.name = "Previous" # "Back" is the picture behind a portrait.
	back.disabled = _step == 0
	_nav.add_child(back)
	var last := _step == STEPS.size() - 1
	var next := UiKit.primary_button("Build my deck" if last else "Next", _build if last else _go.bind(1), 240)
	next.name = "Next"
	next.disabled = _step > 0 and _item == null
	_nav.add_child(next)


func _go(by: int) -> void:
	_step = clampi(_step + by, 0, STEPS.size() - 1)
	_scroll_value = 0
	var scroll := _body.find_child("Choices", true, false)
	if scroll != null:
		scroll.name = "Old"
	_refresh()


func _build() -> void:
	_on_load.call(_deck(), DONE)
	queue_free()


func _deck() -> Array[CardData]:
	var chosen: Array[CardData.Element] = []
	if _mode != Mode.ALL:
		chosen.assign(_elements)
	return DeckHelper.build(_player_class, _hero, _item, chosen)


# --- Step 1: hero ---


func _fill_heroes() -> void:
	var grid := _grid(_body, 6, Vector2(WIDTH, HERO_TILE.y * 2 + 10)) # Two whole rows.
	for hero in DeckHelper.heroes(_player_class):
		var tile := _tile("Hero_%s" % hero.id, HERO_TILE, hero == _hero, _choose_hero.bind(hero))
		tile.tooltip_text = _stats(hero)
		var words := tile.get_child(0) as VBoxContainer
		words.add_child(_face(hero, HERO_FACE))
		words.add_child(_name_label(hero.display_name, HERO_TILE.x - 16, 17))
		var element := _row(4)
		element.add_child(MultView.element_icon(hero.element, 18))
		element.add_child(UiKit.label(CardData.element_name(hero.element), 15, UiKit.element_color(hero.element).lightened(0.45)))
		words.add_child(element)
		words.add_child(_name_label(UnitData.class_name_of(hero.unit.unit_class), HERO_TILE.x - 16, 15, UiKit.MUTED))
		grid.add_child(tile)


## A new hero starts the item and the elements over.
func _choose_hero(hero: CardData) -> void:
	if hero != _hero:
		_hero = hero
		var suits := DeckHelper.items(_player_class, hero, true)
		var others := DeckHelper.items(_player_class, hero, false)
		_for_hero = not suits.is_empty()
		var all: Array[CardData] = suits + others
		_item = all[0] if not all.is_empty() else null
		_set_mode(Mode.ONE)
	else:
		_refresh()


func _stats(hero: CardData) -> String:
	var rows: Array = HeroStatBlock.rows(HeroStats.of(CardInstance.new(hero, 1), CardDB.rules))
	return "\n".join(rows.map(func(row: Array) -> String: return "%s: %s" % [row[0], row[1]]))


# --- Step 2: item ---


func _fill_items() -> void:
	var tabs := _row(8)
	for entry: Array in [["Tab_For", "For %s" % _hero.display_name, true], ["Tab_Other", "For someone else later", false]]:
		var tab := UiKit.button(entry[1], _show_tab.bind(entry[2]), 260)
		tab.name = entry[0]
		tab.toggle_mode = true
		tab.button_pressed = _for_hero == entry[2]
		tabs.add_child(tab)
	_body.add_child(tabs)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 20)
	_body.add_child(halves)
	var items := DeckHelper.items(_player_class, _hero, _for_hero)
	var size_left := Vector2(ITEM_GRID, ITEM_TILE.y * 3 + 20) # Three whole rows.
	if items.is_empty():
		var none := UiKit.label("No item suits %s in particular. Look under \"For someone else later\"." % _hero.display_name
			if _for_hero else "Every item suits %s. Look under \"For %s\"." % [_hero.display_name, _hero.display_name], 17, UiKit.MUTED)
		none.name = "NoItems"
		none.custom_minimum_size = size_left
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		halves.add_child(none)
	else:
		var grid := _grid(halves, 6, size_left)
		for item in items:
			var tile := _tile("Item_%s" % item.id, ITEM_TILE, item == _item, _choose_item.bind(item))
			tile.tooltip_text = item.display_name
			var words := tile.get_child(0) as VBoxContainer
			var picture := PieceIcon.make_picture(item, 72)
			picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			words.add_child(picture)
			words.add_child(_name_label(item.display_name, ITEM_TILE.x - 14, 15))
			grid.add_child(tile)
	if _item == null:
		return
	var chosen := VBoxContainer.new()
	chosen.name = "Chosen"
	chosen.custom_minimum_size.x = WIDTH - ITEM_GRID - 20
	chosen.add_child(_centered(UiKit.label("Your item", 16, UiKit.GOLD)))
	var view := CardView.new().setup(_item, 1, false)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	chosen.add_child(view)
	halves.add_child(chosen)


func _show_tab(for_hero: bool) -> void:
	_for_hero = for_hero
	_scroll_value = 0
	var scroll := _body.find_child("Choices", true, false)
	if scroll != null:
		scroll.name = "Old"
	_refresh()


func _choose_item(item: CardData) -> void:
	_item = item
	_refresh()


# --- Step 3: starter cards ---


func _fill_cards() -> void:
	var modes := _row(8)
	for mode: Mode in Mode.values():
		var b := UiKit.button(MODE_NAMES[mode], _set_mode.bind(mode), 220)
		b.name = "Mode_%d" % mode
		b.toggle_mode = true
		b.button_pressed = mode == _mode
		modes.add_child(b)
	_body.add_child(modes)
	var elements := _row(8)
	for element: CardData.Element in CardData.ELEMENTS:
		var b := UiKit.button("", _choose_element.bind(element), 150)
		b.name = "Element_%d" % element
		b.toggle_mode = true
		b.button_pressed = _mode == Mode.ALL or element in _elements
		var inside := _row(6)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := MultView.element_icon(element, 24)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(icon)
		inside.add_child(UiKit.label(CardData.element_name(element), 17, UiKit.INK))
		b.add_child(inside)
		elements.add_child(b)
	_body.add_child(elements)
	var deck := _deck()
	var hint := UiKit.label(_hint(deck), 17, UiKit.GOLD)
	hint.name = "Hint"
	hint.custom_minimum_size = Vector2(WIDTH, 26)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(hint)
	var counts := {}
	for card in deck:
		counts[card] = counts.get(card, 0) + 1
	var grid := _grid(_body, 8, Vector2(WIDTH, CARD_WIDTH * 3 + 10))
	grid.name = "Preview"
	for card: CardData in counts:
		grid.add_child(_preview(card, counts[card]))


func _set_mode(mode: Mode) -> void:
	_mode = mode
	_elements = [_hero.element]
	if mode == Mode.TWO:
		_elements.append(DeckHelper.opposite(_hero.element))
	_refresh()


## One element: the clicked one. Two: it takes the place of the oldest choice.
func _choose_element(element: CardData.Element) -> void:
	if _mode == Mode.ONE:
		_elements = [element]
	elif _mode == Mode.TWO and element not in _elements:
		_elements = [_elements[1], element]
	_refresh()


func _hint(deck: Array[CardData]) -> String:
	var rules: GameRules = CardDB.rules
	var text := ""
	match _mode:
		Mode.ONE:
			text = "One element: each Chain card adds +%s Mult." % String.num(rules.mult_same, 2)
		Mode.TWO:
			var names := "%s and %s" % [CardData.element_name(_elements[0]), CardData.element_name(_elements[1])]
			if DeckHelper.opposite(_elements[0]) == _elements[1]:
				text = "%s are opposites: each switch adds +%s Mult." % [names, String.num(rules.mult_opposite, 2)]
			else:
				text = "%s are not opposites: switching breaks the combo unless a Bridge card comes between." % names
		Mode.ALL:
			return "All elements: only opposites and Bridge cards keep the combo."
	var filled := deck.any(func(c: CardData) -> bool:
		return c.is_castable() and c.element not in _elements and not DeckGroups.is_own(_player_class, c))
	return text + (" Too few open cards, so others fill in." if filled else "")


## One card of the deck with its number; a combat card as a card, the hero and item as a picture.
func _preview(card: CardData, count: int) -> Control:
	var area := Vector2(CARD_WIDTH, CARD_WIDTH * 1.5)
	var box := Control.new()
	box.name = "Card_%s" % card.id
	box.custom_minimum_size = area
	box.tooltip_text = "%dx %s\n%s" % [count, card.display_name, card.build_description(1)] \
		if card.is_combat_card() else card.display_name
	if card.is_combat_card():
		var view := CardView.new().setup(card, 1, false)
		var info := view._face_info()
		view.free()
		info["chip"] = "" # Every card of a new deck is level 1.
		box.add_child(CardFace.make(info, CARD_WIDTH, CardLook.for_class(_player_class)))
	else:
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size = area
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_child(_face(card, 88))
		words.add_child(_name_label(card.display_name, CARD_WIDTH, 15))
		box.add_child(words)
	if count > 1:
		var badge := OfferTile.plate(UiKit.OUTLINE, UiKit.TRIM_LIGHT, 4)
		badge.name = "Count"
		badge.add_child(UiKit.heading("%dx" % count, 17, UiKit.INK))
		badge.ready.connect(func() -> void:
			badge.size = badge.get_combined_minimum_size()
			badge.position = Vector2(area.x - badge.size.x + 3, -3))
		box.add_child(badge)
	return box


# --- Small parts ---


func _face(card: CardData, side: float) -> Control:
	var picture: Control = null
	if ContentLibrary.is_hero(card):
		picture = PortraitView.create(card.unit, Vector2(side, side), RunState.offered_origin(card))
	if picture == null:
		picture = PieceIcon.make_picture(card, side)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return picture


func _name_label(text: String, width: float, size: int, color: Color = UiKit.INK) -> Label:
	var label := UiKit.label(text, size, color)
	UiKit.fit_label(label, width, 12)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## A button with a column inside (its first child); the chosen one has a gold frame.
func _tile(node_name: String, area: Vector2, chosen: bool, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.custom_minimum_size = area
	var style := UiKit.panel_style(Color("3d2a18") if chosen else UiKit.INSET, Color("ffd76a") if chosen else UiKit.TRIM, 3 if chosen else 2)
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.15, 1.15, 1.15))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	b.pressed.connect(on_pressed)
	var words := VBoxContainer.new()
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(words)
	return b


## A centred grid that scrolls when it gets too tall.
func _grid(parent: Control, columns: int, area: Vector2) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "Choices"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = area
	parent.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	center.add_child(grid)
	scroll.set_deferred("scroll_vertical", _scroll_value)
	return grid


func _row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	return row


func _centered(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
