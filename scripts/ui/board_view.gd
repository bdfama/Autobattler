class_name BoardView
extends Control
## The 7x10 board. Top half is the enemy side, bottom half is yours (front, middle, back).
## Accepts dropped hero cards, item cards (on a hero) and moved heroes.

signal dropped(cell: Vector2i, data: Dictionary)

const CELL := 56

## Set by the battle screen: returns true if `data` may be dropped on `cell`.
var can_drop_check: Callable
var _cells: Dictionary = {} ## Vector2i -> Panel


func _ready() -> void:
	custom_minimum_size = Vector2(CELL * BattleSim.BOARD_WIDTH, CELL * BattleSim.BOARD_HEIGHT)
	size = custom_minimum_size
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var cell := BoardCell.new()
			cell.board = self
			cell.cell = Vector2i(x, y)
			cell.position = Vector2(x * CELL, y * CELL)
			cell.size = Vector2(CELL - 2, CELL - 2)
			cell.add_theme_stylebox_override("panel", _cell_style(Vector2i(x, y)))
			add_child(cell)
			_cells[Vector2i(x, y)] = cell
	for row in range(BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT):
		var zone := BattleSim.zone_of_row(row)
		if row == BattleSim.PLAYER_FIRST_ROW or row == BattleSim.PLAYER_FIRST_ROW + 2 or row == BattleSim.PLAYER_FIRST_ROW + 3:
			var tag := UiKit.label(UnitData.zone_name(zone), 12, UiKit.MUTED)
			tag.position = Vector2(-52, row * CELL + 18)
			add_child(tag)


func _cell_style(cell: Vector2i) -> StyleBoxFlat:
	var enemy_side := cell.y < BattleSim.PLAYER_FIRST_ROW
	var base := Color("3a1c28") if enemy_side else Color("1a2c55")
	if not enemy_side and BattleSim.zone_of_row(cell.y) == UnitData.Zone.MIDDLE:
		base = base.lightened(0.08)
	var style := StyleBoxFlat.new()
	style.bg_color = base
	style.set_corner_radius_all(3)
	return style


func cell_position(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * CELL + (CELL - 2 - UnitToken.SIZE) / 2.0, cell.y * CELL + (CELL - 2 - UnitToken.SIZE) / 2.0)


func add_token(token: UnitToken, cell: Vector2i) -> void:
	token.board = self
	token.cell = cell
	token.position = cell_position(cell)
	add_child(token)


func clear_tokens() -> void:
	for child in get_children():
		if child is UnitToken:
			child.queue_free()


func can_drop(cell: Vector2i, data: Variant) -> bool:
	return data is Dictionary and can_drop_check.is_valid() and can_drop_check.call(cell, data)


func drop(cell: Vector2i, data: Variant) -> void:
	dropped.emit(cell, data)


func highlight_player_cells(on: bool) -> void:
	for cell: Vector2i in _cells:
		if BattleSim.is_player_cell(cell):
			_cells[cell].modulate = Color(1.3, 1.3, 1.6) if on else Color.WHITE


## Board cell under a global (screen) position, or (-1, -1).
func cell_at(global_point: Vector2) -> Vector2i:
	var local := get_global_transform_with_canvas().affine_inverse() * global_point
	var cell := Vector2i(floori(local.x / CELL), floori(local.y / CELL))
	return cell if _cells.has(cell) else Vector2i(-1, -1)


## Highlights the given cells (where a held card can go); an empty list clears it.
func highlight_cells(cells: Array[Vector2i]) -> void:
	for cell: Vector2i in _cells:
		_cells[cell].modulate = Color(1.5, 1.5, 1.2) if cells.has(cell) else Color.WHITE
