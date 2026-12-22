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

## Popups lie above the battlefield, its panels, damage numbers and effects.
const POPUP_Z := 60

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
const RARITY_COLORS := {
	CardData.Rarity.COMMON: STONE,
	CardData.Rarity.UNCOMMON: Color("7ccf63"),
	CardData.Rarity.RARE: Color("5aaef2"),
	CardData.Rarity.EPIC: Color("c583f0"),
	CardData.Rarity.LEGENDARY: Color("f5b02e"),
}

const ELEMENT_COLORS := {
	CardData.Element.NEUTRAL: Color("8a93a8"),
	CardData.Element.WATER: Color("3b8fe0"),
	CardData.Element.NATURE: Color("4fae4a"),
	CardData.Element.FIRE: Color("e0592b"),
	CardData.Element.SHADOW: Color("8a4fc4"),
	CardData.Element.LIGHT: Color("e0bd45"),
}


static func rarity_color(rarity: CardData.Rarity) -> Color:
	return RARITY_COLORS.get(rarity, STONE)


## Most stacks of a growth relic, 0 for a relic that does not grow.
static func max_stacks(relic: RelicData) -> int:
	for effect in relic.effects:
		var rule := effect as RuleRelicEffect
		if rule != null and rule.growth != RuleRelicEffect.Growth.NONE:
			return rule.max_stacks
	return 0


## Stack count in the bottom right of a relic icon (also 0), or null if the relic does not grow.
static func stack_badge(relic: RelicData, font_size: int) -> Label:
	if max_stacks(relic) <= 0:
		return null
	var badge := label(str(int(RunState.relic_stacks.get(relic.id, 0))), font_size)
	badge.name = "Stacks"
	badge.add_theme_color_override("font_outline_color", Color.BLACK)
	badge.add_theme_constant_override("outline_size", 6)
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


## True if some bag relic can be equipped right now without replacing anything.
static func can_equip_from_bag() -> bool:
	return RunState.relic_bag.any(func(r: RelicData) -> bool: return RunState.equip_problem(r) == "")


## What to tell the player after add_relic(), which returned `equipped`.
static func relic_gain_message(relic: RelicData, equipped: bool) -> String:
	if equipped:
		return "You got %s." % relic.display_name
	var problem := RunState.equip_problem(relic)
	var why := "No free slot, so it is in your relic bag." if problem == "No free relic slot." \
		else "It is in your relic bag: %s" % problem
	return "You got %s. %s Click your relics at the top to swap." % [relic.display_name, why]


## Line on a relic card that warns that the relic will go to the bag.
class BagNote extends Label:
	var relic: RelicData

	func _ready() -> void:
		RunState.changed.connect(refresh)
		refresh()

	func refresh() -> void:
		var list: Array[RelicData] = RunState.relics.duplicate()
		list.append(relic)
		# Same check as add_relic(), which has no public dry run.
		visible = not RunState.relics.has(relic) and not RunState.relic_bag.has(relic) \
			and RunState._relic_problem(list) != ""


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
	var rarity := rarity_color(relic.rarity)
	b.add_theme_stylebox_override("normal", panel_style(RELIC_COLOR.darkened(0.65), rarity, 3))
	b.add_theme_stylebox_override("hover", panel_style(RELIC_COLOR.darkened(0.45), rarity, 4))
	b.add_theme_stylebox_override("disabled", panel_style(RELIC_COLOR.darkened(0.8), rarity.darkened(0.45), 2))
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
	texts.add_child(label(relic.display_name + note, 17, rarity))
	if RunState.relic_size(relic) > 1:
		texts.add_child(label("%d slots" % RunState.relic_size(relic), 13, MUTED))
	var text := label(relic.build_description(), 13)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(width - 96, 0)
	texts.add_child(text)
	var bag_note := BagNote.new()
	bag_note.relic = relic
	bag_note.text = "No free slot: goes to your relic bag."
	bag_note.add_theme_font_size_override("font_size", 13)
	bag_note.add_theme_color_override("font_color", GOLD)
	bag_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bag_note.custom_minimum_size = Vector2(width - 96, 0)
	texts.add_child(bag_note)
	# Buttons don't grow with their children, so follow the text's height.
	var fit := func() -> void: b.custom_minimum_size.y = maxf(row.get_combined_minimum_size().y + 20, 88)
	row.minimum_size_changed.connect(fit)
	fit.call()
	return b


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
	bar.add_child(RelicBar.new().setup(parent))
	if not RunState.afflictions.is_empty():
		var names: PackedStringArray = []
		var curse_tips: PackedStringArray = []
		for affliction in RunState.afflictions:
			names.append(affliction.display_name)
			curse_tips.append("%s: %s" % [affliction.display_name, affliction.build_description()])
		var curses := label("Curses: %s" % ", ".join(names), 16, Color("e08ab4"))
		curses.mouse_filter = Control.MOUSE_FILTER_PASS
		curses.tooltip_text = "\n".join(curse_tips)
		# Takes the room that is left, so a long list never pushes the header off screen.
		curses.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		curses.size_flags_stretch_ratio = 100.0
		curses.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	overlay.z_index = 150 # Above POPUP_Z: these can open on top of a full-screen popup.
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
