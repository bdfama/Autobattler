extends Control


func _ready() -> void:
	var column := UiKit.centered_column(self, 18)
	column.add_child(UiKit.title("AUTOBATTLER"))
	var stats := UiKit.label("Gems %d   ·   Runs %d   ·   Wins %d   ·   Best floor %d" % [
		SaveManager.gems, SaveManager.runs_played, SaveManager.runs_won, SaveManager.best_floor], 16, UiKit.MUTED)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(stats)
	column.add_child(UiKit.button("New game", func() -> void: EventBus.go_to("class_select"), 320))
	column.add_child(UiKit.button("Build deck", func() -> void: EventBus.go_to("deck_builder"), 320))
	column.add_child(UiKit.button("Unlock cards", func() -> void: EventBus.go_to("unlocks"), 320))
	column.add_child(UiKit.button("Eternal leaderboard", func() -> void: EventBus.go_to("leaderboard"), 320))
	column.add_child(UiKit.button("Quit", func() -> void: get_tree().quit(), 320))
	var hint := UiKit.label("F1: talk to Claude (dev builds only)", 14, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)

