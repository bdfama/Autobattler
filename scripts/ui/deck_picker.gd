class_name DeckPicker
extends Control
## Full-screen overlay that shows the run deck. Used to view or remove a card.

signal picked(card: CardInstance)
signal cancelled

enum Mode { VIEW, REMOVE }

var mode: Mode = Mode.VIEW


func setup(p_mode: Mode, title_text: String) -> DeckPicker:
	mode = p_mode
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 24
	column.offset_right = -24
	column.offset_top = 16
	column.offset_bottom = -16
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	column.add_child(UiKit.title(title_text))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	for card in RunState.deck:
		var view := CardView.new().setup_instance(card, mode == Mode.REMOVE, true)
		if RunState.is_on_board(card) or RunState.is_attached(card):
			view.tooltip_text += "\n(on the board)"
			view.modulate = Color(0.8, 1, 0.8)
		view.pressed.connect(func() -> void:
			picked.emit(card)
			queue_free())
		grid.add_child(view)

	var close := UiKit.button("Close" if mode == Mode.VIEW else "Cancel", func() -> void:
		cancelled.emit()
		queue_free())
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)
	return self
