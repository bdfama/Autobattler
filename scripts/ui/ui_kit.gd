class_name UiKit
extends RefCounted
## Small helpers to build placeholder UI in code. Colors follow the card style:
## deep blue panels with a gold border.

# Davy's palette (2026-12-21): DCAA89, D6794D, 30525C, 4C848D, C35627, BFB9B5.
const SAND := Color("dcaa89")
const ORANGE := Color("d6794d")
const DEEP_TEAL := Color("30525c")
const TEAL := Color("4c848d")
const RUST := Color("c35627")
const STONE := Color("bfb9b5")

## General UI colors, derived from the palette.
const BLUE := DEEP_TEAL ## Panels.
const BLUE_DARK := Color("1d3238") ## Dark panels.
const GOLD := SAND ## Borders, titles, highlights.
const INK := Color("f4efe9")
const MUTED := Color("b7c4c6")
const BACKGROUND := Color("132125")

## One color per card type. Relics use RELIC_COLOR.
const KIND_COLORS := {
	CardData.Kind.HERO: TEAL,
	CardData.Kind.PLAYER: SAND,
	CardData.Kind.ITEM: STONE,
	CardData.Kind.SPELL: RUST,
	CardData.Kind.CURSE: CURSE_COLOR,
	CardData.Kind.SKILL: SKILL_COLOR,
}
const SKILL_COLOR := Color("8f7ad8") ## Skill cards (equipped on heroes).
const CURSE_COLOR := Color("7a3b5e") ## Curses and afflictions.
const RELIC_COLOR := ORANGE

const ELEMENT_COLORS := {
	CardData.Element.NEUTRAL: Color("8a93a8"),
	CardData.Element.WATER: Color("3b8fe0"),
	CardData.Element.NATURE: Color("4fae4a"),
	CardData.Element.FIRE: Color("e0592b"),
	CardData.Element.SHADOW: Color("8a4fc4"),
	CardData.Element.LIGHT: Color("e0bd45"),
}


static func kind_color(kind: CardData.Kind) -> Color:
	return KIND_COLORS.get(kind, STONE)


## Card frame: dark body in the type color, border in the type color itself.
static func card_style(kind: CardData.Kind, border_width: int = 4) -> StyleBoxFlat:
	var color := kind_color(kind)
	return panel_style(color.darkened(0.6), color, border_width)


## Button styled in the relic color.
static func relic_button(text: String, on_pressed: Callable, min_width: int = 260) -> Button:
	var b := button(text, on_pressed, min_width)
	b.add_theme_stylebox_override("normal", panel_style(RELIC_COLOR.darkened(0.55), RELIC_COLOR, 2))
	b.add_theme_stylebox_override("hover", panel_style(RELIC_COLOR.darkened(0.35), RELIC_COLOR, 3))
	b.add_theme_stylebox_override("disabled", panel_style(RELIC_COLOR.darkened(0.75), RELIC_COLOR.darkened(0.5), 1))
	return b


## The relic's own picture, or its first letter if it has none (blessings).
static func relic_icon(relic: RelicData, side: int = 32) -> Control:
	if relic.art == null:
		var letter := label(relic.display_name.left(1), side / 2, RELIC_COLOR)
		letter.custom_minimum_size = Vector2(side, side)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return letter
	var picture := TextureRect.new()
	picture.texture = relic.art
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(side, side)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture


## Big button to take or buy a relic: icon, name and the full text of what it does.
static func relic_card(relic: RelicData, on_pressed: Callable, note: String = "", width: int = 280) -> Button:
	var b := relic_button("", on_pressed, width)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(relic_icon(relic, 64))
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	texts.add_child(label(relic.display_name + note, 17, GOLD))
	var text := label(relic.build_description(), 13)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(width - 96, 0)
	texts.add_child(text)
	# Buttons don't grow with their children, so follow the text's height.
	var fit := func() -> void: b.custom_minimum_size.y = maxf(row.get_combined_minimum_size().y + 20, 88)
	row.minimum_size_changed.connect(fit)
	fit.call()
	return b


const HEADER_RELICS := 9

## Relic icons for the header; hover for the text, click for the whole list. The icons are
## named "Relic_<id>" so a fight can flash them.
static func _relic_bar(parent: Control) -> Control:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 4)
	if RunState.relics.is_empty() and RunState.blessings.is_empty():
		row.add_child(label("Relics: none", 16, MUTED))
		return row
	var shown := RunState.relics.slice(0, HEADER_RELICS)
	for relic in shown:
		var b := Button.new()
		b.flat = true
		b.name = "Relic_%s" % relic.id
		b.custom_minimum_size = Vector2(34, 32)
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b.tooltip_text = "%s\n%s" % [relic.display_name, relic.build_description()]
		b.focus_mode = Control.FOCUS_NONE
		var icon := relic_icon(relic, 32)
		icon.position = Vector2(1, 0)
		icon.size = Vector2(32, 32)
		b.add_child(icon)
		b.pressed.connect(RelicList.open.bind(parent))
		row.add_child(b)
	var more: PackedStringArray = []
	if RunState.relics.size() > shown.size():
		more.append("+%d" % (RunState.relics.size() - shown.size()))
	if not RunState.blessings.is_empty():
		more.append("Blessings %d" % RunState.blessings.size())
	if not more.is_empty():
		var rest := Button.new()
		rest.flat = true
		rest.text = " · ".join(more)
		rest.add_theme_font_size_override("font_size", 15)
		rest.add_theme_color_override("font_color", MUTED)
		rest.focus_mode = Control.FOCUS_NONE
		rest.pressed.connect(RelicList.open.bind(parent))
		row.add_child(rest)
	return row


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


## Top bar with HP, gold, floor, number of combat cards and relics.
static func run_header(parent: Control) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16
	bar.offset_right = -16
	bar.offset_top = 10
	bar.add_theme_constant_override("separation", 28)
	if RunState.player_class != null:
		var who := label(RunState.player_class.display_name, 20, UiKit.SAND)
		who.mouse_filter = Control.MOUSE_FILTER_PASS
		who.tooltip_text = RunState.player_class.passive_text()
		bar.add_child(who)
	bar.add_child(label("HP %d/%d" % [RunState.hp, RunState.max_hp], 20, Color("ff8a8a")))
	bar.add_child(label("Gold %d" % RunState.gold, 20, Color("f0c75a")))
	bar.add_child(label("%s · Floor %d/%d" % [RunState.act_name(), RunState.floor_number(), RunState.act_floors()], 20))
	bar.add_child(label("Cards %d" % RunState.draw_pile().size(), 20))
	bar.add_child(_relic_bar(parent))
	if not RunState.afflictions.is_empty():
		var names: PackedStringArray = []
		var curse_tips: PackedStringArray = []
		for affliction in RunState.afflictions:
			names.append(affliction.display_name)
			curse_tips.append("%s: %s" % [affliction.display_name, affliction.build_description()])
		var curses := label("Curses: %s" % ", ".join(names), 16, Color("e08ab4"))
		curses.mouse_filter = Control.MOUSE_FILTER_PASS
		curses.tooltip_text = "\n".join(curse_tips)
		bar.add_child(curses)
	parent.add_child(bar)
	return bar


const NATURAL_COLOR := Color("3f8f3a")
const MECHANIC_COLOR := Color("a8743a")
const LOCK_REASON := "Stuck until a campfire frees gems or the world ends."


static func origin_color(origin: CardInstance.Origin) -> Color:
	return MECHANIC_COLOR if origin == CardInstance.Origin.MECH else NATURAL_COLOR


## "N" (Nature), "M" (Mech) or both (Hybrid) as small colored squares.
static func origin_badge(origin: CardInstance.Origin) -> Control:
	var badge := Control.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var letters: Array = []
	if origin == CardInstance.Origin.NATURE or origin == CardInstance.Origin.HYBRID:
		letters.append(["N", NATURAL_COLOR])
	if origin == CardInstance.Origin.MECH or origin == CardInstance.Origin.HYBRID:
		letters.append(["M", MECHANIC_COLOR])
	for i in letters.size():
		var back := ColorRect.new()
		back.color = letters[i][1]
		back.position = Vector2(i * 13, 0)
		back.size = Vector2(12, 13)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(back)
		var letter := label(letters[i][0], 10, INK)
		letter.position = back.position + Vector2(2, -1)
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(letter)
	badge.size = Vector2(maxi(letters.size(), 0) * 13, 13)
	return badge


## A small padlock for gear that is stuck.
static func lock_mark() -> Control:
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size = Vector2(14, 16)
	for part: Array in [[Rect2(0, 6, 14, 10), Color.BLACK], [Rect2(2, 0, 10, 8), Color.BLACK], [Rect2(3, 1, 8, 2), SAND],
			[Rect2(3, 1, 2, 7), SAND], [Rect2(9, 1, 2, 7), SAND], [Rect2(1, 7, 12, 8), SAND], [Rect2(6, 9, 2, 4), Color.BLACK]]:
		var rect := ColorRect.new()
		rect.position = part[0].position
		rect.size = part[0].size
		rect.color = part[1]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_child(rect)
	return mark


## Dark overlay with a centered gold panel; returns the panel's column.
static func popup_column(overlay: Control, separation: int = 10) -> VBoxContainer:
	overlay.top_level = true
	overlay.z_index = 150
	overlay.position = Vector2.ZERO
	overlay.size = overlay.get_viewport_rect().size
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.75)
	shade.size = overlay.size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.size = overlay.size
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_style(BLUE_DARK, GOLD, 3))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	panel.add_child(column)
	return column
