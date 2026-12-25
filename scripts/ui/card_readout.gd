class_name CardReadout
extends CanvasLayer
## Large, readable text for what the pointer rests on, or what is held on touch screens.
## A combat card (`rest_on`, `show_card`) shows as the whole card, large, with its words beside
## it; everything else (`show_for`) as a text panel. It never takes the mouse.

const WIDTH := 340.0
const MARGIN := 10.0
## The large card, and its smallest rules text.
const CARD_WIDTH := 284.0
const CARD_TEXT := 16
## The pointer rests this long before the large card shows.
const REST := 0.3
const TERMS_WIDTH := 230.0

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
## The large card and the words beside it; null when the text panel or nothing shows.
var _card: CardFace
var _words: PanelContainer
## Waiting for the pointer to rest: gives the CardFace info.
var _pending: Callable
var _wait: float = 0.0


static func _get_instance(control: Control) -> CardReadout:
	if not is_instance_valid(_instance):
		_instance = CardReadout.new()
		control.get_tree().root.add_child(_instance)
	return _instance


## The large card after a short rest; `provider` returns its CardFace info.
static func rest_on(control: Control, provider: Callable) -> void:
	if not control.is_inside_tree():
		return
	var readout := _get_instance(control)
	readout._clear()
	readout.owner_control = control
	readout._pending = provider
	readout._wait = REST


## The large card at once (touch hold).
static func show_card(control: Control, info: Dictionary) -> void:
	if control.is_inside_tree() and not CardZoom.is_open():
		var readout := _get_instance(control)
		readout._clear()
		readout.owner_control = control
		readout._show_card(info)


## The large card for a control that has no hover of its own.
static func attach(control: Control, provider: Callable) -> void:
	control.mouse_entered.connect(func() -> void: rest_on(control, provider))
	control.mouse_exited.connect(func() -> void: hide_for(control))
	control.tree_exiting.connect(func() -> void: hide_for(control))


static func hide_all() -> void:
	if is_instance_valid(_instance):
		_instance._clear()


static func show_for(control: Control, title: String, subtitle: String, body: String, accent: Color,
		element: CardData.Element = CardData.Element.NEUTRAL, flavor: String = "", beside: bool = false, shape: int = -1) -> void:
	_get_instance(control)._clear()
	_instance._beside = beside
	_instance._shape = shape
	_instance._show(control, title, subtitle, body, accent, element, flavor)


static func hide_for(control: Control) -> void:
	if is_instance_valid(_instance) and _instance.owner_control == control:
		_instance._clear()


func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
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


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if owner_control == null:
		return
	# Hide when the card disappears (hand rebuilt, screen changed).
	if not is_instance_valid(owner_control) or not owner_control.is_visible_in_tree():
		_clear()
		return
	if not _pending.is_valid() and _card == null:
		return
	# Never over a drag, a press (aiming) or the zoom.
	if CardZoom.is_open() or owner_control.get_viewport().gui_is_dragging() \
			or (_pending.is_valid() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_clear()
		return
	if _pending.is_valid():
		_wait -= delta
		if _wait <= 0.0:
			var provider := _pending
			_pending = Callable()
			_show_card(provider.call())


## A press anywhere takes the large card away.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.device != InputEvent.DEVICE_ID_EMULATION \
			and (_pending.is_valid() or _card != null):
		_clear()


## The large card now showing, or null.
static func shown_card() -> CardFace:
	return _instance._card if is_instance_valid(_instance) else null


func _clear() -> void:
	_panel.visible = false
	owner_control = null
	_pending = Callable()
	for node: Control in [_card, _words]:
		if node != null:
			node.visible = false
			node.queue_free()
	_card = null
	_words = null


func _show_card(info: Dictionary) -> void:
	var big := CardZoom.full_info(info).duplicate()
	big["text_size"] = CARD_TEXT
	_card = CardFace.make(big, CARD_WIDTH)
	_card.name = "BigCard"
	add_child(_card)
	HandCard._pass_mouse(_card)
	var card: CardInstance = info.get("card")
	var terms := TermList.found("\n".join([big.get("text", ""), card.perk_text() if card != null else ""]))
	if not terms.is_empty():
		_words = PanelContainer.new()
		_words.name = "Words"
		_words.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.BLUE_DARK, UiKit.TRIM, 2))
		var column := VBoxContainer.new()
		_words.add_child(column)
		TermList.append(column, terms, TERMS_WIDTH, 15)
		add_child(_words)
		HandCard._pass_mouse(_words)
	_place_card()


## Above the control, else beside it; the words right of the card, else left. All on screen.
func _place_card() -> void:
	var screen := owner_control.get_viewport_rect().size
	var around := owner_control.get_global_transform() * Rect2(Vector2.ZERO, owner_control.size)
	var big := _card.size
	var pos := Vector2(around.get_center().x - big.x / 2.0, around.position.y - big.y - 2.0)
	if pos.y < 0.0:
		pos.x = around.end.x + MARGIN
		if pos.x + big.x > screen.x - MARGIN:
			pos.x = around.position.x - big.x - MARGIN
		pos.y = around.get_center().y - big.y / 2.0
	pos = pos.clamp(Vector2(MARGIN, 0), (screen - big - Vector2(MARGIN, 0)).max(Vector2.ZERO))
	_card.position = pos.round()
	if _words != null:
		_words.reset_size()
		var side := pos.x + big.x + MARGIN
		if side + _words.size.x > screen.x - MARGIN:
			side = pos.x - _words.size.x - MARGIN
		_words.position = Vector2(side, clampf(pos.y, MARGIN, maxf(MARGIN, screen.y - _words.size.y - MARGIN))).round()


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
