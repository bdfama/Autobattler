class_name PlayerSelectHalf
extends Button
## One slanted half of the player selection: the Player's sky, their big picture, the dark foot
## for the texts and, while chosen, rising sparks. The control covers the screen; only the
## half's own shape is drawn and clickable (`set_shape`).

const SCREEN := Vector2(1280, 720)
const ART := "res://art/ui/player_select/big_%s.png"
const ZOOM := 2.0
const PICTURE_TOP := 20.0
const BACK := Color("08050c")
## The sky at cover size, with room to breathe.
const SKY := Vector2(1485, 835)
const BREATH_SECONDS := 7.0
const SPARKS := 14
const SPARK_SECONDS := 4.0
const SHADE_FROM := 324.0
const SHADE_FULL := 570.0
const SHADE := Color(0.031, 0.016, 0.055, 0.88)
const TONE := "shader_type canvas_item;
uniform float saturation = 1.0;
void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(vec3(grey), COLOR.rgb, saturation);
}"

var lit: bool = false
var _right: bool = false
var _shape := PackedVector2Array()
var _light: float = 0.0 ## 0 dim, 1 chosen.
var _time: float = 0.0
var _sky: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _art: Texture2D
var _picture: Control
var _front: Control
var _tone := ShaderMaterial.new()


func setup(player_class: PlayerClassData, right: bool) -> PlayerSelectHalf:
	_right = right
	_sky = player_class.setup_background
	_art = load(ART % player_class.id)
	size = SCREEN
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var shader := Shader.new()
	shader.code = TONE
	_tone.shader = shader
	_picture = _layer(_draw_picture)
	_picture.material = _tone
	_front = _layer(_draw_front)
	mouse_entered.connect(_redraw)
	mouse_exited.connect(_redraw)
	return self


## `top` and `bottom`: where the slanted dividing line meets the edges of the screen.
func set_shape(top: float, bottom: float, light: float) -> void:
	if _right:
		_shape = PackedVector2Array([Vector2(top, 0), Vector2(SCREEN.x, 0), SCREEN, Vector2(bottom, SCREEN.y)])
	else:
		_shape = PackedVector2Array([Vector2.ZERO, Vector2(top, 0), Vector2(bottom, SCREEN.y), Vector2(0, SCREEN.y)])
	_light = light
	_redraw()


## Where the big picture stands: each against its own side of the screen.
func picture_rect() -> Rect2:
	var drawn := _art.get_size() * ZOOM
	return Rect2(Vector2(SCREEN.x - drawn.x if _right else 38.0, PICTURE_TOP), drawn)


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, _shape)


func _process(delta: float) -> void:
	if not lit:
		return
	_time += delta
	_redraw()


func _layer(painter: Callable) -> Control:
	var layer := Control.new()
	layer.size = SCREEN
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.draw.connect(painter.bind(layer))
	add_child(layer)
	return layer


func _redraw() -> void:
	queue_redraw()
	_picture.queue_redraw()
	_front.queue_redraw()


func _draw() -> void:
	draw_colored_polygon(_shape, BACK)
	var breath := 1.0 + 0.07 * (0.5 - 0.5 * cos(_time * TAU / BREATH_SECONDS)) if lit else 1.0
	var rect := Rect2(Vector2(SCREEN.x + 60.0 - SKY.x if _right else -60.0, (SCREEN.y - SKY.y) / 2.0), SKY)
	rect = Rect2(rect.get_center() - SKY * breath / 2.0, SKY * breath)
	# The warrior's sky is mirrored, so its swirl stands behind him.
	_textured(self, _sky, rect, Color(1, 1, 1, lerpf(0.35, 1.0, _light)), not _right)


func _draw_picture(layer: Control) -> void:
	var bright := lerpf(0.55 if is_hovered() else 0.38, 1.0, _light)
	_tone.set_shader_parameter("saturation", lerpf(0.6, 1.0, _light))
	_textured(layer, _art, picture_rect(), Color(bright, bright, bright), false)


## The part of `texture`, laid over `rect`, that falls inside this half.
func _textured(on: CanvasItem, texture: Texture2D, rect: Rect2, color: Color, mirrored: bool) -> void:
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	for part: PackedVector2Array in Geometry2D.intersect_polygons(corners, _shape):
		var uvs := PackedVector2Array()
		for point in part:
			var uv := (point - rect.position) / rect.size
			uvs.append(Vector2(1.0 - uv.x, uv.y) if mirrored else uv)
		on.draw_polygon(part, PackedColorArray([color]), uvs, texture)


func _draw_front(layer: Control) -> void:
	for band: Vector2 in [Vector2(SHADE_FROM, SHADE_FULL), Vector2(SHADE_FULL, SCREEN.y)]:
		var area := PackedVector2Array([Vector2(0, band.x), Vector2(SCREEN.x, band.x), Vector2(SCREEN.x, band.y), Vector2(0, band.y)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(area, _shape):
			var colors := PackedColorArray()
			for point in part:
				colors.append(Color(SHADE, SHADE.a * clampf(inverse_lerp(SHADE_FROM, SHADE_FULL, point.y), 0.0, 1.0)))
			layer.draw_polygon(part, colors)
	if not lit:
		return
	var color := Color("e6d2ff") if _right else Color("ffc06a")
	var from := SCREEN.x * 0.6 if _right else 0.0
	for i in SPARKS:
		var way := fposmod(_time / SPARK_SECONDS + i * 0.618, 1.0)
		var at := Vector2(from + 40 + (i * 151) % 460 + way * 40.0, SCREEN.y - way * 560.0).snapped(Vector2(2, 2))
		if _has_point(at):
			color.a = minf(way / 0.12, (1.0 - way) / 0.2) if way < 0.12 or way > 0.8 else 1.0
			layer.draw_rect(Rect2(at, Vector2(5, 5)), color)
