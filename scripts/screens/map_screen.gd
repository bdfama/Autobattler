extends Control
## Shows the floors of the run. Pick one of the nodes on the current floor.


func _ready() -> void:
	UiKit.run_header(self)
	var column := UiKit.centered_column(self, 10)
	column.add_child(UiKit.title("Choose your path"))
	# Floors are listed top (boss) to bottom (start), like a climbing map.
	for f in range(RunState.map.size() - 1, -1, -1):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		var is_current := f == RunState.floor_index
		var floor_label := UiKit.label("Floor %d" % (f + 1), 16, UiKit.GOLD if is_current else UiKit.MUTED)
		floor_label.custom_minimum_size = Vector2(80, 0)
		row.add_child(floor_label)
		for node_type in RunState.map[f]:
			var b := UiKit.button(RunState.NODE_NAMES[node_type], _enter.bind(node_type), 120)
			b.disabled = not is_current
			if is_current:
				b.add_theme_stylebox_override("normal", UiKit.panel_style(UiKit.BLUE, UiKit.GOLD, 2))
			if f < RunState.floor_index:
				b.modulate = Color(1, 1, 1, 0.3)
			row.add_child(b)
		column.add_child(row)
	var deck_button := UiKit.button("View deck", _show_deck)
	deck_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(deck_button)


func _enter(node_type: RunState.NodeType) -> void:
	EventBus.go_to(RunState.enter_node(node_type))


func _show_deck() -> void:
	add_child(DeckPicker.new().setup(DeckPicker.Mode.VIEW, "Your deck"))
