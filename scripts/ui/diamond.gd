class_name Diamond
extends Button
## A square button standing on its corner: a skill on the Heroes tab, a charm on the Relics
## tab, an element on the Elements tab. Set the fields, then it draws itself.

const RIM := Color("b98d52")
const HOT := Color("ffe09a")

var fill := Color("0d1416")
var picture: Texture2D
var picture_side := 0.0
var picture_tint := Color.WHITE
## The picture is a painting that fills the diamond instead of an icon inside it.
var cover := false
var rim := RIM
var selected := false:
	set(value):
		selected = value
		queue_redraw()


## `side` is the width and height of the diamond, corner to corner.
func setup(side: float, p_picture: Texture2D, p_picture_side: float, p_fill: Color) -> Diamond:
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	picture = p_picture
	picture_side = p_picture_side
	fill = p_fill
	focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	return self


func _has_point(point: Vector2) -> bool:
	var off := (point - size / 2.0).abs()
	return off.x / (size.x / 2.0) + off.y / (size.y / 2.0) <= 1.0


func _points(inset: float) -> PackedVector2Array:
	var mid := size / 2.0
	return PackedVector2Array([Vector2(mid.x, inset), Vector2(size.x - inset, mid.y),
		Vector2(mid.x, size.y - inset), Vector2(inset, mid.y)])


func _outline(inset: float, color: Color, width: float) -> void:
	var points := _points(inset)
	points.append(points[0])
	draw_polyline(points, color, width)


func _draw() -> void:
	var hot := selected or is_hovered()
	if hot:
		draw_colored_polygon(_points(-7), Color(1.0, 0.72, 0.29, 0.3))
	draw_colored_polygon(_points(0), Color("060d0e"))
	draw_colored_polygon(_points(5), fill)
	_outline(7, HOT if hot else rim, 5.0)
	if picture != null and cover:
		var uvs := PackedVector2Array([Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5)])
		draw_colored_polygon(_points(9), Color.WHITE, uvs, picture)
	elif picture != null:
		var scale_by := picture_side / maxf(picture.get_width(), picture.get_height())
		var drawn := picture.get_size() * scale_by
		draw_texture_rect(picture, Rect2((size - drawn) / 2.0, drawn), false, picture_tint)
