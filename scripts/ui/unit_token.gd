class_name UnitToken
extends Panel
## A unit on the board: art (or element-colored placeholder), level, HP bar and item dots.

const SIZE := 52

var unit_id: String = ""
## Board cell for heroes in preparation (for dragging).
var cell: Vector2i = Vector2i(-1, -1)
var board: BoardView
var draggable: bool = false
var _hp_bar: ColorRect
var _hp_back: ColorRect
var _status: Label


func setup(display_name: String, element: CardData.Element, art: Texture2D, level: int, is_enemy: bool, items: int = 0) -> UnitToken:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	var color := UiKit.element_color(element)
	var style := UiKit.panel_style(color.darkened(0.2), Color("ff6b6b") if is_enemy else UiKit.GOLD, 2)
	style.set_content_margin_all(0)
	add_theme_stylebox_override("panel", style)
	if art != null:
		var tex := TextureRect.new()
		tex.texture = art
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tex)
	else:
		var initials := UiKit.label(_initials(display_name), 16, UiKit.INK)
		initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(initials)
	if level > 1:
		var lv := UiKit.label("%d" % level, 12, Color("ffd479"))
		lv.position = Vector2(3, 0)
		lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lv)
	for i in items:
		var dot := ColorRect.new()
		dot.color = UiKit.GOLD
		dot.size = Vector2(5, 5)
		dot.position = Vector2(SIZE - 8 - i * 7, 3)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dot)
	_hp_back = ColorRect.new()
	_hp_back.color = Color(0, 0, 0, 0.7)
	_hp_back.position = Vector2(3, SIZE - 8)
	_hp_back.size = Vector2(SIZE - 6, 5)
	_hp_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_back)
	_hp_bar = ColorRect.new()
	_hp_bar.color = Color("ff6b6b") if is_enemy else Color("7fd69c")
	_hp_bar.position = _hp_back.position
	_hp_bar.size = _hp_back.size
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_bar)
	_status = UiKit.label("", 10, Color("ffd479"))
	_status.position = Vector2(3, SIZE - 24)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)
	return self


func set_hp(hp: int, max_hp: int) -> void:
	_hp_bar.size.x = _hp_back.size.x * clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)


func set_status_text(text: String) -> void:
	_status.text = text.left(10)


func pop_number(text: String, color: Color) -> void:
	var number := UiKit.label(text, 18, color)
	number.position = Vector2(6, -6)
	number.z_index = 20
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(number)
	var tween := create_tween()
	tween.tween_property(number, "position:y", -34.0, 0.5)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.5)
	tween.tween_callback(number.queue_free)


func flash() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(2, 2, 2), 0.05)
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)


static func _initials(text: String) -> String:
	var parts := text.split(" ", false)
	if parts.size() >= 2:
		return (parts[0].left(1) + parts[1].left(1)).to_upper()
	return text.left(2)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable:
		return null
	var preview := ColorRect.new()
	preview.color = Color(1, 1, 1, 0.4)
	preview.size = Vector2(SIZE, SIZE)
	set_drag_preview(preview)
	return {"hero_cell": cell}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return board != null and cell != Vector2i(-1, -1) and board.can_drop(cell, data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	board.drop(cell, data)
