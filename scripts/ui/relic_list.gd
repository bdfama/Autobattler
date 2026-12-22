class_name RelicList
extends Control
## Popup with every relic you own (and active blessings): icon, name and what it does.


static func open(parent: Control) -> void:
	parent.add_child(RelicList.new())


func _ready() -> void:
	var column := UiKit.popup_column(self, 10)
	var heading := UiKit.title("Your relics")
	heading.add_theme_font_size_override("font_size", 30)
	column.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(720, 60)
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	for relic in RunState.relics:
		rows.add_child(_row(relic, relic.display_name))
	for blessing in RunState.blessings:
		rows.add_child(_row(blessing["relic"], "%s (%d fights left)" % [blessing["relic"].display_name, blessing["fights"]]))
	if rows.get_child_count() == 0:
		rows.add_child(UiKit.label("No relics yet. Win them from elites, bosses and relic nodes, or buy them in a shop.", 15, UiKit.MUTED))
	scroll.custom_minimum_size.y = clampf(rows.get_child_count() * 64.0, 60.0, 440.0)
	var close := UiKit.button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


func _row(relic: RelicData, title: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UiKit.relic_icon(relic, 48))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	texts.add_child(UiKit.label(title, 17, UiKit.GOLD))
	var text := UiKit.label(relic.build_description(), 14)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(text)
	row.add_child(texts)
	return row


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
