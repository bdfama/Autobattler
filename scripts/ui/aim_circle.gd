class_name AimCircle
extends Node2D
## The area of an aimed spell, lying on the floor of the board. Its position is the aim point in
## board coordinates. A circle of r cells is an ellipse of (63.6r, 31.8r at CAMERA 0.75) on screen; a ROW or
## COLUMN is the isometric strip from aim - r to aim + r (cell units) over the whole floor; a CROSS
## is the aimed cell with arms of floor(r) cells along its row and column; a CONE
## has its apex at `origin`, points at the aim and is r long (BattleSim._in_area).

## Half width on screen of a circle of one cell; the half height is half of it.
const CELL_RADIUS := BoardView.CELL_SIZE.x / 2.0 * sqrt(2.0)
const EMPTY_COLOR := Color(0.62, 0.66, 0.68)
const SPIN := 0.6 ## Radians per second.
const MARKS := 16
const CONE_STEPS := 24
const FLASH_SECONDS := 0.4

var radius: float = 1.0
var shape: CardData.AimShape = CardData.AimShape.CIRCLE
## The aim in cell units; lines need it to know where the floor ends.
var aim: Vector2
## Where a cone starts, in cell units.
var origin: Vector2
var color: Color = Color.WHITE
## Nobody inside: drawn grey.
var empty: bool = false
## The hero has to walk there first, or can't: only a dashed outline, in `color`.
var dashed: bool = false
## A card that covers whole cells (Dragon Banner): these are drawn instead of the shape.
var cells: Array[Vector2i] = []
var _turn: float = 0.0


## Half axes of the ellipse on screen for a circle of `cells` cells.
static func half_axes(cells: float) -> Vector2:
	return Vector2(CELL_RADIUS, CELL_RADIUS / 2.0) * cells


## The floor a line covers, as corners in cell units (x0, y0) - (x1, y1).
static func line_area(at: Vector2, cells: float, line: CardData.AimShape) -> Rect2:
	var low := Vector2(-0.5, -0.5)
	var high := Vector2(BattleSim.BOARD_WIDTH - 0.5, BattleSim.BOARD_HEIGHT - 0.5)
	if line == CardData.AimShape.ROW:
		low.y = maxf(at.y - cells, low.y)
		high.y = minf(at.y + cells, high.y)
	else:
		low.x = maxf(at.x - cells, low.x)
		high.x = minf(at.x + cells, high.x)
	return Rect2(low, high - low)


## The cells of a cross, as arm length along the row and the column (TargetRules.in_area).
static func cross_reach(cells: float) -> int:
	return floori(cells + BattleSim.AIM_EPSILON)


## The outline of a cross on the floor in cell units, cut off at the edge of the floor.
static func cross_area(at: Vector2, cells: float) -> PackedVector2Array:
	var middle := at.round()
	var reach := cross_reach(cells) + 0.5
	var floor_area := Rect2(-0.5, -0.5, BattleSim.BOARD_WIDTH, BattleSim.BOARD_HEIGHT)
	var arms: Array[PackedVector2Array] = []
	for half: Vector2 in [Vector2(reach, 0.5), Vector2(0.5, reach)]:
		var arm := Rect2(middle - half, half * 2.0).intersection(floor_area)
		arms.append(PackedVector2Array([arm.position, Vector2(arm.end.x, arm.position.y), arm.end,
			Vector2(arm.position.x, arm.end.y)]))
	return Geometry2D.merge_polygons(arms[0], arms[1])[0]


## A cone on the floor in cell units: the apex, then the arc; cut off at the edge of the floor.
## With the aim on the apex it points up, like a player's cone in the sim.
static func cone_area(apex: Vector2, at: Vector2, length: float) -> PackedVector2Array:
	var direction := at - apex
	if direction.length() <= BattleSim.AIM_EPSILON:
		direction = Vector2.UP
	var half := deg_to_rad(BattleSim.CONE_HALF_ANGLE)
	var points := PackedVector2Array([apex])
	for i in CONE_STEPS + 1:
		points.append(apex + direction.normalized().rotated(lerpf(-half, half, float(i) / CONE_STEPS)) * length)
	var low := Vector2(-0.5, -0.5)
	var high := Vector2(BattleSim.BOARD_WIDTH - 0.5, BattleSim.BOARD_HEIGHT - 0.5)
	var floor_area := PackedVector2Array([low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)])
	var cut := Geometry2D.intersect_polygons(points, floor_area)
	return cut[0] if not cut.is_empty() else points


## The area of an aimed hero skill, lit for a moment when it is cast; frees itself.
static func flash(board: BoardView, area: Dictionary, tint: Color) -> void:
	var circle := AimCircle.new()
	circle.name = "SkillFlash"
	circle.shape = area["shape"]
	circle.radius = area["radius"]
	circle.origin = area["origin"]
	circle.aim = area["aim"]
	circle.color = tint
	circle.position = BoardView.aim_to_point(circle.aim)
	board.add_floor(circle)
	circle.modulate = Color(1.6, 1.6, 1.6)
	var tween := circle.create_tween()
	tween.tween_property(circle, "modulate", Color.WHITE, FLASH_SECONDS * 0.5)
	tween.tween_property(circle, "modulate", Color(1, 1, 1, 0), FLASH_SECONDS * 0.5)
	tween.tween_callback(circle.queue_free)


## The tiny symbol of a shape: cone, ring, horizontal or vertical bar in `box`, on a dark chip.
static func draw_symbol(item: CanvasItem, box: Rect2, symbol: CardData.AimShape, tint: Color) -> void:
	item.draw_rect(box, UiKit.OUTLINE)
	var area := box.grow(-3.0)
	var middle := area.get_center()
	match symbol:
		CardData.AimShape.ROW:
			item.draw_rect(Rect2(area.position.x, middle.y - area.size.y * 0.18, area.size.x, area.size.y * 0.36), tint)
		CardData.AimShape.COLUMN:
			item.draw_rect(Rect2(middle.x - area.size.x * 0.18, area.position.y, area.size.x * 0.36, area.size.y), tint)
		CardData.AimShape.CONE:
			var apex := Vector2(middle.x, area.end.y)
			var points := PackedVector2Array([apex])
			for i in 7:
				points.append(apex + Vector2.UP.rotated(lerpf(-0.65, 0.65, i / 6.0)) * area.size.y)
			item.draw_colored_polygon(points, tint)
		CardData.AimShape.CROSS:
			var bar := area.size * 0.32
			item.draw_rect(Rect2(area.position.x, middle.y - bar.y / 2.0, area.size.x, bar.y), tint)
			item.draw_rect(Rect2(middle.x - bar.x / 2.0, area.position.y, bar.x, area.size.y), tint)
		_:
			item.draw_arc(middle, area.size.x * 0.42, 0.0, TAU, 24, tint, 2.0, true)
			item.draw_circle(middle, area.size.x * 0.14, tint)


## A short flash of the area where a spell landed; frees itself.
static func pulse(board: BoardView, aim: Vector2, cells: float, tint: Color,
		line: CardData.AimShape = CardData.AimShape.CIRCLE) -> void:
	var circle := AimCircle.new()
	circle.radius = cells
	circle.shape = line
	circle.aim = aim
	circle.color = tint
	circle.position = BoardView.aim_to_point(aim)
	board.add_floor(circle)
	var tween := circle.create_tween()
	if line != CardData.AimShape.CIRCLE:
		# A strip does not grow: it lights up, beats once and fades.
		circle.modulate = Color(1.7, 1.7, 1.7)
		tween.tween_property(circle, "modulate", Color.WHITE, 0.25)
		tween.tween_property(circle, "modulate", Color(1.5, 1.5, 1.5), 0.15)
		tween.tween_property(circle, "modulate", Color(1, 1, 1, 0), 0.4)
		tween.tween_callback(circle.queue_free)
		return
	circle.scale = Vector2.ONE * 0.6
	tween.tween_property(circle, "scale", Vector2.ONE * 1.12, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(circle, "modulate:a", 0.0, 0.45)
	tween.tween_callback(circle.queue_free)


func _process(delta: float) -> void:
	if visible:
		_turn = fmod(_turn + delta * SPIN, TAU)
		queue_redraw()


func _draw() -> void:
	var tint := EMPTY_COLOR if empty else color
	var bright := tint.lightened(0.5)
	if not cells.is_empty():
		draw_set_transform(-position)
		OwnSkillMarks.draw_cells(self, cells, color, 0.36)
		draw_set_transform(Vector2.ZERO)
		_draw_aim_point(bright)
		return
	if dashed:
		_draw_dashed()
		return
	if shape == CardData.AimShape.CONE:
		_draw_cone(tint, bright)
		return
	if shape == CardData.AimShape.CROSS:
		_draw_cross(tint, bright)
		return
	if shape != CardData.AimShape.CIRCLE:
		_draw_line_area(tint, bright)
		return
	var r := CELL_RADIUS * radius
	# Drawn as circles and squashed to the floor.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	# Big circles are fainter inside, so the field stays visible through them.
	var fade := clampf(1.6 / maxf(radius, 1.6), 0.55, 1.0)
	draw_circle(Vector2.ZERO, r, Color(tint, 0.18 if empty else 0.34 * fade))
	draw_circle(Vector2.ZERO, r * 0.62, Color(tint, 0.12 * fade))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(0, 0, 0, 0.65), 12.0, true)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, bright, 7.0, true)
	draw_arc(Vector2.ZERO, r - 16.0, 0.0, TAU, 72, Color(bright, 0.7), 2.5, true)
	var marks := maxi(MARKS, roundi(radius * 5.0) * 2) # Same spacing on big circles.
	for i in marks:
		var angle := _turn + TAU * i / marks
		var out := Vector2.from_angle(angle)
		if i % 2 == 0:
			draw_arc(Vector2.ZERO, r - 9.0, angle - 0.11, angle + 0.11, 6, bright, 4.0, true)
		else:
			# A small rune: a diamond between the two rims.
			var at := out * (r - 9.0)
			var side := out.orthogonal() * 4.0
			draw_colored_polygon(PackedVector2Array([at + out * 6.0, at + side, at - out * 6.0, at - side]), bright)
	_draw_aim_point(bright)


## The strip of a ROW or COLUMN, with the same rim, runes and middle as the circle.
func _draw_line_area(tint: Color, bright: Color) -> void:
	var area := line_area(aim, radius, shape)
	var outer := _corners(area)
	draw_colored_polygon(outer, Color(tint, 0.18 if empty else 0.3))
	draw_colored_polygon(_corners(area.grow(-minf(area.size.x, area.size.y) * 0.2)), Color(tint, 0.1))
	outer.append(outer[0])
	draw_polyline(outer, Color(0, 0, 0, 0.65), 9.0, true)
	draw_polyline(outer, bright, 5.0, true)
	var inner := _corners(area.grow(-0.16))
	inner.append(inner[0])
	draw_polyline(inner, Color(bright, 0.7), 2.0, true)
	# Runes running along both long sides.
	var along := Vector2.RIGHT if shape == CardData.AimShape.ROW else Vector2.DOWN
	var across := Vector2.ONE - along
	var length := along.dot(area.size)
	var count := roundi(length * 2.0)
	for i in count:
		var at := fposmod(float(i) / count + _turn / TAU * 2.0, 1.0) * length
		for inset: float in [0.08, across.dot(area.size) - 0.08]:
			var spot := area.position + along * at + across * inset
			var point := _local(spot)
			var step := (_local(spot + along * 0.09) - point)
			var side := (_local(spot + across * 0.06) - point)
			draw_colored_polygon(PackedVector2Array([point + step, point + side, point - step, point - side]), bright)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	_draw_aim_point(bright)


## The cross, with the rim of the strip, a diamond on every cell and the aim point on its middle.
func _draw_cross(tint: Color, bright: Color) -> void:
	var outer := PackedVector2Array()
	for spot in cross_area(aim, radius):
		outer.append(_local(spot))
	draw_colored_polygon(outer, Color(tint, 0.18 if empty else 0.34))
	outer.append(outer[0])
	draw_polyline(outer, Color(0, 0, 0, 0.65), 9.0, true)
	draw_polyline(outer, bright, 5.0, true)
	var middle := aim.round()
	var beat := 0.09 + 0.02 * sin(_turn * 4.0)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for i in range(1, cross_reach(radius) + 1):
			var spot := middle + way * i
			if Geometry2D.is_point_in_polygon(spot, cross_area(aim, radius)):
				draw_colored_polygon(PackedVector2Array([_local(spot - way * beat * 2.0),
					_local(spot + way.orthogonal() * beat), _local(spot + way * beat * 2.0),
					_local(spot - way.orthogonal() * beat)]), bright)
	draw_set_transform(_local(middle), 0.0, Vector2(1.0, 0.5))
	_draw_aim_point(bright)
	draw_set_transform(Vector2.ZERO)


## The cone of a hero skill, with the same rim, runes and middle as the circle.
func _draw_cone(tint: Color, bright: Color) -> void:
	var cells := cone_area(origin, aim, radius)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var rim := PackedVector2Array()
	var middle := Vector2.ZERO
	for cell in cells:
		middle += cell / cells.size()
	for cell in cells:
		outer.append(_local(cell))
		inner.append(_local(middle.lerp(cell, 0.65)))
		rim.append(_local(cell.move_toward(middle, 0.16)))
	draw_colored_polygon(outer, Color(tint, 0.18 if empty else 0.3))
	draw_colored_polygon(inner, Color(tint, 0.1))
	outer.append(outer[0])
	draw_polyline(outer, Color(0, 0, 0, 0.65), 9.0, true)
	draw_polyline(outer, bright, 5.0, true)
	rim.append(rim[0])
	draw_polyline(rim, Color(bright, 0.7), 2.0, true)
	# Runes running from the hero along both edges.
	var direction := aim - origin if aim.distance_to(origin) > BattleSim.AIM_EPSILON else Vector2.UP
	for side: float in [-1.0, 1.0]:
		var edge := direction.normalized().rotated(side * deg_to_rad(BattleSim.CONE_HALF_ANGLE))
		var inward := edge.orthogonal() * -side * 0.09
		var count := roundi(radius * 1.6)
		for i in count:
			var spot := origin + edge * fposmod(float(i) / count + _turn / TAU * 2.0, 1.0) * radius + inward
			if not Geometry2D.is_point_in_polygon(spot, cells):
				continue
			draw_colored_polygon(PackedVector2Array([_local(spot + edge * 0.09), _local(spot + inward * 0.6),
				_local(spot - edge * 0.09), _local(spot - inward * 0.6)]), bright)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	_draw_aim_point(bright)


func _draw_dashed() -> void:
	var points := PackedVector2Array()
	if shape == CardData.AimShape.CONE:
		for cell in cone_area(origin, aim, radius):
			points.append(_local(cell))
	elif shape == CardData.AimShape.CROSS:
		for spot in cross_area(aim, radius):
			points.append(_local(spot))
	elif shape == CardData.AimShape.CIRCLE:
		for i in 48:
			points.append(Vector2.from_angle(TAU * i / 48) * half_axes(radius))
	else:
		points = _corners(line_area(aim, radius, shape))
	draw_colored_polygon(points, Color(color, 0.2))
	points.append(points[0])
	for i in points.size() - 1:
		draw_dashed_line(points[i], points[i + 1], color, 4.0, 11.0)


## A point in cell units relative to this node.
func _local(spot: Vector2) -> Vector2:
	return BoardView.aim_to_point(spot) - BoardView.aim_to_point(aim)


func _corners(area: Rect2) -> PackedVector2Array:
	return PackedVector2Array([_local(area.position), _local(Vector2(area.end.x, area.position.y)),
		_local(area.end), _local(Vector2(area.position.x, area.end.y))])


## Arcs turning the other way around the middle, so the aim point is clear.
func _draw_aim_point(bright: Color) -> void:
	for i in 4:
		var angle := -_turn * 1.5 + TAU * i / 4
		draw_arc(Vector2.ZERO, 16.0, angle, angle + 0.9, 8, Color(bright, 0.8), 2.5, true)
