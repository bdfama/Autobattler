class_name PieceArea
extends PanelContainer
## A titled box of PieceIcons (the bench or the bag). Pieces can be dropped on it or put
## down with a click on its empty space.

signal clicked
signal dropped(data: Dictionary)

## Returns true if `data` may be dropped here: func(data) -> bool.
var can_drop_check: Callable
var grid: GridContainer


## `roomy` gives the title and pieces space around them (not in the battle screen's low dock).
func setup(title: String, columns: int, area_size: Vector2, border: Color, roomy: bool = false) -> PieceArea:
	custom_minimum_size = area_size
	size = area_size
	var style := UiKit.panel_style(Color(UiKit.BLUE_DARK, 0.92), border, 2)
	if roomy:
		style.roomy()
	else:
		style.content_margin_top = 8 # The bench must fit the battle screen's low dock.
		style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	var heading := MarginContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("margin_left", 0 if roomy else 6)
	heading.add_child(UiKit.label(title, 15, UiKit.GOLD))
	heading.visible = title != ""
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = columns
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(grid)
	return self


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		clicked.emit()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and can_drop_check.is_valid() and can_drop_check.call(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	dropped.emit(data)
