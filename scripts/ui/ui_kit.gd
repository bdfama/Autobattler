class_name UiKit
extends RefCounted
## Small helpers to build placeholder UI in code. Colors follow the card style:
## deep blue panels with a gold border.

const BLUE := Color("1d3f8f")
const BLUE_DARK := Color("0f1f4a")
const GOLD := Color("d9a531")
const INK := Color("f2f4fb")
const MUTED := Color("aab6d6")
const BACKGROUND := Color("0b1226")

const ELEMENT_COLORS := {
	CardData.Element.NEUTRAL: Color("8a93a8"),
	CardData.Element.WATER: Color("3b8fe0"),
	CardData.Element.NATURE: Color("4fae4a"),
	CardData.Element.FIRE: Color("e0592b"),
	CardData.Element.SHADOW: Color("8a4fc4"),
}


static func element_color(element: CardData.Element) -> Color:
	return ELEMENT_COLORS.get(element, Color.GRAY)


static func panel_style(bg: Color = BLUE, border: Color = GOLD, border_width: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	return style


static func label(text: String, size: int = 18, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String) -> Label:
	var l := label(text, 40, GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func button(text: String, on_pressed: Callable, min_width: int = 180) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(on_pressed)
	return b


static func centered_column(parent: Control, separation: int = 16) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	return column


## Top bar with HP, gold, floor, deck size and relics.
static func run_header(parent: Control) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = 10
	bar.add_theme_constant_override("separation", 28)
	bar.add_child(label("HP %d/%d" % [RunState.hp, RunState.max_hp], 20, Color("ff8a8a")))
	bar.add_child(label("Gold %d" % RunState.gold, 20, Color("f0c75a")))
	bar.add_child(label("Floor %d/%d" % [RunState.floor_number(), RunState.rules.map_floors], 20))
	bar.add_child(label("Deck %d" % RunState.deck.size(), 20))
	var relic_names: PackedStringArray = []
	for relic in RunState.relics:
		relic_names.append(relic.display_name)
	var relics := label("Relics: %s" % (", ".join(relic_names) if relic_names.size() > 0 else "none"), 16, UiKit.MUTED)
	relics.mouse_filter = Control.MOUSE_FILTER_PASS
	var tips: PackedStringArray = []
	for relic in RunState.relics:
		tips.append("%s: %s" % [relic.display_name, relic.build_description()])
	relics.tooltip_text = "\n".join(tips)
	bar.add_child(relics)
	parent.add_child(bar)
	return bar
