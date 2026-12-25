class_name HoverOutline
extends Control
## A bright 2 px outline around the sprite of the unit a click would go to: the picture drawn
## in one color at eight offsets behind the body.

const WIDTH := 2.0
const COLOR := Color("fff27a")
const OFFSETS: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1),
	Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
const SHADER := "shader_type canvas_item;
uniform vec4 line_color : source_color = vec4(1.0);
void fragment() { COLOR = vec4(line_color.rgb, texture(TEXTURE, UV).a * line_color.a); }"

static var _shader: Shader
## What to outline: func() -> {"texture": Texture2D (may be null), "rect": Rect2}.
var source: Callable
var _drawn: Array = []


func _init() -> void:
	name = "Outline"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var shaded := ShaderMaterial.new()
	shaded.shader = _shader
	shaded.set_shader_parameter("line_color", COLOR)
	material = shaded
	visible = false


func _ready() -> void:
	set_process(visible)


func set_on(on: bool) -> void:
	visible = on
	set_process(on)
	if on:
		queue_redraw()


func _process(_delta: float) -> void:
	var now: Dictionary = source.call()
	if [now.get("texture"), now.get("rect")] != _drawn: # The body animates and lunges.
		queue_redraw()


func _draw() -> void:
	var now: Dictionary = source.call()
	var texture: Texture2D = now.get("texture")
	var rect: Rect2 = now.get("rect", Rect2())
	_drawn = [now.get("texture"), now.get("rect")]
	for offset in OFFSETS:
		var moved := Rect2(rect.position + offset * WIDTH, rect.size)
		if texture != null:
			draw_texture_rect(texture, moved, false)
		else:
			draw_rect(moved, Color.WHITE)
