class_name PlateArt
extends Control
## Your plate bottom left in a fight and while placing (plate.png), with the cards in your hand
## in its right box. Also the shapes its parts are drawn with (PlayerPortrait, PlayerSkillTiles).

const AT := Vector2(2, 528)
const ART := preload("res://art/ui/frames/plate.png")
## The two round sockets of your own skills and the groove of the energy, on the screen.
const SOCKETS: Array[Vector2] = [Vector2(177, 644), Vector2(248, 644)]
const ENERGY_AT := Vector2(141, 680)
const HAND_BOX := Rect2(289, 616, 45, 58)
const BRASS := Color("c99a4b")
const BRASS_LIGHT := Color("f3d58e")
const BRASS_DARK := Color("6e4d22")
const WOOD_DARK := Color("0d1e24")

var _hand: Label


func _init() -> void:
	name = "Plate"
	position = AT
	size = ART.get_size()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand = UiKit.heading("", 20, UiKit.INK)
	_hand.name = "HandCount"
	_hand.position = HAND_BOX.position - AT + Vector2(0, 32)
	_hand.size = Vector2(HAND_BOX.size.x, 24)
	_hand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hand.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_hand.add_theme_constant_override("outline_size", 4)
	_hand.mouse_filter = Control.MOUSE_FILTER_PASS
	_hand.tooltip_text = "Cards in your hand"
	add_child(_hand)
	var icon := UiKit.icon("hand", 32)
	icon.position = Vector2((HAND_BOX.size.x - 32) / 2.0, -32)
	icon.size = Vector2(32, 32)
	_hand.add_child(icon)
	_hand.visible = false


## Orange when the hand is full.
func show_hand(held: int, limit: int) -> void:
	_hand.text = "%d/%d" % [held, limit]
	_hand.add_theme_color_override("font_color", Color("ff8a5c") if held >= limit else UiKit.INK)
	_hand.visible = true


func hide_hand() -> void:
	_hand.visible = false


func hand_text() -> String:
	return _hand.text


func _draw() -> void:
	draw_texture(ART, Vector2.ZERO)


## A closed brass edge with a dark outside and a light line inside.
static func rim(on: CanvasItem, shape: PackedVector2Array, color: Color, width: float = 5.0) -> void:
	var line := shape.duplicate()
	line.append(shape[0])
	line.append(shape[1])
	on.draw_polyline(line, UiKit.OUTLINE, width + 4.0)
	on.draw_polyline(line, color.darkened(0.35), width)
	on.draw_polyline(line, color, width - 2.0)
	on.draw_polyline(line, color.lightened(0.45), 1.0)


## A window with a round arch on top.
static func arch(area: Rect2, rise: float) -> PackedVector2Array:
	var points: PackedVector2Array = [Vector2(area.position.x, area.end.y)]
	var center := Vector2(area.get_center().x, area.position.y + rise)
	for step in 17:
		var angle := PI + step * PI / 16.0
		points.append(center + Vector2(cos(angle) * area.size.x / 2.0, sin(angle) * rise))
	points.append(area.end)
	return points


## An energy crystal filled from below to `fill` (0..1); the rest is its dark socket.
static func crystal(on: CanvasItem, center: Vector2, area: Vector2, fill: float, color: Color) -> void:
	var half := area / 2.0
	var shape: PackedVector2Array = [center + Vector2(0, -half.y), center + Vector2(half.x, -half.y * 0.45),
		center + Vector2(half.x, half.y * 0.45), center + Vector2(0, half.y),
		center + Vector2(-half.x, half.y * 0.45), center + Vector2(-half.x, -half.y * 0.45)]
	on.draw_colored_polygon(shape, Color("07131c"))
	if fill > 0.02:
		var level := Rect2(center + Vector2(-half.x, half.y - area.y * fill), Vector2(area.x, area.y * fill))
		var below: PackedVector2Array = [level.position, Vector2(level.end.x, level.position.y), level.end,
			Vector2(level.position.x, level.end.y)]
		for part in Geometry2D.intersect_polygons(shape, below):
			on.draw_colored_polygon(part, color)
		if fill >= 0.98: # Facets of a whole one.
			on.draw_colored_polygon(PackedVector2Array([shape[0], center, shape[5]]), color.lightened(0.55))
			on.draw_colored_polygon(PackedVector2Array([shape[5], center, shape[4]]), color.lightened(0.25))
			on.draw_colored_polygon(PackedVector2Array([shape[2], shape[3], center]), color.darkened(0.3))
	var line := shape.duplicate()
	line.append(shape[0])
	on.draw_polyline(line, UiKit.OUTLINE, 3.0)
	on.draw_polyline(line, color.lightened(0.4) if fill >= 0.98 else Color("35505e"), 1.0)
