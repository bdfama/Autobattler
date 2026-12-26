class_name VictorySourcesTab
extends RefCounted
## The Sources tab of VictoryPanel: the best and the failed damage sources (VictoryJudge).


## "What worked" beside "What didn't".
static func build(victory: VictoryPanel) -> void:
	var sources := VictoryJudge.pooled(victory._sources)
	var best := VictoryJudge.worked(sources, victory._library)
	var bad := VictoryJudge.failed(sources, victory._library)
	var most := 1
	for row in best:
		most = maxi(most, VictoryJudge.total(row))
	var width := floorf((VictoryPanel.CONTENT.size.x - 24.0) / 2.0)
	var columns: Array[VBoxContainer] = []
	for i in 2:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 10)
		column.position = VictoryPanel.CONTENT.position + Vector2(i * (width + 24.0), 2)
		column.size = Vector2(width, VictoryPanel.CONTENT.size.y)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		victory._body.add_child(column)
		column.add_child(_section("up" if i == 0 else "down", "What worked" if i == 0 else "What didn't"))
		columns.append(column)
	var rule := ColorRect.new()
	rule.color = Color("5d4a31")
	rule.position = VictoryPanel.CONTENT.position + Vector2(width + 11.0, 8)
	rule.size = Vector2(2, VictoryPanel.CONTENT.size.y - 16.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	victory._body.add_child(rule)
	var types := {}
	for i in best.size():
		var made := _source_row(victory, best[i], most, i, victory._library)
		made.name = "Worked%d" % i
		columns[0].add_child(_source_card(made, i == 0))
		_note_types(types, best[i])
	for i in bad.size():
		var made := _source_row(victory, bad[i]["row"], most, i, victory._library)
		made.name = "Failed%d" % i
		if bad[i]["resisted"]:
			_add_resisted(made, bad[i]["row"], victory._enemy_elements, victory._library)
		columns[1].add_child(_source_card(made, false))
		_note_types(types, bad[i]["row"])
	for i in 2:
		if (best if i == 0 else bad).is_empty():
			var none := UiKit.label("Nothing", 18, UiKit.MUTED.darkened(0.2))
			none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			none.custom_minimum_size.y = 76
			none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			columns[i].add_child(none)
	var legend := VictoryWidgets.legend(victory._body)
	for part in FightStatsPanel.segments(types):
		legend.add_child(FightStatsPanel.legend_entry(part["type"]))
	for type: StringName in [&"heal", &"block"]:
		if types.has(type):
			legend.add_child(FightStatsPanel.legend_entry(type))


static func _note_types(types: Dictionary, row: Dictionary) -> void:
	types.merge(row["by_type"])
	if row["healing"] > 0:
		types[&"heal"] = true
	if row["shield"] > 0:
		types[&"block"] = true


static func _source_card(row: Control, best: bool) -> PanelContainer:
	var card := PanelContainer.new()
	var style := VictoryWidgets.card_style(best)
	style.set_content_margin_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	card.add_theme_stylebox_override("panel", style)
	card.custom_minimum_size.y = 76
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	return card


static func _section(icon: String, text: String) -> HBoxContainer:
	var line := VictoryWidgets.line(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(UiKit.icon(icon))
	line.add_child(UiKit.heading(text, 22))
	return line


## Icon, owner (for hero sources), name over a bar, and the number with what it mostly was.
static func _source_row(victory: VictoryPanel, data: Dictionary, most: int, index: int, library: ContentLibrary) -> HBoxContainer:
	var unit: BattleUnit = data["unit"]
	var parts := FightStatsPanel.segments(data["by_type"])
	if data["healing"] > 0:
		parts.append({"type": &"heal", "value": data["healing"]})
	if data["shield"] > 0:
		parts.append({"type": &"block", "value": data["shield"]})
	var owned: bool = data["kind"] in [&"skill", &"hero_skill", &"fusion", &"perk", &"other"]
	var tip := "%s (%s%s)\nDamage %d (strong %d, weak %d)\nHealing %d, block %d\nUsed %d times" % [data["name"],
		String(data["kind"]).capitalize().to_lower(), ", " + unit.display_name if owned else "", data["damage"],
		data["strong"], data["weak"], data["healing"], data["shield"], data["uses"]]
	var row := VictoryWidgets.row(tip)
	row.add_theme_constant_override("separation", 10)
	row.add_child(_source_icon(data, library))
	if owned:
		row.add_child(VictoryWidgets.portrait(unit, 48, false, false, false))
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 4)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(middle)
	middle.add_child(VictoryWidgets.name_label(data["name"], UiKit.INK, 17))
	middle.add_child(VictoryWidgets.bar(parts, most, 18, index, victory._switched))
	var number := VictoryWidgets.number(VictoryJudge.total(data), 26)
	number.custom_minimum_size.x = 64
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	# Plain numbers are damage; healing and block get their icon.
	var most_of: StringName = &""
	if maxi(data["healing"], data["shield"]) > data["damage"]:
		most_of = &"heal" if data["healing"] >= data["shield"] else &"block"
	var what: Control = Control.new() if most_of == &"" else VictoryWidgets.picture(FightStatsPanel.type_icon(most_of), 22)
	what.custom_minimum_size = Vector2(22, 22)
	what.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(what)
	return row


## "Resisted": the resisting element (or the row's own) with a down arrow.
static func _add_resisted(row: HBoxContainer, data: Dictionary, enemy_elements: Array, library: ContentLibrary) -> void:
	var against := VictoryJudge.resisting(data, enemy_elements, library.rules)
	var element := against if against != CardData.Element.NEUTRAL else VictoryJudge.attack_element(data)
	var marks := HBoxContainer.new()
	marks.name = "Resisted"
	marks.add_theme_constant_override("separation", 0)
	marks.tooltip_text = "%d of %d damage was weak hits%s" % [data["weak"], data["damage"],
		" against %s enemies" % CardData.element_name(against) if against != CardData.Element.NEUTRAL else ""]
	marks.mouse_filter = Control.MOUSE_FILTER_PASS
	marks.add_child(SourceIcon.element_icon(element, 22))
	marks.add_child(UiKit.icon("down", 16))
	row.add_child(marks)
	row.move_child(marks, row.get_child_count() - 3)


static func _source_icon(data: Dictionary, library: ContentLibrary) -> Control:
	var unit: BattleUnit = data["unit"]
	var element: int = unit.element if unit != null else CardData.Element.NEUTRAL
	var part_element: int = unit.part_element if unit != null else CardData.Element.NEUTRAL
	var ability_element: int = int(unit.part_ability.get("element", element)) if unit != null else -1
	var picture := SourceIcon.create(data["kind"], data["id"], library, element, part_element, ability_element)
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2(40, 40)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(picture)
	return slot
