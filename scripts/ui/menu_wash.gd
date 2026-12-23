class_name MenuWash
extends ColorRect
## Watercolor sky behind the main menu, with floating islands and drifting specks. Its colors
## flow to those of the chosen element (`set_mood`).

const SHADER: Shader = preload("res://scripts/ui/menu_wash.gdshader")
const WASHES: Texture2D = preload("res://art/backgrounds/menu_wash_layers.png")
const SHAPES: Texture2D = preload("res://art/backgrounds/menu_wash_shapes.png")
const PAPER: Texture2D = preload("res://art/backgrounds/menu_wash_paper.png")
## Share of the way to the new mood per second (exponential).
const FLOW := 1.6
const UNIFORMS: Array[StringName] = [&"sky_top", &"sky_low", &"far_wash", &"middle_wash", &"near_wash", &"front_wash"]
## Per element: the colors for UNIFORMS, dark enough for white text on top.
const MOODS := {
	CardData.Element.LIGHT: ["9a5a86", "d9805a", "c06a62", "4f8796", "2a8290", "17586d"],
	CardData.Element.FIRE: ["7a2f5c", "d9603c", "c4473f", "93345a", "642a5e", "3a1c48"],
	CardData.Element.WATER: ["9a70b8", "6f7cc4", "5f76c0", "3478bd", "1e97bd", "14698c"],
	CardData.Element.LIGHTNING: ["6f78c0", "4f8fc4", "3f86b0", "2f8f9c", "1f7f86", "144a5c"],
	CardData.Element.EARTH: ["a8703f", "a08a4e", "8b7a3f", "5b7f4c", "327256", "1b4c42"],
	CardData.Element.DARK: ["b0609c", "8458ae", "6d4aa6", "4b3f98", "352f80", "1e1c54"],
	CardData.Element.NEUTRAL: ["8a7f96", "74809a", "66748e", "506683", "3b5069", "24344a"],
}

var _now: Array[Color] = []
var _goal: Array[Color] = []
var _time := 0.0
var _pointer := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wash := ShaderMaterial.new()
	wash.shader = SHADER
	wash.set_shader_parameter(&"washes", WASHES)
	wash.set_shader_parameter(&"shapes", SHAPES)
	wash.set_shader_parameter(&"paper", PAPER)
	material = wash
	set_mood(CardData.Element.LIGHT, true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_specks())


## Lets the sky flow to the colors of `element`; `at_once` skips the flow.
func set_mood(element: CardData.Element, at_once: bool = false) -> void:
	_goal.clear()
	for code: String in MOODS[element]:
		_goal.append(Color(code))
	if at_once:
		_now = _goal.duplicate()
		_paint()


func _process(delta: float) -> void:
	_time += delta
	var share := 1.0 - exp(-FLOW * delta)
	for i in _now.size():
		_now[i] = _now[i].lerp(_goal[i], share)
	var half := size / 2.0
	if half.x > 0.0 and half.y > 0.0:
		var aim := ((get_local_mouse_position() - half) / half).clamp(-Vector2.ONE, Vector2.ONE)
		_pointer = _pointer.lerp(aim, share)
	_paint()


func _paint() -> void:
	var wash := material as ShaderMaterial
	for i in UNIFORMS.size():
		wash.set_shader_parameter(UNIFORMS[i], Vector3(_now[i].r, _now[i].g, _now[i].b))
	wash.set_shader_parameter(&"time", _time)
	wash.set_shader_parameter(&"pointer", _pointer)


## Small drops of white paint that float up slowly.
func _specks() -> CPUParticles2D:
	var area := get_viewport_rect().size
	var specks := CPUParticles2D.new()
	specks.position = area / 2.0
	specks.amount = 70
	specks.lifetime = 14.0
	specks.preprocess = 14.0
	specks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	specks.emission_rect_extents = area / 2.0
	specks.direction = Vector2.UP
	specks.spread = 60.0
	specks.gravity = Vector2.ZERO
	specks.initial_velocity_min = 2.0
	specks.initial_velocity_max = 10.0
	specks.scale_amount_min = 0.12
	specks.scale_amount_max = 0.4
	specks.texture = _dot()
	specks.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.3, Color(1, 1, 1, 0.85))
	ramp.add_point(0.7, Color(1, 1, 1, 0.7))
	specks.color_ramp = ramp
	return specks


func _dot() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.6, Color.WHITE)
	var dot := GradientTexture2D.new()
	dot.width = 16
	dot.height = 16
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.gradient = fade
	return dot
