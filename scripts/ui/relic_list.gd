class_name RelicList
extends Control
## Popup with every owned relic (and well blessing) as an icon, and the text of the one under
## the pointer; a click keeps it shown.

const TILE := 60
const GAP := 6
const COLUMNS := 11
const MAX_ROWS := 5
const WIDTH := TILE * COLUMNS + GAP * (COLUMNS - 1)

var _selected: RelicData
var _hovered: RelicData
var _grid: GridContainer
var _scroll: ScrollContainer
var _icon: CenterContainer
var _name: Label
var _grade: CenterContainer
var _info: Label
var _text: RichTextLabel


static func open(parent: Control) -> RelicList:
	var popup := RelicList.new()
	parent.add_child(popup)
	return popup


func _ready() -> void:
	var column := UiKit.popup_column(self, 12)
	var heading := UiKit.heading("Relics", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	_scroll.add_child(_grid)
	column.add_child(_detail_panel())
	var close := UiKit.button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)
	RunState.changed.connect(_refresh)
	_refresh()


func _detail_panel() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 2).roomy())
	panel.custom_minimum_size = Vector2(WIDTH, 118)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	_icon = CenterContainer.new()
	_icon.custom_minimum_size = Vector2(64, 64)
	row.add_child(_icon)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	texts.add_child(top)
	_name = UiKit.heading("", 19)
	top.add_child(_name)
	_grade = CenterContainer.new()
	top.add_child(_grade)
	_info = UiKit.label("", 15, UiKit.MUTED)
	top.add_child(_info)
	_text = RulesText.create("", CardData.Element.NEUTRAL, WIDTH - 130, 16)
	texts.add_child(_text)
	return panel


## Relics first, then blessings; each entry is {"relic", "fights"} (0 = lasts the whole run).
func _entries() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for relic in RunState.relics:
		list.append({"relic": relic, "fights": 0})
	for blessing in RunState.blessings:
		list.append({"relic": blessing["relic"], "fights": blessing["fights"]})
	for relic in RunState.relics_off:
		list.append({"relic": relic, "fights": 0})
	return list


func _refresh() -> void:
	var entries := _entries()
	if not entries.any(func(e: Dictionary) -> bool: return e["relic"] == _selected):
		_selected = entries[0]["relic"] if not entries.is_empty() else null
	_hovered = null
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for entry in entries:
		var tile := _tile(entry["relic"], entry["fights"])
		if RunState.relics_off.has(entry["relic"]):
			tile.modulate = RelicBar.OFF_DIM
			tile.tooltip_text = RelicBar.OFF_WORDS
		_grid.add_child(tile)
	var rows := clampi(ceili(entries.size() / float(COLUMNS)), 1, MAX_ROWS)
	_scroll.custom_minimum_size = Vector2(WIDTH + (14 if entries.size() > COLUMNS * MAX_ROWS else 0), rows * (TILE + GAP) - GAP)
	_show_detail()


func _tile(relic: RelicData, fights: int) -> Button:
	var b := Button.new()
	b.name = "Tile_" + String(relic.id)
	b.custom_minimum_size = Vector2(TILE, TILE)
	b.focus_mode = Control.FOCUS_NONE
	var selected := relic == _selected
	var border := Color.WHITE if selected else (UiKit.rarity_color(relic.rarity) if fights <= 0 else UiKit.TRIM)
	var fill := UiKit.DEEP_TEAL if selected else UiKit.INSET
	for state: String in ["normal", "pressed"]:
		b.add_theme_stylebox_override(state, UiKit.panel_style(fill, border, 2))
	b.add_theme_stylebox_override("hover", UiKit.panel_style(UiKit.DEEP_TEAL, border, 2))
	var icon := UiKit.relic_icon(relic, 48)
	icon.position = Vector2.ONE * (TILE - 48) / 2.0
	icon.size = Vector2(48, 48)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	if fights <= 0:
		var gem := UiKit.rarity_gem(relic.rarity, 16)
		gem.position = Vector2(1, 1)
		b.add_child(gem)
	var badge := UiKit.stack_badge(relic, 15) if fights <= 0 else UiKit.count_badge(str(fights), 15)
	if badge != null:
		badge.offset_left -= 6
		badge.offset_right -= 6
		b.add_child(badge)
	b.pressed.connect(func() -> void:
		_selected = relic
		_refresh.call_deferred())
	b.mouse_entered.connect(_hover.bind(relic))
	b.mouse_exited.connect(_hover.bind(null))
	return b


func _hover(relic: RelicData) -> void:
	_hovered = relic
	_show_detail()


func _show_detail() -> void:
	var relic := _hovered if _hovered != null else _selected
	for child in _icon.get_children() + _grade.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	if relic == null:
		return
	_icon.add_child(UiKit.relic_icon(relic, 64))
	_name.text = relic.display_name
	_name.add_theme_color_override("font_color", UiKit.rarity_color(relic.rarity) if UiKit.has_rarity(relic) else UiKit.GOLD)
	if UiKit.has_rarity(relic):
		_grade.add_child(UiKit.rarity_tag(relic.rarity, 16, 15))
	var max_stacks := UiKit.max_stacks(relic)
	_info.text = "%d/%d" % [RunState.relic_stacks.get(relic.id, 0), max_stacks] if max_stacks > 0 else ""
	for blessing in RunState.blessings:
		if blessing["relic"] == relic:
			_info.text = "%d fights left" % blessing["fights"]
	if RunState.relics_off.has(relic):
		_info.text = RelicBar.OFF_WORDS
	RulesText.set_text(_text, relic.build_description())


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
