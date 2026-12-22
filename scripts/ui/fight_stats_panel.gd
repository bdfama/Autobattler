class_name FightStatsPanel
extends PanelContainer
## What every unit on your side did in a fight, from BattleSim.team_stats(). The damage
## bar is stacked per damage type, with a legend. Full: damage, taken, healed and kills
## (reward screen). Compact: name, bar and number (battle screen).

const COLUMNS := ["", "Damage", "Taken", "Healed", "Kills"]
const COLUMN_WIDTHS := [120.0, 0.0, 56.0, 62.0, 44.0]
const COMPACT_NAME_WIDTH := 92.0
const TYPE_COLORS := {
	&"physical": Color("aebccd"),
	&"magic": Color("d465c4"),
	&"poison": Color("c3d92f"),
	&"other": Color("7d7d7d"),
}
const ELEMENT_TYPES := {
	&"fire": CardData.Element.FIRE,
	&"water": CardData.Element.WATER,
	&"nature": CardData.Element.NATURE,
	&"shadow": CardData.Element.SHADOW,
	&"light": CardData.Element.LIGHT,
}


## One bar: a colored segment per damage type, `most` damage fills it.
class DamageBar extends Control:
	var segments: Array[Dictionary] = []
	var most: int = 1

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
		var total := 0
		for segment in segments:
			var from := roundf(size.x * total / most)
			total += int(segment["value"])
			draw_rect(Rect2(from, 0, roundf(size.x * total / most) - from, size.y), FightStatsPanel.type_color(segment["type"]))


var compact: bool = false
var _font_size: int = 14
var _grid: GridContainer
var _legend: HFlowContainer
var _legend_types: Array = []
## One entry per unit: {"name", "bar", "damage", "taken", "healing", "kills"} controls.
var _rows: Array[Dictionary] = []


static func type_color(type: StringName) -> Color:
	if ELEMENT_TYPES.has(type):
		return UiKit.element_color(ELEMENT_TYPES[type])
	return TYPE_COLORS.get(type, TYPE_COLORS[&"other"])


## The parts of a bar, in BattleSim.DAMAGE_TYPES order: [{"type", "value"}], no empty ones.
static func segments(by_type: Dictionary) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for type: StringName in BattleSim.DAMAGE_TYPES:
		if int(by_type.get(type, 0)) > 0:
			parts.append({"type": type, "value": int(by_type[type])})
	return parts


## A height of 0 grows with the rows.
func setup(width: float, height: float, p_compact: bool = false) -> FightStatsPanel:
	compact = p_compact
	_font_size = 12 if compact else 14
	custom_minimum_size = Vector2(width, height)
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.92 if compact else 0.97), UiKit.TRIM, 2)
	style.set_content_margin_all(10 if compact else 12)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if height <= 0.0:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED # Grows with its rows.
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 2 if compact else COLUMNS.size()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6 if compact else 8)
	_grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(_grid)
	if not compact:
		for i in COLUMNS.size():
			var heading := _cell(COLUMNS[i], i, UiKit.GOLD)
			if i == 1:
				heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_grid.add_child(heading)
	_legend = HFlowContainer.new()
	_legend.add_theme_constant_override("h_separation", 8)
	_legend.add_theme_constant_override("v_separation", 0)
	column.add_child(_legend)
	return self


## Shows the rows in the given order (highest damage first). Safe to call many times per second.
func show_rows(stats: Array[Dictionary]) -> void:
	while _rows.size() < stats.size():
		_rows.append(_add_row())
	var most := 1
	var types := {}
	for entry in stats:
		most = maxi(most, entry["damage"])
		types.merge(entry.get("by_type", {}))
	for i in stats.size():
		var entry := stats[i]
		var row := _rows[i]
		var parts := segments(entry.get("by_type", {}))
		var tip := "%s\nBlocked %d damage, gave %d block" % [entry["name"], entry["blocked"], entry["shield"]]
		for part in parts:
			tip += "\n%s: %d" % [String(part["type"]).capitalize(), part["value"]]
		var name_label: Label = row["name"]
		name_label.text = entry["name"]
		name_label.tooltip_text = tip
		name_label.add_theme_color_override("font_color", UiKit.INK if entry["alive"] else UiKit.MUTED.darkened(0.25))
		var bar: DamageBar = row["bar"]
		bar.tooltip_text = tip
		bar.most = most
		bar.segments = parts
		bar.queue_redraw()
		(row["damage"] as Label).text = str(entry["damage"])
		if not compact:
			for key: String in ["taken", "healing", "kills"]:
				(row[key] as Label).text = str(entry[key])
	_show_legend(segments(types).map(func(part: Dictionary) -> StringName: return part["type"]))


## Only the damage types that occur.
func _show_legend(types: Array) -> void:
	if types == _legend_types:
		return
	_legend_types = types
	for child in _legend.get_children():
		child.queue_free()
	for type: StringName in types:
		var entry := HBoxContainer.new()
		entry.add_theme_constant_override("separation", 3)
		var swatch := ColorRect.new()
		swatch.color = type_color(type)
		swatch.custom_minimum_size = Vector2(9, 9)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		entry.add_child(swatch)
		entry.add_child(UiKit.label(String(type).capitalize(), 11, UiKit.MUTED))
		_legend.add_child(entry)


func _add_row() -> Dictionary:
	var row := {"name": _cell("", 0)}
	var name_label: Label = row["name"]
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	var bar := DamageBar.new()
	bar.custom_minimum_size = Vector2(0, 20) # As high as the number, so it sits centered.
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	var damage := UiKit.small_label("", 14, UiKit.INK)
	damage.add_theme_color_override("font_outline_color", Color.BLACK)
	damage.add_theme_constant_override("outline_size", 3)
	damage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage.offset_left = 4
	damage.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(damage)
	row["bar"] = bar
	row["damage"] = damage
	_grid.add_child(name_label)
	_grid.add_child(bar)
	if not compact:
		row.merge({"taken": _cell("", 2), "healing": _cell("", 3), "kills": _cell("", 4)})
		for key: String in ["taken", "healing", "kills"]:
			_grid.add_child(row[key])
	return row


func _cell(text: String, column: int, color: Color = UiKit.INK) -> Label:
	var label := UiKit.label(text, _font_size, color)
	var width: float = COMPACT_NAME_WIDTH if compact and column == 0 else COLUMN_WIDTHS[column]
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.clip_text = width > 0.0
	return label
