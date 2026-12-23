class_name RibbonButton
extends Button
## A large ribbon that comes in from the side of the screen, with a notch in its loose end.

const RIM := 4.0
const NOTCH := 24.0

var _fill: Color
var _from_left: bool


func setup(p_text: String, fill: Color, from_left: bool, area: Vector2, font_size: int) -> RibbonButton:
	_fill = fill
	_from_left = from_left
	size = area
	custom_minimum_size = area
	focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# A label, because the ribbon is drawn over the button's own text.
	var words := UiKit.title(p_text)
	words.name = "Words"
	words.add_theme_font_size_override("font_size", font_size)
	words.add_theme_color_override("font_color", UiKit.INK)
	words.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	words.add_theme_constant_override("outline_size", 6)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.position = Vector2(0.0 if from_left else NOTCH, -2)
	words.size = Vector2(area.x - NOTCH, area.y)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(words)
	return self


func _draw() -> void:
	var fill := _fill
	var rim := UiKit.TRIM_LIGHT
	if disabled:
		fill = UiKit.DISABLED_FILL
		rim = UiKit.DISABLED_TRIM
	elif is_hovered():
		fill = fill.lightened(0.15)
	draw_colored_polygon(_shape(Vector2(0, 5), 0.0), Color(0, 0, 0, 0.5))
	draw_colored_polygon(_shape(Vector2.ZERO, 0.0), rim)
	draw_colored_polygon(_shape(Vector2.ZERO, RIM), fill)


func _shape(by: Vector2, inset: float) -> PackedVector2Array:
	var end := size.x - inset * 2.2
	var points := PackedVector2Array([Vector2(0, inset), Vector2(end, inset), Vector2(end - NOTCH, size.y / 2.0),
		Vector2(end, size.y - inset), Vector2(0, size.y - inset)])
	for i in points.size():
		points[i] = (points[i] if _from_left else Vector2(size.x - points[i].x, points[i].y)) + by
	return points
