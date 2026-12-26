class_name VictoryTeamTabs
extends RefCounted
## The Damage and Defense tabs of VictoryPanel: one entry per hero and You, sized by their count.

## Portraits by the number of entries: [most entries, columns, portrait, row height, row gap].
## The last row holds a full board (7x5 cells) and You.
const LAYOUTS: Array = [[2, 2, 180, 192, 10], [4, 2, 140, 152, 12], [6, 2, 112, 122, 10], [8, 2, 88, 96, 6],
	[10, 2, 70, 77, 4], [15, 3, 70, 77, 4], [18, 3, 58, 63, 4], [28, 4, 48, 54, 4], [40, 5, 44, 50, 2]]
const COLUMN_GAP := 10


## Damage dealt per hero and You, the best first.
static func build_damage(victory: VictoryPanel) -> void:
	var most := 1
	var types := {}
	for entry in victory._team:
		most = maxi(most, entry["damage"])
		types.merge(entry["by_type"])
	var order := _ranked(victory, func(entry: Dictionary) -> int: return entry["damage"])
	var layout := _layout(order.size())
	for i in order.size():
		var entry := order[i]
		var parts := FightStatsPanel.segments(entry["by_type"])
		var tip := "%s\nDamage %d, kills %d" % [entry["name"], entry["damage"], entry["kills"]]
		for part in parts:
			tip += "\n%s: %d" % [FightStatsPanel.type_name(part["type"]), part["value"]]
		var best: bool = i == 0 and entry["damage"] > 0
		var column := _entry(victory, "Team%d" % i, entry, i, layout, best, tip)
		var side: int = layout[2]
		var line := VictoryWidgets.line(8)
		column.add_child(line)
		var kills := UiKit.label("%d %s" % [entry["kills"], "kill" if entry["kills"] == 1 else "kills"], 15, UiKit.MUTED)
		kills.name = "Kills"
		kills.size_flags_vertical = Control.SIZE_SHRINK_END if side >= VictoryWidgets.BIG else Control.SIZE_SHRINK_CENTER
		kills.modulate.a = 1.0 if entry["kills"] > 0 else 0.4
		var number := VictoryWidgets.number(entry["damage"], _number_size(side))
		if side >= VictoryWidgets.BIG:
			line.add_child(number)
			var room := Control.new()
			room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			room.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(room)
			line.add_child(kills)
			column.move_child(_name_of(entry, column, side), 0)
		else:
			line.add_child(_name_of(entry, null, side, column.size.x - (130 if side >= 58 else 56)))
			if side >= 58:
				line.add_child(kills)
			else:
				kills.free()
			line.add_child(number)
		column.add_child(VictoryWidgets.bar(parts, most, _bar_height(side), i, victory._switched))
	var legend := VictoryWidgets.legend(victory._body)
	for part in FightStatsPanel.segments(types):
		legend.add_child(FightStatsPanel.legend_entry(part["type"]))


## Damage taken, Block and healing given per hero and You.
static func build_defense(victory: VictoryPanel) -> void:
	var most := 1
	for entry in victory._team:
		most = maxi(most, entry["taken"])
	var order := _ranked(victory, _defended)
	var layout := _layout(order.size())
	for i in order.size():
		var entry := order[i]
		var blocked := mini(entry["blocked"], entry["taken"])
		var lost: int = entry["taken"] - blocked
		var tips: Array[String] = ["Damage taken: %d\nBlock absorbed %d, HP lost %d" % [entry["taken"], blocked, lost],
			"Block given: %d" % entry["shield"], "Healing done: %d" % entry["healing"]]
		var column := _entry(victory, "Defense%d" % i, entry, i, layout, i == 0 and _defended(entry) > 0,
			"%s\n%s" % [entry["name"], "\n".join(tips)])
		var side: int = layout[2]
		column.add_child(_name_of(entry, null, side, column.size.x))
		var line := VictoryWidgets.line(16 if side >= VictoryWidgets.BIG else 6)
		column.add_child(line)
		var values: Array = [["Taken", "heart", entry["taken"]], ["Block", "block", entry["shield"]],
			["Healed", "heal", entry["healing"]]]
		for v in values.size():
			var stat := UiKit.stat(values[v][1], str(values[v][2]), _value_size(side), UiKit.INK, tips[v])
			if side < VictoryWidgets.BIG:
				var picture := stat.get_child(0) as TextureRect
				picture.texture = UiKit.icon_texture(values[v][1], 16)
				picture.custom_minimum_size = Vector2(16, 16)
				stat.add_theme_constant_override("separation", 3)
				stat.custom_minimum_size.x = 44
			else:
				stat.custom_minimum_size.x = 92
			stat.name = values[v][0]
			if values[v][2] == 0:
				stat.modulate.a = 0.35
			line.add_child(stat)
		var parts: Array[Dictionary] = [{"type": &"block", "value": blocked}, {"type": &"hp", "value": lost}]
		column.add_child(VictoryWidgets.bar(parts, most, _bar_height(side), i, victory._switched))
	var legend := VictoryWidgets.legend(victory._body)
	for swatch: Array in [[&"block", "Absorbed", "Damage taken that block absorbed"],
			[&"hp", "HP lost", "Damage taken that cost HP"]]:
		var entry := VictoryWidgets.line(6)
		entry.tooltip_text = swatch[2]
		entry.mouse_filter = Control.MOUSE_FILTER_PASS
		var color := ColorRect.new()
		color.color = FightStatsPanel.type_color(swatch[0])
		color.custom_minimum_size = Vector2(14, 14)
		color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		color.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(color)
		entry.add_child(UiKit.label(swatch[1], 15, UiKit.MUTED))
		legend.add_child(entry)


static func _defended(entry: Dictionary) -> int:
	return int(entry["taken"]) + int(entry["shield"]) + int(entry["healing"])


## The team, the highest `score` first; equals keep their order.
static func _ranked(victory: VictoryPanel, score: Callable) -> Array[Dictionary]:
	var order := range(victory._team.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first: int = score.call(victory._team[a])
		var second: int = score.call(victory._team[b])
		return first > second or (first == second and a < b))
	var result: Array[Dictionary] = []
	for i: int in order:
		result.append(victory._team[i])
	return result


static func _layout(count: int) -> Array:
	for layout: Array in LAYOUTS:
		if count <= int(layout[0]):
			return layout
	return LAYOUTS.back()


static func _number_size(side: int) -> int:
	if side >= 140:
		return 52
	if side >= 112:
		return 44
	return 34 if side >= VictoryWidgets.BIG else (26 if side >= 70 else 20)


static func _value_size(side: int) -> int:
	if side >= 140:
		return 30
	if side >= 112:
		return 26
	return 22 if side >= VictoryWidgets.BIG else 15


static func _bar_height(side: int) -> float:
	if side >= 140:
		return 22.0
	return 18.0 if side >= VictoryWidgets.BIG else (8.0 if side >= 58 else 5.0)


## One hero or You: a panel with the framed portrait; returns the column beside it.
static func _entry(victory: VictoryPanel, node_name: String, entry: Dictionary, index: int, layout: Array, best: bool,
		tip: String) -> VBoxContainer:
	var columns: int = layout[1]
	var side: int = layout[2]
	var height: int = layout[3]
	var gap: int = layout[4]
	var rows := ceili(victory._team.size() / float(columns))
	var width := floorf((VictoryPanel.CONTENT.size.x - (columns - 1) * COLUMN_GAP) / columns)
	var top := VictoryPanel.CONTENT.position.y + floorf((VictoryPanel.CONTENT.size.y - rows * height - (rows - 1) * gap) / 2.0)
	var panel := Panel.new()
	panel.name = node_name
	panel.position = Vector2(VictoryPanel.CONTENT.position.x + (index % columns) * (width + COLUMN_GAP),
		top + floori(index / float(columns)) * (height + gap))
	panel.size = Vector2(width, height)
	panel.tooltip_text = tip
	var fallen := VictoryWidgets.is_fallen(entry)
	if fallen:
		panel.tooltip_text += "\nFallen: back to the bench"
	panel.add_theme_stylebox_override("panel", VictoryWidgets.card_style(best))
	victory._body.add_child(panel)
	var inset := floorf((height - side) / 2.0)
	var portrait := VictoryWidgets.portrait(entry["unit"], side, best, fallen)
	portrait.position = Vector2(inset, inset)
	panel.add_child(portrait)
	if best:
		var star := VictoryWidgets.Star.new()
		star.name = "Best"
		star.size = Vector2(24, 24)
		star.position = portrait.position - Vector2(7, 7)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(star)
	var column := VBoxContainer.new()
	column.name = "Info"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6 if side >= 112 else (2 if side >= 70 else (0 if side >= 58 else -2)))
	column.position = Vector2(inset + side + (16 if side >= VictoryWidgets.BIG else 8), 0)
	column.size = Vector2(width - column.position.x - (16 if side >= VictoryWidgets.BIG else 8), height)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	return column


## The name, on a line of `width` or added to `column` over its full width.
static func _name_of(entry: Dictionary, column: VBoxContainer, side: int, width: float = 0.0) -> Label:
	var color := UiKit.MUTED.darkened(0.15) if VictoryWidgets.is_fallen(entry) else (UiKit.INK if side < VictoryWidgets.BIG else UiKit.GOLD)
	var label := VictoryWidgets.name_label(entry["name"], color, 22 if side >= 140 else (18 if side >= VictoryWidgets.BIG else 15))
	label.name = "Name"
	if column != null:
		width = column.size.x
		column.add_child(label)
	UiKit.fit_label(label, width, 11)
	return label
