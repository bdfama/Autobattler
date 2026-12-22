class_name BoardCell
extends Control
## One diamond of the board. Forwards drops to the BoardView, and clicks and drags to the
## unit that stands on it. Invisible, except for a small mark where a hero can stand
## and the glow of a valid target or of the cell a carried hero would land on.

const SPOT_LIGHT := Color(1.0, 0.97, 0.85, 0.5)
const SPOT_DARK := Color(0.05, 0.08, 0.1, 0.35)
const SPOT_RADIUS := 9.0
const PAD_COLORS: Dictionary = {
	BoardLayout.Spot.MIRE: Color("b06fe0"), BoardLayout.Spot.EMBER: Color("f0553a"),
}
## Pixel sign per debuff spot: slow (arrows down), flame.
const SIGNS: Dictionary = {
	BoardLayout.Spot.MIRE: ["##.....##", ".##...##.", "..##.##..", "...###...", "##..#..##", ".##...##.", "..##.##..", "...###...", "....#...."],
	BoardLayout.Spot.EMBER: ["....#....", "...##....", "...###.#.", ".#.#####.", ".#######.", "####.####", "###...###", ".##...##.", "..#####.."],
}
const SIGN_PIXEL := 2.0
## Size of a buff tile's plate as a part of the cell.
const TILE_SCALE := 0.9
const VALID_TINT := Color(1.0, 0.84, 0.18, 0.46)
const LANDING_TINT := Color(1.0, 0.9, 0.25, 0.85)
const ZONE_TINT := Color(1.0, 0.97, 0.85, 0.07)
const ZONE_STRIPE := Color(1.0, 0.97, 0.85, 0.2)

var board: BoardView
var cell: Vector2i
## BoardLayout.Spot on this cell, or -1.
var spot: int = -1
## Buff tile on this cell, or null.
var tile: BuffTileData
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
	if board.show_zones and BattleSim.is_player_cell(cell) and BattleSim.zone_of_row(cell.y) == UnitData.Zone.MIDDLE:
		_draw_stripes(points)
	if spot >= 0:
		draw_pad(self, half, spot)
	if tile != null:
		draw_tile(self, half, tile)
	if not highlighted and not lands:
		if spot < 0 and tile == null and board.show_spots and BattleSim.is_player_cell(cell) and board.token_on(cell) == null:
			_draw_spot(half)
		return
	draw_colored_polygon(points, LANDING_TINT if lands else VALID_TINT)
	points.append(points[0])
	draw_polyline(points, Color(1.0, 0.98, 0.8) if lands else Color(1.0, 0.86, 0.3, 0.95), 4.0 if lands else 2.0)


## Stripes along the row; `points` are the top, right, bottom and left corner.
func _draw_stripes(points: PackedVector2Array) -> void:
	draw_colored_polygon(points, ZONE_TINT)
	for t: float in [0.2, 0.5, 0.8]:
		draw_line(points[0].lerp(points[3], t), points[1].lerp(points[2], t), ZONE_STRIPE, 4.0)


## A debuff spot: a dark plate with a bright rim and its sign.
static func draw_pad(on: CanvasItem, half: Vector2, spot: int) -> void:
	var color: Color = PAD_COLORS[spot]
	var rim := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		rim.append(half + corner * half * 0.8)
	on.draw_colored_polygon(rim, Color(color.darkened(0.75), 0.75))
	rim.append(rim[0])
	on.draw_polyline(rim, Color(color.lightened(0.2), 0.95), 3.0)
	var rows: Array = SIGNS[spot]
	var from := half - Vector2((rows[0] as String).length(), rows.size()) * SIGN_PIXEL / 2.0
	for pass_index in 2:
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] == "#":
					var at := (from + Vector2(x, y) * SIGN_PIXEL).round()
					if pass_index == 0:
						on.draw_rect(Rect2(at - Vector2(2, 2), Vector2.ONE * (SIGN_PIXEL + 4.0)), Color(0.06, 0.08, 0.1, 0.9))
					else:
						on.draw_rect(Rect2(at, Vector2.ONE * SIGN_PIXEL), color.lightened(0.45))


## A buff tile: its picture laid into the floor, with a rim in the rarity color.
static func draw_tile(on: CanvasItem, half: Vector2, buff: BuffTileData) -> void:
	var color := UiKit.rarity_color(buff.rarity())
	var rim := PackedVector2Array()
	for corner: Vector2 in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
		rim.append(half + corner * half * TILE_SCALE)
	on.draw_colored_polygon(rim, Color.WHITE,
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), buff.icon)
	rim.append(rim[0])
	on.draw_polyline(rim, Color(0.05, 0.08, 0.1, 0.9), 7.0)
	on.draw_polyline(rim, color, 4.0)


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
