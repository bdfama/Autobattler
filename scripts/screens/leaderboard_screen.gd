extends Control
## Eternal leaderboard of the current 2-week season. Local results for now; online via Talo later.


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	var column := UiKit.screen_panel(self, 12)
	column.add_child(UiKit.title("Eternal Leaderboard"))
	var left := Leaderboard.seconds_left()
	var info := UiKit.label("Season %d   ·   resets in %dd %dh   ·   Top %d earn the season skin" % [
		Leaderboard.current_season(), left / 86400, (left % 86400) / 3600, Leaderboard.TOP_COUNT], 16, UiKit.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	column.add_child(_name_row())
	var online_label := UiKit.label("", 16, UiKit.SAND)
	online_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(online_label)
	if Leaderboard.is_online():
		online_label.text = "Loading online top %d..." % Leaderboard.TOP_COUNT
		Leaderboard.backend.fetch_top(Leaderboard.current_season(), Leaderboard.TOP_COUNT, func(top: Array[Dictionary]) -> void:
			if not is_instance_valid(online_label):
				return
			if top.is_empty():
				online_label.text = "Online: no Eternal runs yet this season (or Talo could not be reached)."
				return
			var lines: PackedStringArray = ["Online top %d:" % Leaderboard.TOP_COUNT]
			for i in top.size():
				lines.append("%d. %s  ·  %d floors  ·  %s" % [i + 1, top[i]["name"], top[i]["score"], String(top[i]["class"]).capitalize()])
			online_label.text = "\n".join(lines))
	else:
		online_label.text = "Offline: install the Talo plugin and pick a name to join the online board."
	column.add_child(UiKit.label("Your runs on this PC:", 16, UiKit.MUTED))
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
	var back := UiKit.button("Back", func() -> void: EventBus.go_to("main_menu"), 200)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(back)


func _name_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(UiKit.label("Your name:", 16, UiKit.MUTED))
	var field := LineEdit.new()
	field.text = SaveManager.player_name
	field.placeholder_text = "Pick a leaderboard name"
	field.max_length = 20
	field.custom_minimum_size = Vector2(240, 0)
	row.add_child(field)
	row.add_child(UiKit.button("Save", func() -> void:
		SaveManager.player_name = field.text.strip_edges()
		SaveManager.save_game()
		Leaderboard.backend = null
		EventBus.go_to("leaderboard"), 100))
	return row
