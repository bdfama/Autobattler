class_name RecipeWheel
extends Control
## The wheel of a recipe: equal parts with their factor, a pointer at the top. `angle` turns it;
## with `lit` >= 0 the other parts are dimmed.

var values := PackedFloat32Array()
var angle := 0.0
var lit := -1


## The angle that puts part `part` under the pointer after `turns` full turns.
func end_angle(part: int, turns: int = 5) -> float:
	return -PI / 2.0 - part * TAU / values.size() + TAU * turns


## The part under the pointer now.
func part_at_top() -> int:
	return posmod(roundi((-PI / 2.0 - angle) / (TAU / values.size())), values.size())


func turn_to(to: float, lit_part: int = -1) -> void:
	angle = to
	lit = lit_part
	queue_redraw()


func _draw() -> void:
	if values.is_empty():
		return
	var center := size / 2.0
	var radius := size.x / 2.0
	draw_circle(center, radius, UiKit.OUTLINE)
	draw_circle(center, radius * 0.95, UiKit.TRIM)
	draw_circle(center, radius * 0.86, UiKit.OUTLINE)
	var steps: Array = []
	for value in values:
		if not steps.has(value):
			steps.append(value)
	steps.sort()
	var colors := RecipeKit.wheel_colors(values)
	var span := TAU / values.size()
	for i in values.size():
		var color: Color = colors[mini(steps.find(values[i]), colors.size() - 1)]
		if lit >= 0 and i != lit:
			color = color.darkened(0.65)
		var points := PackedVector2Array([center])
		for step in 9:
			var a := angle + (i - 0.5) * span + 0.012 + (span - 0.024) * step / 8.0
			points.append(center + Vector2.from_angle(a) * radius * 0.84)
		draw_colored_polygon(points, color)
	for i in values.size():
		var a := angle + (i + 0.5) * span
		draw_rect(Rect2(center + Vector2.from_angle(a) * radius * 0.905 - Vector2(6, 6), Vector2(12, 12)), UiKit.TRIM_LIGHT)
	var font := UiKit.title_font()
	for i in values.size():
		var a := angle + i * span
		var text := RecipeKit.factor_text(snappedf(values[i], 0.01))
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		draw_set_transform(center + Vector2.from_angle(a) * radius * 0.6, a + PI / 2.0)
		draw_string_outline(font, Vector2(-width / 2.0, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, 10, UiKit.OUTLINE)
		draw_string(font, Vector2(-width / 2.0, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("fff6df"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(center, radius * 0.17, UiKit.TRIM_LIGHT)
	draw_circle(center, radius * 0.11, Color("8a4a26"))
	var top := Vector2(center.x, 0)
	var pointer := PackedVector2Array([top + Vector2(-24, -22), top + Vector2(24, -22), top + Vector2(0, 30)])
	draw_colored_polygon(pointer, UiKit.TRIM_LIGHT)
	draw_polyline(pointer + PackedVector2Array([pointer[0]]), UiKit.OUTLINE, 3.0)
