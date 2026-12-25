class_name DeckHelperView
extends ColorRect
## Builds a deck with you in three steps: hero, item, starter cards of the chosen elements (DeckHelper).
## "Build my deck" hands the cards to the screen behind it, like a deck loaded from DeckShelf.
## Only for a Player with one hero.

enum Mode { ONE, TWO, ALL }

const STEPS: Array[String] = ["Hero", "Item", "Starter cards"]
const HEADS: Array[String] = ["Choose a hero", "Pick an item"]
const MODE_NAMES: Array[String] = ["One element", "Two elements", "All elements"]
const DONE := "Your deck is ready. Good luck!"
const WIDTH := 1140.0
const BODY_HEIGHT := 492.0
const HERO_TILE := Vector2(180, 208)
const HERO_FACE := 108.0
const ITEM_TILE := Vector2(134, 128)
const ITEM_GRID := 880.0
const CARD_GRID := 920.0
const CARD_COLUMNS := 6
const PICK_ROW_HEIGHT := 34.0
const FULL := "You have all %d cards. Take one out first."
const REFUSED := Color("ff8a8a")

var _player_class: PlayerClassData
## Gets the cards and a line of text.
var _on_load: Callable
var _step: int = 0
var _hero: CardData
var _item: CardData
var _for_hero: bool = true
var _mode: Mode = Mode.ONE
## The chosen elements, the oldest choice first; all of them in Mode.ALL.
var _elements: Array[CardData.Element] = []
## The starter cards the player picked, one entry per copy.
var _picks: Array[CardData] = []
## Why the last click added nothing; empty shows the Mult hint.
var _refusal: String = ""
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
	if _step < 2: # The cards need the room.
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
	if last:
		_sync_next()


func _go(by: int) -> void:
	_step = clampi(_step + by, 0, STEPS.size() - 1)
	_forget_scroll()
	_refresh()


## The next list starts at the top.
func _forget_scroll() -> void:
	var scroll := _body.find_child("Choices", true, false)
	if scroll != null:
		scroll.name = "Old"


func _build() -> void:
	var deck: Array[CardData] = []
	deck.append_array(_player_class.own_cards)
	deck.append_array([_hero, _item])
	deck.append_array(_picks)
	_on_load.call(deck, DONE)
	queue_free()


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


## A new hero starts the item, the elements and the cards over.
func _choose_hero(hero: CardData) -> void:
	if hero != _hero:
		_hero = hero
		var suits := DeckHelper.items(_player_class, hero, true)
		var others := DeckHelper.items(_player_class, hero, false)
		_for_hero = not suits.is_empty()
		var all: Array[CardData] = suits + others
		_item = all[0] if not all.is_empty() else null
		_mode = Mode.ONE
		_elements = [hero.element]
		_picks.clear()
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
	_forget_scroll()
	_refresh()


func _choose_item(item: CardData) -> void:
	_item = item
	_refresh()


# --- Step 3: starter cards ---


func _fill_cards() -> void:
	_refusal = ""
	var controls := _row(4)
	for mode: Mode in Mode.values():
		var b := UiKit.button(MODE_NAMES[mode], _set_mode.bind(mode), 134)
		b.name = "Mode_%d" % mode
		b.toggle_mode = true
		b.button_pressed = mode == _mode
		controls.add_child(b)
	var gap := Control.new()
	gap.custom_minimum_size.x = 4
	controls.add_child(gap)
	for element: CardData.Element in CardData.ELEMENTS:
		var b := UiKit.button("", _choose_element.bind(element), 116)
		b.name = "Element_%d" % element
		b.toggle_mode = true
		b.button_pressed = element in _elements
		var inside := _row(4)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inside.add_child(MultView.element_icon(element, 22))
		inside.add_child(UiKit.label(CardData.element_name(element), 16, UiKit.GOLD if b.button_pressed else UiKit.MUTED))
		b.add_child(inside)
		controls.add_child(b)
	_body.add_child(controls)
	var hint := UiKit.label("", 17, UiKit.GOLD)
	hint.name = "Hint"
	hint.custom_minimum_size = Vector2(WIDTH, 26)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(hint)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 10)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(halves)
	var grid := _grid(halves, CARD_COLUMNS, Vector2(CARD_GRID, 0))
	grid.add_theme_constant_override("h_separation", 8)
	for card in DeckHelper.cards(_player_class, _elements):
		grid.add_child(_card_tile(card))
	var side := VBoxContainer.new()
	side.name = "Picks"
	side.custom_minimum_size.x = WIDTH - CARD_GRID - 10
	side.add_theme_constant_override("separation", 0)
	halves.add_child(side)
	_sync_picks()


## One open card: a click adds a copy. The frame and the count lie over the card, so dimming keeps them.
func _card_tile(card: CardData) -> Control:
	var tile := Control.new()
	tile.name = "Card_%s" % card.id
	tile.custom_minimum_size = CardView.COMPACT_SIZE
	var view := CardView.new()
	view.look = CardLook.for_class(_player_class)
	view.setup(card, 1, true, true)
	view.name = "View"
	view.pressed.connect(_add.bind(card))
	tile.add_child(view)
	var frame := Panel.new()
	frame.name = "Frame"
	frame.size = CardView.COMPACT_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gold := StyleBoxFlat.new()
	gold.draw_center = false
	gold.border_color = Color("ffd76a")
	gold.set_border_width_all(4)
	gold.set_corner_radius_all(8)
	frame.add_theme_stylebox_override("panel", gold)
	tile.add_child(frame)
	var badge := OfferTile.plate(UiKit.OUTLINE, Color("ffd76a"), 4)
	badge.name = "Count"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(UiKit.heading("", 20, UiKit.GOLD))
	tile.add_child(badge)
	tile.set_meta("card", card)
	return tile


## Card states, the list of picks, the hint and the build button, without moving the grid.
func _sync_picks() -> void:
	var slots := DeckHelper.slots(_player_class)
	for tile: Control in _body.find_child("Choices", true, false).find_children("Card_*", "Control", true, false):
		var card: CardData = tile.get_meta("card")
		var count := _picks.count(card)
		(tile.get_node("View") as CardView).dimmed = _picks.size() >= slots \
				or count >= CardDB.library.max_copies(card, _player_class)
		(tile.get_node("Frame") as Control).visible = count > 0
		var badge := tile.get_node("Count") as Control
		badge.visible = count > 0
		(badge.get_child(0) as Label).text = "%dx" % count
		badge.size = badge.get_combined_minimum_size()
		badge.position = Vector2(CardView.COMPACT_SIZE.x - badge.size.x - 6, 40) # Under the cost.
	var hint := _body.find_child("Hint", true, false) as Label
	hint.text = _refusal if _refusal != "" else _hint()
	hint.add_theme_color_override("font_color", REFUSED if _refusal != "" else UiKit.GOLD)
	_fill_picks(_body.find_child("Picks", true, false) as VBoxContainer)
	_sync_next()


func _fill_picks(side: VBoxContainer) -> void:
	for child in side.get_children():
		side.remove_child(child)
		child.queue_free()
	var width := side.custom_minimum_size.x
	var head := _centered(UiKit.heading("Your cards %d/%d" % [_picks.size(), DeckHelper.slots(_player_class)], 20, UiKit.GOLD))
	head.name = "PickCount"
	side.add_child(head)
	for card in DeckHelper.cards(_player_class, _elements):
		if card in _picks:
			side.add_child(_pick_row(card, width))
	var space := Control.new()
	space.custom_minimum_size.y = 8
	side.add_child(space)
	var fixed: PackedStringArray = ["Always in the deck:"]
	var own := {}
	for card in _player_class.own_cards:
		own[card] = own.get(card, 0) + 1
	for card: CardData in own:
		fixed.append("%dx %s" % [own[card], card.display_name])
	fixed.append_array([_hero.display_name, _item.display_name])
	for line in fixed:
		var label := _name_label(line, width, 16, UiKit.MUTED)
		label.name = "Fixed_%d" % side.get_child_count()
		side.add_child(label)


## Count, name, cost and element of one picked card; a click takes a copy out.
func _pick_row(card: CardData, width: float) -> Button:
	var b := Button.new()
	b.name = "Pick_%s" % card.id
	b.custom_minimum_size = Vector2(width, PICK_ROW_HEIGHT)
	b.tooltip_text = "Take one %s out" % card.display_name
	var style := UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 1)
	for state: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.25, 1.25, 1.25))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	b.pressed.connect(_take.bind(card))
	var line := _row(5)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 7
	line.offset_right = -7
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(UiKit.label("%dx" % _picks.count(card), 17, UiKit.GOLD))
	var title := UiKit.label(card.display_name, 17, UiKit.INK)
	UiKit.fit_label(title, width - 76, 12)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(UiKit.label(str(card.cost), 17, CardFace.COST_COLOR))
	line.add_child(MultView.element_icon(card.element, 18))
	b.add_child(line)
	return b


func _add(card: CardData) -> void:
	var slots := DeckHelper.slots(_player_class)
	_refusal = ""
	if _picks.count(card) >= CardDB.library.max_copies(card, _player_class):
		_refusal = CardDB.library.copy_refusal(card, _player_class)
	elif _picks.size() >= slots:
		_refusal = FULL % slots
	else:
		_picks.append(card)
	_sync_picks()


func _take(card: CardData) -> void:
	_picks.erase(card)
	_refusal = ""
	_sync_picks()


func _sync_next() -> void:
	var next := _nav.get_node_or_null("Next") as Button
	if next == null:
		return
	var missing := DeckHelper.slots(_player_class) - _picks.size()
	next.disabled = missing > 0
	next.tooltip_text = "Pick %d more card%s." % [missing, "" if missing == 1 else "s"] if missing > 0 else ""


func _set_mode(mode: Mode) -> void:
	if mode == _mode:
		_refresh()
		return
	var elements: Array[CardData.Element] = []
	match mode:
		Mode.ONE:
			elements = [_main_element()]
		Mode.TWO:
			var first := _main_element()
			var second := DeckHelper.opposite(first)
			for card in _picks: # From all elements: keep a second element that has picks.
				if card.element != first and (second == DeckHelper.opposite(first) or _picked_of(card.element) > _picked_of(second)):
					second = card.element
			elements = [first, second]
		Mode.ALL:
			elements.assign(CardData.ELEMENTS)
	_mode = mode
	_use_elements(elements)


## The chosen element with the most picks; the hero's on a tie or without picks.
func _main_element() -> CardData.Element:
	var best := _hero.element if _hero.element in _elements else _elements[-1]
	for element in _elements:
		if _picked_of(element) > _picked_of(best):
			best = element
	if _picked_of(best) == 0:
		return _hero.element
	return best


func _picked_of(element: CardData.Element) -> int:
	return _picks.filter(func(c: CardData) -> bool: return c.element == element).size()


## One element: the clicked one. Two: it takes the place of the oldest choice.
func _choose_element(element: CardData.Element) -> void:
	if _mode == Mode.ONE and element not in _elements:
		_use_elements([element])
	elif _mode == Mode.TWO and element not in _elements:
		_use_elements([_elements[1], element])
	else:
		_refresh() # Puts the toggled button back.


## New elements: the picks outside them are dropped and the grid starts at the top.
func _use_elements(elements: Array[CardData.Element]) -> void:
	_elements = elements
	_picks.assign(_picks.filter(func(c: CardData) -> bool: return c.element in elements))
	_forget_scroll()
	_refresh()


func _hint() -> String:
	var rules: GameRules = CardDB.rules
	match _mode:
		Mode.ONE:
			return "One element: each Chain card adds +%s Mult." % String.num(rules.mult_same, 2)
		Mode.TWO:
			var names := "%s and %s" % [CardData.element_name(_elements[0]), CardData.element_name(_elements[1])]
			if DeckHelper.opposite(_elements[0]) == _elements[1]:
				return "%s are opposites: each switch adds +%s Mult." % [names, String.num(rules.mult_opposite, 2)]
			return "%s are not opposites: switching breaks the combo unless a Bridge card comes between." % names
	return "All elements: only opposites and Bridge cards keep the combo."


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
