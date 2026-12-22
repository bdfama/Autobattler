class_name AimCircle
extends Node2D
## The circle of an aimed spell, lying on the floor of the board. Its position is in board
## coordinates; a radius of r cells is an ellipse of (84.85r, 42.43r) on screen.

## Half width on screen of a circle of one cell; the half height is half of it.
const CELL_RADIUS := 60.0 * sqrt(2.0)
const EMPTY_COLOR := Color(0.62, 0.66, 0.68)
const SPIN := 0.6 ## Radians per second.
const MARKS := 16

var radius: float = 1.0
var color: Color = Color.WHITE
## Nobody inside: drawn grey.
var empty: bool = false
var _turn: float = 0.0


## Half axes of the ellipse on screen for a circle of `cells` cells.
static func half_axes(cells: float) -> Vector2:
	return Vector2(CELL_RADIUS, CELL_RADIUS / 2.0) * cells


## A short flash of the circle where a spell landed; frees itself.
static func pulse(board: BoardView, aim: Vector2, cells: float, tint: Color) -> void:
	var circle := AimCircle.new()
	circle.radius = cells
	circle.color = tint
	circle.position = BoardView.aim_to_point(aim)
	circle.scale = Vector2.ONE * 0.6
	board.add_floor(circle)
	var tween := circle.create_tween()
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
	# The same turning the other way around the middle, so the aim point is clear.
	for i in 4:
		var angle := -_turn * 1.5 + TAU * i / 4
		draw_arc(Vector2.ZERO, 16.0, angle, angle + 0.9, 8, Color(bright, 0.8), 2.5, true)
