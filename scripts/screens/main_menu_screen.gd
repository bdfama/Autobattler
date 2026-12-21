extends Control


func _ready() -> void:
	var column := UiKit.centered_column(self, 18)
	column.add_child(UiKit.title("AUTOBATTLER"))
	var stats := UiKit.label("Gems %d   ·   Runs %d   ·   Wins %d   ·   Best floor %d" % [
		SaveManager.gems, SaveManager.runs_played, SaveManager.runs_won, SaveManager.best_floor], 16, UiKit.MUTED)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(stats)
	for hero in CardDB.all_heroes():
		column.add_child(UiKit.button("Start run: %s" % hero.display_name, _start_run.bind(hero), 320))
	column.add_child(UiKit.button("Unlock cards", func() -> void: EventBus.go_to("unlocks"), 320))
	column.add_child(UiKit.button("Quit", func() -> void: get_tree().quit(), 320))
	var hint := UiKit.label("F1: talk to Claude (dev builds only)", 14, UiKit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


func _start_run(hero: HeroData) -> void:
	RunState.start_run(hero)
	EventBus.go_to("map")
