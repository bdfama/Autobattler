extends Control


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	var column := UiKit.screen_panel(self)
	column.add_child(UiKit.title("The Eternal claims you" if RunState.is_eternal() else ("Victory!" if RunState.last_victory else "Defeated")))
	var info := UiKit.label("Reached %s, floor %d (floor %d overall)   ·   +%d gems (total %d)" % [
		RunState.act_name(), RunState.floor_number(), RunState.total_floor(), RunState.gems_earned, SaveManager.gems], 20)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	if RunState.is_eternal():
		var score := UiKit.label("Eternal score: %d floors   ·   Season %d" % [RunState.eternal_score(), Leaderboard.current_season()], 20, UiKit.ORANGE)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(score)
		var board := UiKit.button("Leaderboard", func() -> void: EventBus.go_to("leaderboard"))
		board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(board)
	var back := UiKit.primary_button("Main menu", func() -> void: EventBus.go_to("main_menu"))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
