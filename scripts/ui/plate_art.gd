class_name PlateArt
extends Control
## The carved tray of your plate bottom left in a fight and while placing, and the brass shapes
## its parts are drawn with (YouBar, PlayerSkillTiles, EnergyMeter). Drawn in code.

## Screen places of the parts.
const AT := Vector2(4, 596)
const SIZE := Vector2(338, 122)
const YOU_AT := Vector2(8, 560)
const SKILLS_AT := Vector2(122, 596)
const ENERGY_AT := Vector2(10, 693)
const BRASS := Color("c99a4b")
const BRASS_LIGHT := Color("f3d58e")
const BRASS_DARK := Color("6e4d22")
const WOOD := Color("17323a")
const WOOD_DARK := Color("0d1e24")


func _init() -> void:
	name = "Plate"
	position = AT
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var back := rounded(Rect2(Vector2.ZERO, SIZE), 14.0)
	draw_colored_polygon(back, WOOD)
	draw_rect(Rect2(8, SIZE.y - 30, SIZE.x - 16, 24), WOOD_DARK) # The groove of the energy.
	rim(self, back, BRASS)
	for x: float in [110.0, SIZE.x - 14.0]:
		draw_circle(Vector2(x, 12.0), 3.5, BRASS_DARK)
		draw_circle(Vector2(x, 12.0), 2.0, BRASS_LIGHT)


## A closed brass edge with a dark outside and a light line inside.
static func rim(on: CanvasItem, shape: PackedVector2Array, color: Color, width: float = 5.0) -> void:
	var line := shape.duplicate()
	line.append(shape[0])
	line.append(shape[1])
	on.draw_polyline(line, UiKit.OUTLINE, width + 4.0)
	on.draw_polyline(line, color.darkened(0.35), width)
	on.draw_polyline(line, color, width - 2.0)
	on.draw_polyline(line, color.lightened(0.45), 1.0)


static func rounded(area: Rect2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	var corners: Array[Vector2] = [area.position + Vector2(radius, radius),
		Vector2(area.end.x - radius, area.position.y + radius), area.end - Vector2(radius, radius),
		Vector2(area.position.x + radius, area.end.y - radius)]
	for corner in 4:
		for step in 5:
			points.append(corners[corner] + Vector2.from_angle(PI + corner * PI / 2.0 + step * PI / 8.0) * radius)
	return points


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
