class_name FightStatsPanel
extends PanelContainer
## Table of what every unit on your side did in a fight: damage (with a bar), damage taken,
## healing and kills. Feed it BattleSim.team_stats().

const COLUMNS := ["", "Damage", "Taken", "Healed", "Kills"]
const COLUMN_WIDTHS := [120.0, 0.0, 56.0, 62.0, 44.0]
const FONT_SIZE := 14

var _grid: GridContainer
## One entry per unit: {"name", "bar", "damage", "taken", "healing", "kills"} controls.
var _rows: Array[Dictionary] = []


func setup(width: float, height: float) -> FightStatsPanel:
	custom_minimum_size = Vector2(width, height)
	var style := UiKit.panel_style(Color(0.05, 0.1, 0.12, 0.96), UiKit.TEAL, 2)
	style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", style)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if height <= 0.0:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED # Grows with its rows.
	add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS.size()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(_grid)
	for i in COLUMNS.size():
		var heading := _cell(COLUMNS[i], i, UiKit.GOLD)
		if i == 1:
			heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_grid.add_child(heading)
	return self


## Shows the rows in the given order (highest damage first). Safe to call many times per second.
func show_rows(stats: Array[Dictionary]) -> void:
	while _rows.size() < stats.size():
		_rows.append(_add_row())
	var most := 1
	for entry in stats:
		most = maxi(most, entry["damage"])
	for i in stats.size():
		var entry := stats[i]
		var row := _rows[i]
		var name_label: Label = row["name"]
		name_label.text = entry["name"]
		name_label.tooltip_text = "%s\nBlocked %d damage, gave %d block" % [entry["name"], entry["blocked"], entry["shield"]]
		name_label.add_theme_color_override("font_color", UiKit.INK if entry["alive"] else UiKit.MUTED.darkened(0.25))
		var bar: ProgressBar = row["bar"]
		bar.max_value = most
		bar.value = entry["damage"]
		for key: String in ["damage", "taken", "healing", "kills"]:
			(row[key] as Label).text = str(entry[key])


func _add_row() -> Dictionary:
	var row := {"name": _cell("", 0), "taken": _cell("", 2), "healing": _cell("", 3), "kills": _cell("", 4)}
	(row["name"] as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	(row["name"] as Label).mouse_filter = Control.MOUSE_FILTER_PASS
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 18)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiKit.ORANGE.darkened(0.25)
	bar.add_theme_stylebox_override("fill", fill)
	var damage := UiKit.label("", FONT_SIZE, UiKit.INK)
	damage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage.offset_left = 6
	damage.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(damage)
	row["bar"] = bar
	row["damage"] = damage
	for key: String in ["name", "bar", "taken", "healing", "kills"]:
		_grid.add_child(row[key])
	return row


func _cell(text: String, column: int, color: Color = UiKit.INK) -> Label:
	var label := UiKit.label(text, FONT_SIZE, color)
	label.custom_minimum_size.x = COLUMN_WIDTHS[column]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.clip_text = COLUMN_WIDTHS[column] > 0.0
	return label
