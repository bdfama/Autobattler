class_name UnitToken
extends Panel
## A unit on the board: art (or element-colored placeholder), level, HP bar and item dots.

## Clicked without dragging.
signal clicked

const SIZE := 52

var unit_id: String = ""
## Board cell for heroes in preparation (for dragging).
var cell: Vector2i = Vector2i(-1, -1)
var board: BoardView
var draggable: bool = false
var _hp_bar: ColorRect
var _hp_back: ColorRect
var _status: Label
var _mana_bar: ColorRect
var _mana_back: ColorRect
var _anim: AnimatedSprite2D
var _art_rect: TextureRect
var _initials_text: String = ""
var _mark: Panel
var _pressing: bool = false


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
		_art_rect = tex
	else:
		_initials_text = _initials(display_name)
		var initials := UiKit.label(_initials_text, 16, UiKit.INK)
		initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(initials)
	if level > 1:
		var lv := UiKit.label("%d" % level, 12, UiKit.SAND)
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
	_mana_back = ColorRect.new()
	_mana_back.color = Color(0, 0, 0, 0.7)
	_mana_back.position = Vector2(3, SIZE - 4)
	_mana_back.size = Vector2(SIZE - 6, 3)
	_mana_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mana_back.visible = false
	add_child(_mana_back)
	_mana_bar = ColorRect.new()
	_mana_bar.color = Color("5ab4ff")
	_mana_bar.position = _mana_back.position
	_mana_bar.size = Vector2(0, 3)
	_mana_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mana_bar.visible = false
	add_child(_mana_bar)
	_status = UiKit.label("", 10, UiKit.SAND)
	_status.position = Vector2(3, SIZE - 24)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)
	return self


## Natural / Mechanic badge of a hero.
func set_origin(origin: CardInstance.Origin) -> void:
	if origin == CardInstance.Origin.NONE:
		return
	var badge := UiKit.origin_badge(origin)
	badge.position = Vector2(SIZE - badge.size.x - 2, 10)
	add_child(badge)


## Element mark left by your damage (a colored dot); NEUTRAL hides it.
func set_mark(element: CardData.Element) -> void:
	if _mark == null:
		_mark = Panel.new()
		_mark.size = Vector2(12, 12)
		_mark.position = Vector2(SIZE - 11, 24)
		_mark.z_index = 2
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_mark)
	_mark.visible = element != CardData.Element.NEUTRAL
	var style := StyleBoxFlat.new()
	style.bg_color = UiKit.element_color(element).lightened(0.2)
	style.border_color = Color.WHITE
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	_mark.add_theme_stylebox_override("panel", style)


## Animated unit sprite (UnitData.sprite_frames): loops "idle", plays "hit" when damaged.
func set_animation(frames: SpriteFrames) -> void:
	if frames == null or not frames.has_animation(&"idle"):
		return
	if _art_rect != null:
		_art_rect.visible = false
	for child in get_children():
		if child is Label and child.text == _initials_text:
			child.visible = false
	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = frames
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.position = Vector2(SIZE, SIZE) / 2.0
	var frame_size := frames.get_frame_texture(&"idle", 0).get_size()
	_anim.scale = Vector2.ONE * minf(SIZE / frame_size.x, SIZE / frame_size.y)
	add_child(_anim)
	move_child(_anim, 0)
	_anim.play(&"idle")
	_anim.animation_finished.connect(func() -> void: _anim.play(&"idle"))


func play_hit() -> void:
	if _anim != null and _anim.sprite_frames.has_animation(&"hit"):
		_anim.play(&"hit")


func set_hp(hp: int, max_hp: int) -> void:
	_hp_bar.size.x = _hp_back.size.x * clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)


## Purple border for the elite leader that curses you.
func mark_curser() -> void:
	var style := (get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.border_color = UiKit.CURSE_COLOR.lightened(0.3)
	style.set_border_width_all(4)
	add_theme_stylebox_override("panel", style)


## Shows the mana bar (hidden when max_mana is 0). Curse mana is purple.
func set_mana(mana: int, max_mana: int, is_curse: bool = false) -> void:
	_mana_back.visible = max_mana > 0
	_mana_bar.visible = max_mana > 0
	_mana_bar.color = Color("c77dff") if is_curse else Color("5ab4ff")
	_mana_bar.size.x = _mana_back.size.x * clampf(float(mana) / maxf(max_mana, 1), 0.0, 1.0)


func set_status_text(text: String) -> void:
	_status.text = text.left(10)


func pop_number(text: String, color: Color, font_size: int = 18) -> void:
	var number := UiKit.label(text, font_size, color)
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


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
		elif _pressing:
			_pressing = false
			clicked.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_pressing = false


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
