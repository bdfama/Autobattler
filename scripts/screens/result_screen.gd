extends Control


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	var column := UiKit.screen_panel(self)
	column.add_child(UiKit.title("The Eternal claims you" if RunState.is_eternal() else ("Victory!" if RunState.last_victory else "Defeated")))
	var info := HBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 28)
	var place := UiKit.label("%s, floor %d" % [RunState.act_name(), RunState.floor_number()], 20)
	place.mouse_filter = Control.MOUSE_FILTER_PASS
	place.tooltip_text = "Floor %d of the whole run" % RunState.total_floor()
	info.add_child(place)
	info.add_child(UiKit.stat("gem", "+%d" % RunState.gems_earned, 20, UiKit.GLOW, "Gems, now %d in total. Spend them on new cards in the main menu." % SaveManager.gems))
	column.add_child(info)
	if RunState.is_eternal():
		var score := UiKit.label("Score: %d floors   ·   Season %d" % [RunState.eternal_score(), Leaderboard.current_season()], 20, UiKit.ORANGE)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(score)
		var board := UiKit.button("Leaderboard", func() -> void: EventBus.go_to("leaderboard"))
		board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(board)
	var again := UiKit.primary_button("New run", func() -> void: EventBus.go_to("class_select"))
	again.name = "NewRun"
	var back := UiKit.button("Main menu", func() -> void: EventBus.go_to("main_menu"))
	back.name = "MainMenu"
	for button: Button in [again, back]:
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(button)
