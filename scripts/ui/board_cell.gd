class_name BoardCell
extends Panel
## One square of the board. Forwards drops to the BoardView.

var board: BoardView
var cell: Vector2i


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return board.can_drop(cell, data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	board.drop(cell, data)
