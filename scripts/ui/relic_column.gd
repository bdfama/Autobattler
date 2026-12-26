class_name RelicColumn
extends Button
## A relic to choose, told in full: picture, name, rarity, element, its text with the meaning of its
## terms and, for a start relic, the cards it brings. One click anywhere on it chooses it (`chosen`);
## scrolling the text does not. Name the node before adding it.

signal chosen

const TEXT_AT := 216.0
## Height the "Comes with" part takes from the bottom.
const CARDS_ROOM := 252.0
## Clicks are swallowed this long after a choice: a double click must not hit what comes next.
const GUARD_TIME := 0.35

var _relic: RelicData
var _cards: Array = []
var _scroll: ScrollContainer
var _scrolled_at_press: int = 0
var _done: bool = false


func setup(relic: RelicData, box: Vector2, cards: Array = []) -> RelicColumn:
	_relic = relic
	_cards = cards
	custom_minimum_size = box
	size = box
	return self


func _ready() -> void:
	var rarity := UiKit.rarity_color(_relic.rarity)
	var fill := UiKit.RELIC_COLOR.darkened(0.72)
	for state: String in ["normal", "pressed", "disabled"]:
		add_theme_stylebox_override(state, UiKit.panel_style(fill, rarity, 3))
	add_theme_stylebox_override("hover", UiKit.panel_style(fill.lightened(0.07), rarity.lightened(0.25), 4))
	_add_head()
	_add_text()
	if not _cards.is_empty():
		_add_cards()
	button_down.connect(func() -> void: _scrolled_at_press = _scroll.scroll_vertical)
	pressed.connect(_choose)


func _choose() -> void:
	# A finger that scrolled the text did not choose.
	if _done or _scroll.scroll_vertical != _scrolled_at_press:
		return
	_done = true
	_guard_clicks()
	chosen.emit()


func _guard_clicks() -> void:
	var guard := CanvasLayer.new()
	guard.name = "ClickGuard"
	guard.layer = 128
	var wall := Control.new()
	wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wall.mouse_filter = Control.MOUSE_FILTER_STOP
	guard.add_child(wall)
	var timer := Timer.new()
	timer.one_shot = true
	timer.autostart = true
	timer.wait_time = GUARD_TIME
	timer.timeout.connect(guard.queue_free)
	guard.add_child(timer)
	get_tree().root.add_child(guard)


func _add_head() -> void:
	var tile := OfferTile.for_relic(_relic)
	tile.name = "Tile"
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE # The column is what you click.
	tile.focus_mode = Control.FOCUS_NONE
	tile.position = Vector2((size.x - OfferTile.SIDE) / 2.0, 14)
	add_child(tile)

	var title := UiKit.heading(_relic.display_name, 26, UiKit.INK)
	title.name = "Name"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)
	UiKit.fit_label(title, size.x - 24, 18)
	title.position = Vector2(12, 150)
	title.size = Vector2(size.x - 24, 32)

	var tags := HBoxContainer.new()
	tags.name = "Tags"
	tags.alignment = BoxContainer.ALIGNMENT_CENTER
	tags.add_theme_constant_override("separation", 18)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.position = Vector2(0, 184)
	tags.size = Vector2(size.x, 24)
	add_child(tags)
	tags.add_child(UiKit.rarity_tag(_relic.rarity, 16, 16))
	if _relic.element != CardData.Element.NEUTRAL:
		var chip := HBoxContainer.new()
		chip.name = "Element"
		chip.add_theme_constant_override("separation", 5)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(MultView.element_icon(_relic.element, 20))
		var word := UiKit.heading(CardData.element_name(_relic.element), 16, UiKit.element_color(_relic.element).lightened(0.35))
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(word)
		tags.add_child(chip)
	for tag in tags.get_children():
		_let_clicks_through(tag)


func _add_text() -> void:
	_scroll = ScrollContainer.new()
	_scroll.name = "Text"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.position = Vector2(18, TEXT_AT)
	var bottom := size.y - (CARDS_ROOM + 4.0 if not _cards.is_empty() else 14.0)
	_scroll.size = Vector2(size.x - 36, bottom - TEXT_AT)
	add_child(_scroll)
	var width := size.x - 48
	var blocks := VBoxContainer.new()
	blocks.add_theme_constant_override("separation", 10)
	_scroll.add_child(blocks)
	var description := _relic.build_description()
	var words := RulesText.create(description, _relic.element, int(width), 17, UiKit.INK, true)
	blocks.add_child(words)
	var terms := TermList.found(description)
	if not terms.is_empty():
		TermList.append(blocks, terms, width, 15)
	_let_clicks_through(_scroll)


## A click on `node` or anything in it also reaches the column.
func _let_clicks_through(node: Node) -> void:
	var control := node as Control
	if control != null:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		_let_clicks_through(child)


func _add_cards() -> void:
	var at := size.y - CARDS_ROOM
	var head := UiKit.heading("Comes with:", 16, UiKit.GOLD)
	head.name = "ComesWith"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2(0, at)
	head.size = Vector2(size.x, 22)
	add_child(head)
	var gap := 12.0
	var left := (size.x - _cards.size() * CardView.COMPACT_SIZE.x - (_cards.size() - 1) * gap) / 2.0
	for i in _cards.size():
		var view := CardView.new().setup(_cards[i], 1, true, true)
		view.name = "Card_%d" % i
		view.position = Vector2(left + i * (CardView.COMPACT_SIZE.x + gap), at + 23)
		view.size = CardView.COMPACT_SIZE
		view.pressed.connect(_choose)
		add_child(view)
