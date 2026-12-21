extends Control


func _ready() -> void:
	var column := UiKit.centered_column(self, 16)
	column.add_child(UiKit.title("Victory!" if RunState.last_victory else "Defeated"))
	var info := UiKit.label("Reached floor %d   ·   +%d gems (total %d)" % [
		RunState.floor_index + 1, RunState.gems_earned, SaveManager.gems], 20)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	var back := UiKit.button("Main menu", func() -> void: EventBus.go_to("main_menu"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
