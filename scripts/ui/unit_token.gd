class_name UnitToken
extends Control
## A unit standing on the board: sprite (or an element-colored standee with initials) on a
## soft shadow, with HP and mana bar, level, item dots and marks above its head.
## The control covers the visible body; its feet are at foot().

## Clicked without dragging.
signal clicked

const STANDEE_SIZE := Vector2(64, 80)
## Sprites up to this size are shown at exactly 2x.
const SPRITE_MAX := 64.0
const MIN_BODY := 48.0
const BAR_WIDTH := 48.0
## Body movement of units without an animation sheet, in pixels.
const LUNGE := 14.0
const HOP := 10.0

static var _used_rects: Dictionary = {} ## Texture2D -> Rect2

var unit_id: String = ""
## Board cell the unit stands on.
var cell: Vector2i = Vector2i(-1, -1)
var board: BoardView
var draggable: bool = false
## Direction the unit looks, one of UnitSprite.DIRECTIONS.
var facing: String = "north-east"
var _sprite: UnitSprite
var _body_tween: Tween
var _body_home: Vector2
var _enemy: bool = false
var _curser: bool = false
## Bars and marks, drawn above every body.
var _hud: Control
var _body: Control
var _hp_bar: ColorRect
var _status: Label
var _mana_bar: ColorRect
var _mana_back: ColorRect
var _anim: AnimatedSprite2D
var _mark: Panel
var _pressing: bool = false


func setup(display_name: String, element: CardData.Element, art: Texture2D, level: int, is_enemy: bool, items: int = 0) -> UnitToken:
	_enemy = is_enemy
	facing = "south-west" if is_enemy else "north-east"
	if UnitSprite.has_directions(art):
		_sprite = UnitSprite.new().setup(art, facing)
		_body = _sprite
		_place_sprite()
	elif art != null:
		var tex := TextureRect.new()
		tex.texture = art
		tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var factor := _sprite_scale(art)
		tex.size = art.get_size() * factor
		tex.position = _place_body(_used_rect(art), factor)
		_body = tex
	else:
		_body = _standee(display_name, element)
		_set_body_size(STANDEE_SIZE)
	add_child(_body)

	_hud = Control.new()
	_hud.z_index = 1
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_bar_rect(Color(0, 0, 0, 0.8), Rect2(-BAR_WIDTH / 2.0 - 1, -15, BAR_WIDTH + 2, 7))
	_hp_bar = _bar_rect(Color("ff6b6b") if is_enemy else Color("7fd69c"), Rect2(-BAR_WIDTH / 2.0, -14, BAR_WIDTH, 5))
	_mana_back = _bar_rect(Color(0, 0, 0, 0.8), Rect2(-BAR_WIDTH / 2.0 - 1, -8, BAR_WIDTH + 2, 5))
	_mana_back.visible = false
	_mana_bar = _bar_rect(Color("5ab4ff"), Rect2(-BAR_WIDTH / 2.0, -7, 0, 3))
	_mana_bar.visible = false
	if level > 1:
		var lv := _outlined("%d" % level, 13, UiKit.SAND)
		lv.position = Vector2(-BAR_WIDTH / 2.0 - 12, -21)
		_hud.add_child(lv)
	for i in items:
		var dot := _bar_rect(UiKit.GOLD, Rect2(-BAR_WIDTH / 2.0 + i * 8, -22, 5, 5))
		dot.tooltip_text = ""
	_status = _outlined("", 11, UiKit.SAND)
	_status.size = Vector2(100, 14)
	_status.position = Vector2(-50, -36)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud.add_child(_status)
	_hud.position = Vector2(size.x / 2.0, 0)
	return self


## One placement for every direction and frame, from the default facing, so the feet
## stay put when the unit turns.
func _place_sprite() -> void:
	var texture := _sprite.default_picture()
	_sprite.factor = _sprite_scale(texture)
	_sprite.position = _place_body(_used_rect(texture), _sprite.factor)


## Turns toward a board cell; its own cell or (-1, -1) keeps the facing.
func look_at_cell(target: Vector2i) -> void:
	if target == cell or target == Vector2i(-1, -1):
		return
	facing = UnitSprite.direction_for(cell, target)
	if _sprite != null:
		_sprite.face(facing)


func has_attack_sheet() -> bool:
	return _sprite != null and _sprite.has_sheet(&"attack")


## Attack on the unit at target (may be (-1, -1)): the sheet, or a lunge of the body.
func play_attack(target: Vector2i, speed: float = 1.0) -> void:
	if _sprite == null or _sprite.animation != &"cast":
		look_at_cell(target)
	if has_attack_sheet():
		_sprite.play(&"attack", speed)
		return
	var index := UnitSprite.DIRECTIONS.find(facing)
	# Rows turn clockwise from south; squash to the iso view.
	var way := Vector2.DOWN.rotated(-index * PI / 4.0) * Vector2(1.0, 0.5)
	_move_body(way.normalized() * LUNGE, speed)


func play_cast(target: Vector2i, speed: float = 1.0) -> void:
	look_at_cell(target)
	if _sprite != null and _sprite.has_sheet(&"cast"):
		_sprite.play(&"cast", speed)
		return
	_move_body(Vector2(0, -HOP), speed)


## Moves only the body and back; the token's position belongs to the move tween.
func _move_body(offset: Vector2, speed: float) -> void:
	var body: Variant = _anim if _anim != null else _body
	if _body_tween != null and _body_tween.is_valid():
		_body_tween.kill()
		body.position = _body_home
	if not is_inside_tree():
		return
	_body_home = body.position
	var time := 0.08 / maxf(speed, 0.01)
	_body_tween = create_tween()
	_body_tween.tween_property(body, "position", _body_home + offset, time)
	_body_tween.tween_property(body, "position", _body_home, time)


## The middle of the soles, in local coordinates.
func foot() -> Vector2:
	return Vector2(size.x / 2.0, size.y)


static func _sprite_scale(texture: Texture2D) -> float:
	var longest := maxf(texture.get_width(), texture.get_height())
	return 2.0 if longest <= SPRITE_MAX else SPRITE_MAX * 2.0 / longest


static func _used_rect(texture: Texture2D) -> Rect2:
	if not _used_rects.has(texture):
		var image := texture.get_image()
		var used := Rect2(image.get_used_rect()) if image != null else Rect2()
		_used_rects[texture] = used if used.has_area() else Rect2(Vector2.ZERO, texture.get_size())
	return _used_rects[texture]


func _set_body_size(body: Vector2) -> void:
	custom_minimum_size = body.max(Vector2(MIN_BODY, MIN_BODY))
	size = custom_minimum_size


## Sizes the token to the visible pixels and returns where the sprite's top left goes.
func _place_body(used: Rect2, factor: float) -> Vector2:
	_set_body_size(used.size * factor)
	return foot() - Vector2(used.get_center().x, used.end.y) * factor


func _standee(display_name: String, element: CardData.Element) -> Control:
	var panel := Panel.new()
	panel.size = STANDEE_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := UiKit.element_color(element)
	var style := UiKit.panel_style(color.darkened(0.3), Color("ff6b6b") if _enemy else UiKit.GOLD, 2)
	style.corner_radius_top_left = 28
	style.corner_radius_top_right = 28
	panel.add_theme_stylebox_override("panel", style)
	var initials := _outlined(_initials(display_name), 22, UiKit.INK)
	initials.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(initials)
	return panel


func _bar_rect(color: Color, rect: Rect2) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = color
	bar.position = rect.position
	bar.size = rect.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(bar)
	return bar


static func _outlined(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _draw() -> void:
	draw_set_transform(foot(), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.18))
	draw_circle(Vector2.ZERO, 27.0, Color(0, 0, 0, 0.28))
	if _curser:
		draw_arc(Vector2.ZERO, 38.0, 0.0, TAU, 32, UiKit.CURSE_COLOR.lightened(0.45), 5.0)


## Nature / Mech badge of a hero.
func set_origin(origin: CardInstance.Origin) -> void:
	if origin == CardInstance.Origin.NONE:
		return
	if origin == CardInstance.Origin.HYBRID and _sprite != null:
		_sprite.set_hybrid(true)
		_place_sprite()
		_hud.position = Vector2(size.x / 2.0, 0)
	var badge := UiKit.origin_badge(origin)
	badge.position = Vector2(BAR_WIDTH / 2.0 + 3, -18)
	_hud.add_child(badge)


## Element mark left by your damage (a colored dot); NEUTRAL hides it.
func set_mark(element: CardData.Element) -> void:
	if _mark == null:
		_mark = Panel.new()
		_mark.size = Vector2(12, 12)
		_mark.position = Vector2(BAR_WIDTH / 2.0 - 6, -29)
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hud.add_child(_mark)
	_mark.visible = element != CardData.Element.NEUTRAL
	var style := StyleBoxFlat.new()
	style.bg_color = UiKit.element_color(element).lightened(0.2)
	style.border_color = Color.WHITE
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	_mark.add_theme_stylebox_override("panel", style)


## Animated unit sprite (UnitData.sprite_frames): loops "idle", plays "hit" when damaged.
## Call before the token is put on the board, it changes the body size.
func set_animation(frames: SpriteFrames) -> void:
	if frames == null or not frames.has_animation(&"idle"):
		return
	_body.visible = false
	var first := frames.get_frame_texture(&"idle", 0)
	var factor := _sprite_scale(first)
	_anim = AnimatedSprite2D.new()
	_anim.sprite_frames = frames
	_anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anim.centered = false
	_anim.scale = Vector2.ONE * factor
	_anim.position = _place_body(_used_rect(first), factor)
	_hud.position = Vector2(size.x / 2.0, 0)
	add_child(_anim)
	move_child(_anim, 0)
	_anim.play(&"idle")
	_anim.animation_finished.connect(func() -> void: _anim.play(&"idle"))


func play_hit() -> void:
	if _anim != null and _anim.sprite_frames.has_animation(&"hit"):
		_anim.play(&"hit")


func set_hp(hp: int, max_hp: int) -> void:
	_hp_bar.size.x = BAR_WIDTH * clampf(float(hp) / maxf(max_hp, 1), 0.0, 1.0)


## Purple ring under the elite leader that curses you.
func mark_curser() -> void:
	_curser = true
	queue_redraw()


## Shows the mana bar (hidden when max_mana is 0). Curse mana is purple.
func set_mana(mana: int, max_mana: int, is_curse: bool = false) -> void:
	_mana_back.visible = max_mana > 0
	_mana_bar.visible = max_mana > 0
	_mana_bar.color = Color("c77dff") if is_curse else Color("5ab4ff")
	_mana_bar.size.x = BAR_WIDTH * clampf(float(mana) / maxf(max_mana, 1), 0.0, 1.0)


func set_status_text(text: String) -> void:
	_status.text = text.left(16)


func pop_number(text: String, color: Color, font_size: int = 18) -> void:
	var number := _outlined(text, font_size, color)
	number.position = Vector2(size.x / 2.0 - 16, 4)
	number.z_index = 20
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


## A see-through copy of the body that follows the pointer.
func drag_preview() -> Control:
	var preview := Control.new()
	var copy: Control
	if _sprite != null and _sprite.visible:
		copy = TextureRect.new()
		(copy as TextureRect).texture = _sprite.picture()
		(copy as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		copy.size = _sprite.size
	elif _body is TextureRect and _body.visible:
		copy = (_body as TextureRect).duplicate() as TextureRect
	else:
		var box := ColorRect.new()
		box.color = Color(1, 1, 1, 0.4)
		box.size = size
		copy = box
	copy.position = -copy.size / 2.0
	copy.modulate.a = 0.6
	preview.add_child(copy)
	return preview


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
	set_drag_preview(drag_preview())
	return {"hero_cell": cell}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if board == null or cell == Vector2i(-1, -1):
		return false
	return board.can_drop(board.drop_target(cell, get_global_transform_with_canvas() * at_position, data), data)


func _drop_data(at_position: Vector2, data: Variant) -> void:
	board.drop(board.drop_target(cell, get_global_transform_with_canvas() * at_position, data), data)
