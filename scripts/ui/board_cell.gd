class_name BoardCell
extends Control
## One diamond of the board. Forwards drops to the BoardView, and clicks and drags to the
## unit that stands on it. Invisible, except for a small mark where a hero can stand
## and the glow of a valid target or of the cell a carried hero would land on.

const SPOT_LIGHT := Color(1.0, 0.97, 0.85, 0.5)
const SPOT_DARK := Color(0.05, 0.08, 0.1, 0.35)
const SPOT_RADIUS := 9.0
const VALID_TINT := Color(1.0, 0.86, 0.4, 0.34)
const LANDING_TINT := Color(1.0, 0.86, 0.4, 0.6)

var board: BoardView
var cell: Vector2i
var highlighted: bool = false:
	set(value):
		if highlighted != value:
			highlighted = value
			queue_redraw()


func _draw() -> void:
	var half := size / 2.0
	var points := PackedVector2Array([Vector2(half.x, 1), Vector2(size.x - 2, half.y),
		Vector2(half.x, size.y - 1), Vector2(2, half.y)])
	var lands := board.landing == cell
	if not highlighted and not lands:
		if board.show_spots and BattleSim.is_player_cell(cell) and board.token_on(cell) == null:
			_draw_spot(half)
		return
	draw_colored_polygon(points, LANDING_TINT if lands else VALID_TINT)
	points.append(points[0])
	draw_polyline(points, Color(1.0, 0.9, 0.55, 0.95), 4.0 if lands else 2.0)


## A flat pebble-like dot on the floor.
func _draw_spot(at: Vector2) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2(0, 3), SPOT_RADIUS + 1.0, SPOT_DARK)
	draw_circle(Vector2.ZERO, SPOT_RADIUS, SPOT_LIGHT)
	draw_set_transform(Vector2.ZERO)


func _has_point(point: Vector2) -> bool:
	var from_center := (point - size / 2.0).abs() / (size / 2.0)
	return from_center.x + from_center.y <= 1.0


func _gui_input(event: InputEvent) -> void:
	var token := board.token_on(cell)
	if token != null and token.modulate.a > 0.5:
		token._gui_input(event)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		board.empty_clicked.emit()


func _get_drag_data(_at_position: Vector2) -> Variant:
	var token := board.token_on(cell)
	if token == null or not token.draggable:
		return null
	set_drag_preview(token.drag_preview())
	return {"hero_cell": cell}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return board.can_drop(cell, data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	board.drop(cell, data)
