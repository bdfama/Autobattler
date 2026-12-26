class_name ThreatPanel
extends RefCounted
## What waits in a world, in one look on the map and in the shop: a boss's bans (red, forbidden
## sign) and an Epic's trick (purple and orange). Texts come from BanData and TrickData.

const BAN_TRIM := Color("e0443a")
const BAN_FILL := Color("3a1214")
const BAN_INK := Color("ff8a7a")
const TRICK_TRIM := Color("9b62d0")
const TRICK_FILL := Color("26163a")
const TRICK_INK := Color("ffa45c")


## `ban` is one of RunState.bans: {"id", "element"}.
static func ban_data(ban: Dictionary) -> BanData:
	return CardDB.library.bans.get(ban["id"])


static func ban(entry: Dictionary, width: float) -> PanelContainer:
	var data := ban_data(entry)
	return _panel(data.title(entry["element"]), data.describe(entry["element"]), width,
			BAN_FILL, BAN_TRIM, BAN_INK, forbidden_sign(14))


static func trick(data: TrickData, act: int, width: float) -> PanelContainer:
	var panel := _panel(data.display_name, data.describe(act), width, TRICK_FILL, TRICK_TRIM, TRICK_INK, null)
	panel.name = "Trick"
	return panel


## An Elite's passives: its name, theirs on a wrapped line, their texts in the tooltip.
static func passives(who: String, names: String, texts: String, width: float) -> PanelContainer:
	var panel := _panel(who, names, width, TRICK_FILL, TRICK_TRIM, TRICK_INK, null)
	panel.tooltip_text = "%s\n%s" % [who, texts]
	return panel


## A circle with a bar through it, drawn in code.
static func forbidden_sign(side: int) -> Control:
	var mark := Control.new()
	mark.name = "Forbidden"
	mark.custom_minimum_size = Vector2(side, side)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		var middle := mark.size / 2.0
		var radius := side / 2.0 - 1.0
		var slant := Vector2(radius, radius) * 0.7
		mark.draw_arc(middle, radius, 0.0, TAU, 20, BAN_TRIM, 2.0, true)
		mark.draw_line(middle - slant, middle + slant, BAN_TRIM, 2.0, true))
	return mark


static func _panel(title: String, text: String, width: float, fill: Color, trim: Color, ink: Color,
		icon: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.tooltip_text = "%s\n%s" % [title, text]
	var style := UiKit.panel_style(fill, trim, 1) # The thin frame: the cards are full.
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	if icon != null:
		top.add_child(icon)
	var heading := UiKit.heading(title, 16, ink)
	heading.name = "Title"
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(heading)
	var body := RulesText.create(text, CardData.Element.NEUTRAL, width - 16.0, 15)
	body.name = "Text"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(body)
	return panel
