class_name RangeArea
extends Node2D
## How far a hero can cast, lying on the floor of the board: a light dashed area around the
## hero, its ring, and when the aim is too far the footsteps to the cell it will walk to, with a
## ghost of the hero there.

const AREA := Color("fff6df")
const WALK := Color("ff9a3c")
const STEPS := 60

## The hero's cell in cell units.
var hero: Vector2
var reach: float = 0.0
var color: Color = Color.WHITE
## Where the hero walks to before casting; NO_AIM when in range.
var destination: Vector2 = BattleSim.NO_AIM
var _ghost := TextureRect.new()


func _init() -> void:
	name = "RangeArea"
	visible = false
	_ghost.name = "Ghost"
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.modulate = Color(1, 0.85, 0.65, 0.6)
	_ghost.visible = false
	add_child(_ghost)


## `token` draws the ghost.
func show_range(p_hero: Vector2i, p_reach: float, p_color: Color, walk_to: Vector2, token: UnitToken) -> void:
	hero = Vector2(p_hero)
	reach = p_reach
	color = p_color
	destination = walk_to
	visible = true
	var picture: Dictionary = token.body_picture() if token != null and walk_to != BattleSim.NO_AIM else {}
	_ghost.visible = not picture.is_empty()
	if _ghost.visible:
		var rect: Rect2 = picture["rect"]
		_ghost.texture = picture["texture"]
		_ghost.size = rect.size
		_ghost.position = BoardView.aim_to_point(walk_to) - token.foot() + rect.position
	queue_redraw()


func hide_range() -> void:
	visible = false
	destination = BattleSim.NO_AIM


## The floor within reach, cut off at the edges.
func outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	var low := Vector2(-0.5, -0.5)
	var high := Vector2(BattleSim.BOARD_WIDTH - 0.5, BattleSim.BOARD_HEIGHT - 0.5)
	for i in STEPS:
		var spot := hero + Vector2.from_angle(TAU * i / STEPS) * (reach + BattleSim.CAST_TOLERANCE + 0.25)
		points.append(BoardView.aim_to_point(spot.clamp(low, high)))
	return points


func _draw() -> void:
	var points := outline()
	draw_colored_polygon(points, Color(AREA, 0.14))
	for i in points.size():
		var from := points[i]
		var to := points[(i + 1) % points.size()]
		if from.distance_to(to) > 1.0:
			draw_line(from, from.lerp(to, 0.6), Color(AREA, 0.9), 3.0)
	var feet := BoardView.aim_to_point(hero)
	_ring(feet, color, 5.0)
	if destination == BattleSim.NO_AIM:
		return
	var to := BoardView.aim_to_point(destination)
	var steps := maxi(3, int(feet.distance_to(to) / 20.0))
	var along := (to - feet).normalized()
	for i in range(1, steps):
		var at := feet.lerp(to, float(i) / steps) + along.orthogonal() * (6.0 if i % 2 == 0 else -6.0)
		draw_set_transform(at, along.angle())
		draw_rect(Rect2(-8, -5, 16, 10), UiKit.OUTLINE)
		draw_rect(Rect2(-6, -3, 8, 6), WALK.lightened(0.3))
		draw_rect(Rect2(3, -3, 3, 6), WALK.lightened(0.3))
		draw_set_transform(Vector2.ZERO)
	_ring(to, WALK, 4.0)


func _ring(at: Vector2, tint: Color, width: float) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 40.0 * BoardView.CAMERA, 0.0, TAU, 40, tint, width, true)
	draw_set_transform(Vector2.ZERO)
