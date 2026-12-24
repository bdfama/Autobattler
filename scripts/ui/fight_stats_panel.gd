class_name FightStatsPanel
extends PanelContainer
## The damage monitor in a fight, from BattleSim.team_stats(): name, a bar stacked per damage
## type and the number, with an icon legend. The bar, colors and icons are shared with
## VictoryPanel.

const NAME_WIDTH := 108.0
const TYPE_COLORS := {
	&"physical": Color("aebccd"),
	&"magic": Color("d465c4"),
	&"poison": Color("4fc23f"),
	&"other": Color("7d7d7d"),
	## Not damage types: the other parts of a source's bar on the victory screen.
	&"heal": Color("8ff0b0"),
	&"block": Color("cfe8ef"),
	## Damage that cost HP, beside the blocked part on the victory screen's Defense tab.
	&"hp": Color("d9534a"),
}
const ELEMENT_TYPES := {
	&"fire": CardData.Element.FIRE,
	&"water": CardData.Element.WATER,
	&"earth": CardData.Element.EARTH,
	&"dark": CardData.Element.DARK,
	&"light": CardData.Element.LIGHT,
	&"lightning": CardData.Element.LIGHTNING,
}
const CARD_ICON := "res://art/cards/icon_%s.png"


## One bar: a colored segment per type, `most` fills it. A light upper edge and a divider keep
## dark colors (Dark) visible on the dark background.
class DamageBar extends Control:
	## From this height on a segment that has room shows its number, once the bar is filled.
	const NUMBER_HEIGHT := 18.0
	const NUMBER_FONT := 14
	const NUMBER_MARGIN := 4.0
	var show_numbers: bool = false
	var segments: Array[Dictionary] = []
	var most: int = 1
	## Share of the bar that is drawn, for the fill animation.
	var reveal: float = 1.0:
		set(value):
			reveal = value
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
		var total := 0
		for segment in segments:
			var from := roundf(size.x * reveal * total / most)
			total += int(segment["value"])
			var width := roundf(size.x * reveal * total / most) - from
			if width <= 0.0:
				continue
			var color := FightStatsPanel.type_color(segment["type"])
			draw_rect(Rect2(from, 0, width, size.y), color)
			draw_rect(Rect2(from, 0, width, 2), color.lightened(0.45))
			if from > 0.0:
				draw_rect(Rect2(from, 0, 1, size.y), Color(1, 1, 1, 0.55))
		for part in numbers():
			var font := UiKit.heading_font()
			var rect: Rect2 = part["rect"]
			var base := Vector2(rect.position.x, roundf((size.y + font.get_ascent(NUMBER_FONT) - font.get_descent(NUMBER_FONT)) / 2.0))
			draw_string_outline(font, base, part["text"], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, NUMBER_FONT, 4, UiKit.OUTLINE)
			draw_string(font, base, part["text"], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, NUMBER_FONT, Color.WHITE)

	## Where each segment lies in the filled bar.
	func rects() -> Array[Rect2]:
		var out: Array[Rect2] = []
		var total := 0
		for segment in segments:
			var from := roundf(size.x * total / most)
			total += int(segment["value"])
			out.append(Rect2(from, 0, roundf(size.x * total / most) - from, size.y))
		return out

	## The numbers drawn now: [{"text", "rect"}]; a segment that is too narrow has none.
	func numbers() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		if not show_numbers or reveal < 0.999 or size.y < NUMBER_HEIGHT:
			return out
		var places := rects()
		for i in segments.size():
			var text := UiKit.number(int(segments[i]["value"]))
			var wide := UiKit.heading_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_FONT).x
			if wide + NUMBER_MARGIN * 2.0 <= places[i].size.x:
				out.append({"text": text, "rect": places[i]})
		return out

	## Over a segment its type and number, else the bar's own text ("" = that of the card around it).
	func _get_tooltip(at_position: Vector2) -> String:
		var places := rects()
		for i in segments.size():
			if places[i].has_point(at_position):
				return "%s: %s" % [FightStatsPanel.type_name(segments[i]["type"]), UiKit.number(int(segments[i]["value"]))]
		return tooltip_text


var _grid: GridContainer
var _legend: HFlowContainer
var _legend_types: Array = []
## One entry per unit: {"name", "bar", "damage"} controls.
var _rows: Array[Dictionary] = []


static func type_color(type: StringName) -> Color:
	if ELEMENT_TYPES.has(type):
		return UiKit.element_color(ELEMENT_TYPES[type])
	return TYPE_COLORS.get(type, TYPE_COLORS[&"other"])


## Sword, wand, element or skull (poison); "heal" and "block" have their own.
static func type_icon(type: StringName) -> Texture2D:
	match type:
		&"physical":
			return UiKit.icon_texture("sword")
		&"magic":
			return UiKit.icon_texture("magic")
		&"heal", &"block":
			return UiKit.icon_texture(String(type))
		&"other":
			return load(CARD_ICON % "neutral")
	return load(CARD_ICON % String(type))


static func type_name(type: StringName) -> String:
	if type == &"hp":
		return "HP lost"
	return "Skills" if type == &"magic" else String(type).capitalize()


## Icon and color swatch per type; the name is the tooltip.
static func legend_entry(type: StringName) -> HBoxContainer:
	var entry := HBoxContainer.new()
	entry.add_theme_constant_override("separation", 3)
	entry.tooltip_text = type_name(type)
	entry.mouse_filter = Control.MOUSE_FILTER_PASS
	var picture := TextureRect.new()
	picture.texture = type_icon(type)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(22, 22)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_child(picture)
	var swatch := ColorRect.new()
	swatch.color = type_color(type)
	swatch.custom_minimum_size = Vector2(10, 10)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	entry.add_child(swatch)
	return entry


## The parts of a bar, in BattleSim.DAMAGE_TYPES order: [{"type", "value"}], no empty ones.
static func segments(by_type: Dictionary) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for type: StringName in BattleSim.DAMAGE_TYPES:
		if int(by_type.get(type, 0)) > 0:
			parts.append({"type": type, "value": int(by_type[type])})
	return parts


func setup(width: float) -> FightStatsPanel:
	custom_minimum_size = Vector2(width, 0)
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.92), UiKit.TRIM, 2)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 2)
	column.add_child(_grid)
	_legend = HFlowContainer.new()
	_legend.add_theme_constant_override("h_separation", 10)
	_legend.add_theme_constant_override("v_separation", 2)
	column.add_child(_legend)
	return self


## A team_stats() row as shown: what was done to You (taken, blocked) is in HP, not points.
## Shield and healing are also given to heroes and stay as they are.
static func in_hp(entry: Dictionary) -> Dictionary:
	var unit: BattleUnit = entry.get("unit")
	if unit == null or not unit.is_commander:
		return entry
	var shown := entry.duplicate()
	shown["taken"] = PlayerHp.to_hp(entry["taken"])
	shown["blocked"] = PlayerHp.to_hp(entry["blocked"])
	return shown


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
		var entry := in_hp(stats[i])
		var row := _rows[i]
		var parts := segments(entry.get("by_type", {}))
		var tip := "%s\nBlocked %d damage, gave %d block" % [entry["name"], entry["blocked"], entry["shield"]]
		for part in parts:
			tip += "\n%s: %d" % [type_name(part["type"]), part["value"]]
		var name_label: Label = row["name"]
		name_label.text = entry["name"]
		name_label.tooltip_text = tip
		name_label.add_theme_color_override("font_color", UiKit.INK if entry["alive"] else UiKit.MUTED.darkened(0.25))
		var bar: DamageBar = row["bar"]
		bar.tooltip_text = tip
		bar.most = most
		bar.segments = parts
		bar.queue_redraw()
		(row["damage"] as Label).text = UiKit.number(entry["damage"])
	_show_legend(segments(types).map(func(part: Dictionary) -> StringName: return part["type"]))


## Only the damage types that occur.
func _show_legend(types: Array) -> void:
	if types == _legend_types:
		return
	_legend_types = types
	for child in _legend.get_children():
		child.queue_free()
	for type: StringName in types:
		_legend.add_child(legend_entry(type))


func _add_row() -> Dictionary:
	var name_label := UiKit.label("", 12, UiKit.INK)
	name_label.custom_minimum_size.x = NAME_WIDTH
	name_label.clip_text = true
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
	_grid.add_child(name_label)
	_grid.add_child(bar)
	return {"name": name_label, "bar": bar, "damage": damage}
