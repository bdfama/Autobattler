class_name LiveNumber
extends Control
## The damage a card that grows with your build does now, on its picture: sword and number.
## It turns UiKit.BETTER above the base and pops when it rises. `set_glow` lights it up and
## shakes it.

const POP := 1.6
const POP_SECONDS := 0.3
const SHAKE := 2.0 ## Pixels at full glow.

var value: int = -1
var base: int = -1
var glow: float = 0.0
var _plate := PanelContainer.new()
var _style := StyleBoxFlat.new()
var _label := Label.new()
var _icon: Control
var _pop: Tween


func _init() -> void:
	name = "LiveNumber"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style.bg_color = CardFace.PLATE
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(4)
	_style.content_margin_left = 3
	_style.content_margin_right = 5
	_plate.add_theme_stylebox_override("panel", _style)
	add_child(_plate)
	set_process(false)


## Once, before show_value: the text size in pixels.
func setup(font_size: int) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 2)
	_plate.add_child(row)
	_icon = UiKit.icon("sword", roundi(font_size * 0.7))
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon)
	_label.name = "Value"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", UiKit.title_font())
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	row.add_child(_label)


func show_value(p_value: int, p_base: int) -> void:
	value = p_value
	base = p_base
	_label.text = str(value)
	_paint()
	_plate.reset_size()


## The height of the plate, to place it.
func plate_height() -> float:
	return _plate.get_combined_minimum_size().y


func above_base() -> bool:
	return value > base


func pop() -> void:
	if not is_inside_tree():
		return
	if _pop != null:
		_pop.kill()
	_plate.pivot_offset = _plate.size / 2.0
	_plate.scale = Vector2.ONE * POP
	_pop = create_tween()
	_pop.tween_property(_plate, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func popping() -> bool:
	return _pop != null and _pop.is_running()


## 0 = none, 1 = the strongest glow and shake.
func set_glow(strength: float) -> void:
	glow = clampf(strength, 0.0, 1.0)
	set_process(glow > 0.0)
	_plate.position = Vector2.ZERO
	_paint()


func _paint() -> void:
	var color := UiKit.BETTER if above_base() else UiKit.INK
	_label.add_theme_color_override("font_color", color)
	_style.border_color = color if above_base() or glow > 0.0 else UiKit.OUTLINE
	_style.shadow_color = Color(UiKit.GLOW, 0.9 * glow)
	_style.shadow_size = roundi(18.0 * glow)


func _process(_delta: float) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	_plate.position = Vector2(sin(time * 61.0), cos(time * 47.0)) * SHAKE * glow
