class_name CardReadout
extends CanvasLayer
## Large, readable text for a card: shown next to the card on mouse hover, or while a
## card is held down on touch screens. Only the text grows, the card stays the same size.

const WIDTH := 340.0
const MARGIN := 10.0

static var _instance: CardReadout

var owner_control: Control
var _beside: bool = false
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _body: RichTextLabel
var _flavor: Label
var _column: VBoxContainer
var _symbol := Control.new()
## CardData.AimShape shown top right, -1 for none.
var _shape: int = -1


static func show_for(control: Control, title: String, subtitle: String, body: String, accent: Color,
		element: CardData.Element = CardData.Element.NEUTRAL, flavor: String = "", beside: bool = false, shape: int = -1) -> void:
	if not is_instance_valid(_instance):
		_instance = CardReadout.new()
		control.get_tree().root.add_child(_instance)
	_instance._beside = beside
	_instance._shape = shape
	_instance._show(control, title, subtitle, body, accent, element, flavor)


static func hide_for(control: Control) -> void:
	if is_instance_valid(_instance) and _instance.owner_control == control:
		_instance._panel.visible = false
		_instance.owner_control = null


func _init() -> void:
	layer = 90
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_panel.visible = false
	add_child(_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	_panel.add_child(column)
	_column = column
	_title = _make_label(22, UiKit.GOLD)
	_subtitle = _make_label(15, UiKit.MUTED)
	_body = RulesText.create("", CardData.Element.NEUTRAL, WIDTH - 24, 17)
	column.add_child(_title)
	column.add_child(_subtitle)
	column.add_child(_body)
	_flavor = _make_label(16, UiKit.MUTED)
	column.add_child(_flavor)
	_symbol.name = "Shape"
	_symbol.custom_minimum_size = Vector2(26, 26)
	_symbol.size_flags_horizontal = Control.SIZE_SHRINK_END
	_symbol.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_symbol.draw.connect(func() -> void:
		if _shape >= 0:
			AimCircle.draw_symbol(_symbol, Rect2(Vector2.ZERO, _symbol.size), _shape as CardData.AimShape, Color.WHITE))
	_panel.add_child(_symbol)


func _make_label(font_size: int, color: Color) -> Label:
	var label := UiKit.label("", font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 24, 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _process(_delta: float) -> void:
	# Hide when the card disappears (hand rebuilt, screen changed).
	if _panel.visible and (not is_instance_valid(owner_control) or not owner_control.is_visible_in_tree()):
		_panel.visible = false
		owner_control = null


func _show(control: Control, title: String, subtitle: String, body: String, accent: Color,
		element: CardData.Element, flavor: String) -> void:
	if CardZoom.is_open():
		return
	owner_control = control
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	RulesText.set_text(_body, body, element, false, true)
	_flavor.text = flavor
	_flavor.visible = flavor != ""
	var old := _column.get_node_or_null("Terms")
	if old != null:
		_column.remove_child(old)
		old.queue_free()
	var terms := TermList.found(body)
	if not terms.is_empty():
		TermList.append(_column, terms, WIDTH - 24, 14)
		_column.move_child(_column.get_node("Terms"), _body.get_index() + 1)
	_symbol.visible = _shape >= 0
	_symbol.queue_redraw()
	_panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.BLUE_DARK, accent, 3))
	_panel.visible = true
	_panel.reset_size()
	_place.call_deferred()


## Above the card when there is room, otherwise below it; `beside` puts it right or left of
## the control. Kept inside the screen.
func _place() -> void:
	if not is_instance_valid(owner_control):
		return
	_panel.reset_size()
	var screen := owner_control.get_viewport_rect().size
	var card := owner_control.get_global_rect()
	var panel_size := _panel.size
	var pos := Vector2(card.get_center().x - panel_size.x / 2.0, card.position.y - panel_size.y - MARGIN)
	if _beside:
		var column := owner_control.get_parent_control() # Clear of the other chips in the list.
		if column != null:
			var around := column.get_global_rect()
			card = Rect2(around.position.x, card.position.y, maxf(around.size.x, card.size.x), card.size.y)
		pos = Vector2(card.end.x + MARGIN, clampf(card.get_center().y - panel_size.y / 2.0, MARGIN,
			maxf(MARGIN, screen.y - panel_size.y - MARGIN)))
		if pos.x + panel_size.x > screen.x - MARGIN:
			pos.x = card.position.x - panel_size.x - MARGIN
	if pos.y < MARGIN:
		pos.y = card.end.y + MARGIN
	if pos.y + panel_size.y > screen.y - MARGIN:
		# No room above or below: put it beside the card.
		pos.y = clampf(card.position.y, MARGIN, screen.y - panel_size.y - MARGIN)
		pos.x = card.end.x + MARGIN
		if pos.x + panel_size.x > screen.x - MARGIN:
			pos.x = card.position.x - panel_size.x - MARGIN
	pos.x = clampf(pos.x, MARGIN, maxf(MARGIN, screen.x - panel_size.x - MARGIN))
	_panel.position = pos
