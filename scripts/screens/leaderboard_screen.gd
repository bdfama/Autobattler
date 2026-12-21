extends Control
## Eternal leaderboard of the current 2-week season. Local results for now; online via Talo later.


func _ready() -> void:
	var column := UiKit.centered_column(self, 12)
	column.add_child(UiKit.title("Eternal Leaderboard"))
	var left := Leaderboard.seconds_left()
	var info := UiKit.label("Season %d   ·   resets in %dd %dh   ·   Top %d earn the season skin" % [
		Leaderboard.current_season(), left / 86400, (left % 86400) / 3600, Leaderboard.TOP_COUNT], 16, UiKit.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	var entries := Leaderboard.top_local()
	if entries.is_empty():
		var empty := UiKit.label("No Eternal runs yet this season. Clear all three worlds to enter the Eternal.", 18)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(empty)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 40)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	if not entries.is_empty():
		for header in ["#", "Eternal floors", "Class", "Date"]:
			grid.add_child(UiKit.label(header, 16, UiKit.SAND))
	for i in entries.size():
		var e := entries[i]
		var color := UiKit.ORANGE if i < 3 else UiKit.INK
		grid.add_child(UiKit.label("%d" % (i + 1), 18, color))
		grid.add_child(UiKit.label("%d" % int(e["score"]), 18, color))
		grid.add_child(UiKit.label(String(e["class"]).capitalize(), 18, color))
		grid.add_child(UiKit.label(Time.get_date_string_from_unix_time(int(e["time"])), 18, UiKit.MUTED))
	var note := UiKit.label("Online leaderboard (Talo) coming soon: for now these are your own runs on this PC.", 14, UiKit.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	var back := UiKit.button("Back", func() -> void: EventBus.go_to("main_menu"), 200)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)
