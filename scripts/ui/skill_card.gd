class_name SkillCard
extends Control
## A skill waiting to be played, beside the hand. Grey while it charges, color rising from the
## bottom; ready it glows and a bar runs down until it casts by itself. It only knows a charge,
## so any source can fill it.

## The left button went down on the card, at this screen position.
signal pressed(at: Vector2)

const HEIGHT := 84.0
const SHADER_CODE := "shader_type canvas_item;
uniform float fill = 0.0;
uniform float height = 52.0;
varying float local_y;
void vertex() { local_y = VERTEX.y; }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (local_y < height * (1.0 - fill)) {
		float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		c.rgb = vec3(g) * 0.55;
	}
	COLOR = c;
}"

static var _shader: Shader

var charge: float = 0.0
var is_ready: bool = false
var playable: bool = true
var time_left: float = 1.0
var seconds_left: float = 0.0
var element: int = CardData.Element.NEUTRAL
## Popup of the skill, see SkillInfo.make().
var info: Dictionary = {}
## CardData.AimShape of the next skill, -1 when it is not aimed.
var shape: int = -1
## The player is aiming this card.
var aiming: bool = false
var _symbol := Control.new()
var _picture := TextureRect.new()
var _icon: TextureRect
var _counter: Label
var _key: Label
var _material := ShaderMaterial.new()
var _clock: float = 0.0
var _side: float = 52.0


func setup(width: float, texture: Texture2D, p_element: int) -> SkillCard:
	element = p_element
	size = Vector2(width, HEIGHT)
	custom_minimum_size = size
	pivot_offset = size / 2.0
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	_side = minf(width - 8.0, 52.0)
	_material.shader = _shader
	_material.set_shader_parameter("height", _side)
	_picture.name = "Picture"
	_picture.texture = texture
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.position = Vector2((width - _side) / 2.0, 5)
	_picture.size = Vector2(_side, _side)
	_picture.material = _material
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	if element != CardData.Element.NEUTRAL:
		_icon = MultView.element_icon(element, 18)
		_icon.position = Vector2(1, 1)
		_icon.size = Vector2(18, 18)
		add_child(_icon)
	_counter = UiKit.heading("", 16, UiKit.INK)
	_counter.name = "Counter"
	_counter.position = Vector2(0, 56)
	_counter.size = Vector2(width, 22)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_counter.add_theme_constant_override("outline_size", 5)
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_counter)
	_key = UiKit.small_label("", 12, UiKit.INK)
	_key.name = "Key"
	_key.position = Vector2(4, 42)
	_key.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_key.add_theme_constant_override("outline_size", 4)
	_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_key)
	_symbol.name = "Shape"
	_symbol.position = Vector2(width - 19, 37)
	_symbol.size = Vector2(18, 18)
	_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_symbol.visible = false
	_symbol.draw.connect(func() -> void:
		if shape >= 0:
			AimCircle.draw_symbol(_symbol, Rect2(Vector2.ZERO, _symbol.size), shape as CardData.AimShape, Color.WHITE))
	add_child(_symbol)
	mouse_entered.connect(func() -> void:
		if not info.is_empty():
			SkillInfo.show_for(self, info))
	mouse_exited.connect(func() -> void: CardReadout.hide_for(self))
	tree_exiting.connect(func() -> void: CardReadout.hide_for(self))
	return self


## `key` is the number key that plays it, 0 for none. `blocked` is why it can't be played.
func set_state(p_charge: float, p_ready: bool, p_playable: bool, p_time_left: float, p_seconds: float,
		key: int = 0, blocked: String = "") -> void:
	var became := p_ready and not is_ready
	charge = 1.0 if p_ready else clampf(p_charge, 0.0, 1.0)
	is_ready = p_ready
	playable = p_playable
	time_left = p_time_left
	seconds_left = p_seconds
	_material.set_shader_parameter("fill", 0.0 if is_ready and not playable else charge)
	if not is_ready:
		_counter.text = "%d%%" % floori(charge * 100.0)
		_counter.add_theme_color_override("font_color", UiKit.MUTED)
	elif not playable:
		_counter.text = blocked
		_counter.add_theme_color_override("font_color", UiKit.WORSE)
	else:
		_counter.text = "%ds" % ceili(seconds_left)
		_counter.add_theme_color_override("font_color", Color.WHITE)
	_key.text = str(key) if key > 0 and is_ready else ""
	if became:
		Sfx.play("card", 1.5)
		if is_inside_tree():
			scale = Vector2.ONE * 1.3
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


## Other words than set_state() gives: under the picture and for the key.
func set_words(counter: String, key: String) -> void:
	_counter.text = counter
	_key.text = key


func set_shape(p_shape: int) -> void:
	if shape == p_shape:
		return
	shape = p_shape
	_symbol.visible = shape >= 0
	_symbol.queue_redraw()


func set_aiming(on: bool) -> void:
	if aiming == on:
		return
	aiming = on
	queue_redraw()


func _process(delta: float) -> void:
	if is_ready and playable:
		_clock += delta
		queue_redraw()


func _draw() -> void:
	var color := UiKit.element_color(element as CardData.Element) if element != CardData.Element.NEUTRAL else UiKit.TRIM_LIGHT
	var box := Rect2(Vector2.ZERO, size)
	var live := is_ready and playable
	if live:
		var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
		draw_rect(box.grow(3.0 + pulse * 2.0), Color(color.lightened(0.35), 0.35 + 0.3 * pulse))
	if aiming:
		draw_rect(box.grow(5.0), Color.WHITE)
	draw_rect(box, UiKit.OUTLINE)
	var inner := box.grow(-2.0)
	draw_rect(inner, Color("2b3537"))
	if not (is_ready and not playable):
		var height := roundf(inner.size.y * charge)
		draw_rect(Rect2(inner.position.x, inner.end.y - height, inner.size.x, height), color.darkened(0.45 if live else 0.6))
		if not is_ready and height > 1.0:
			draw_rect(Rect2(inner.position.x, inner.end.y - height, inner.size.x, 2), color.lightened(0.2))
	draw_rect(inner, color.lightened(0.3) if live else UiKit.DISABLED_TRIM, false, 2.0)
	if live:
		var bar := Rect2(4, HEIGHT - 7, size.x - 8, 4)
		draw_rect(bar, UiKit.OUTLINE)
		draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * time_left), bar.size.y)), Color("ffd23f"))


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		accept_event()
		pressed.emit(click.global_position)
