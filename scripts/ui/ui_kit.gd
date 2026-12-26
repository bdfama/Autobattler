class_name UiKit
extends RefCounted
## Small helpers to build the UI in code, in the "Teal Grove" style: deep teal pixel
## frames with a brass trim (PixelFrame) and a shared theme (TealTheme).

# Davy's palette (2026-12-21): DCAA89, D6794D, 30525C, 4C848D, C35627, BFB9B5.
const SAND := Color("dcaa89")
const ORANGE := Color("d6794d")
const DEEP_TEAL := Color("30525c")
const TEAL := Color("4c848d")
const RUST := Color("c35627")
const STONE := Color("bfb9b5")

## "Teal Grove" interface palette.
const BACKGROUND := Color("0f1c1e")
const PANEL := Color("1f3f45")
const INSET := Color("13272b")
const TRIM := Color("b98d52")
const TRIM_LIGHT := Color("f0cf8e")
const TRIM_DARK := Color("64472a")
const INK := Color("f5eedd")
const MUTED := Color("a9c2bd")
const BUTTON := Color("a84f28") ## Main action.
const GLOW := Color("5fc4b0")
const OUTLINE := Color("060d0e")
const DISABLED_FILL := Color("1a2a2d")
const DISABLED_TRIM := Color("4d4a40")
const DISABLED_TEXT := Color("93a8a4") ## 5.8:1 on DISABLED_FILL.

## General names used by the screens.
const BLUE := PANEL ## Panels.
const BLUE_DARK := INSET ## Dark panels.
const GOLD := TRIM_LIGHT ## Titles and highlights; as a border: bright brass (selected).

## The font is VT323 everywhere; screen titles are at 40, without smoothing.
const TEXT_SIZE := 17 ## Normal labels and buttons.
const MIN_TEXT_SIZE := 15 ## Smallest body text; only tiny chips go below (small_label).
const HEADING_SIZE := 22 ## From here on text is SemiBold.
const TITLE_SIZE := 40
const HEADER_HEIGHT := 46.0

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
## The fusion skill of a merged hero: fill, rim and name.
const FUSION_BG := Color("3a2660")
const FUSION_TRIM := Color("c9a6ff")
const FUSION_INK := Color("e6d6ff")
const CURSE_COLOR := Color("7a3b5e") ## Curses and afflictions.
const RELIC_COLOR := ORANGE
## VT323 made 1.2 times larger, so sizes read like in any other font. It has one weight.
const TEXT_FONT: FontFile = preload("res://art/fonts/VT323-Text.ttf")
const TITLE_FONT: FontFile = preload("res://art/fonts/VT323-Title.ttf")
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
	CardData.Element.EARTH: Color("9c6838"),
	CardData.Element.FIRE: Color("e0592b"),
	CardData.Element.DARK: Color("5d3094"),
	CardData.Element.LIGHT: Color("e0bd45"),
	CardData.Element.LIGHTNING: Color("1f9c92"),
}


## Body text; the engine font fills in what VT323 lacks.
static func text_font() -> FontFile:
	return _with_fallback(TEXT_FONT)


## Buttons and tooltips.
static func medium_font() -> FontFile:
	return _with_fallback(TEXT_FONT)


## Small headings and names.
static func heading_font() -> FontFile:
	return _with_fallback(TEXT_FONT)


## The same font without smoothing, for large titles and numbers only.
static func title_font() -> FontFile:
	return _with_fallback(TITLE_FONT)


static func _with_fallback(font: FontFile) -> FontFile:
	if font.fallbacks.is_empty():
		font.fallbacks = [ThemeDB.fallback_font]
	return font


## The wanted size, but never below what is readable.
static func font_size(size: int) -> int:
	return maxi(size, MIN_TEXT_SIZE)


## For one-line text in a narrow box: shrinks it (not below `small_size`) until it fits `width`.
static func fit_label(l: Label, width: float, small_size: int) -> void:
	var font := l.get_theme_font("font") if l.has_theme_font_override("font") else text_font()
	var size := l.get_theme_font_size("font_size") if l.has_theme_font_size_override("font_size") else TEXT_SIZE
	while size > small_size and font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	l.add_theme_font_size_override("font_size", size)


## The group of a castable card; the older cards without one get it from their effects.
static func spell_group_of(card: CardData) -> CardData.SpellGroup:
	if card.spell_group != CardData.SpellGroup.NONE:
		return card.spell_group
	if card.effects.any(func(e: Effect) -> bool: return e is DamageEffect):
		return CardData.SpellGroup.DAMAGE
	if card.effects.any(func(e: Effect) -> bool: return e is HealEffect):
		return CardData.SpellGroup.HEALING
	if card.aims_at_enemies():
		return CardData.SpellGroup.DEBUFF
	return CardData.SpellGroup.BUFF


static func rarity_color(rarity: CardData.Rarity) -> Color:
	return RARITY_COLORS.get(rarity, STONE)


## Grades from low to high; the enum has Legendary before Epic.
const RARITY_GRADE := {
	CardData.Rarity.COMMON: 1, CardData.Rarity.UNCOMMON: 2, CardData.Rarity.RARE: 3,
	CardData.Rarity.EPIC: 4, CardData.Rarity.LEGENDARY: 5,
}


## Heroes, curses and well blessings have no grade: they get no gem.
static func has_rarity(content: Resource) -> bool:
	if content is CardData:
		return content.kind not in [CardData.Kind.CURSE, CardData.Kind.HERO]
	return content is RelicData and not CardDB.library.blessings.has(content.id)


static func rarity_texture(rarity: CardData.Rarity, side: int = 22) -> Texture2D:
	var size := "icon" if side >= 22 else ("small" if side >= 16 else "tiny")
	return load(ICON % [size, "rarity_%d" % RARITY_GRADE[rarity]])


## The gem of a grade (bead, triangle, diamond, hexagon, crown). Drawn at 11, 16 and 22 px.
static func rarity_gem(rarity: CardData.Rarity, side: int = 16) -> TextureRect:
	var gem := _icon_rect(rarity_texture(rarity, side), side)
	gem.name = "RarityGem"
	gem.size = Vector2(side, side)
	return gem


## The gem with the name of the grade in its color.
static func rarity_tag(rarity: CardData.Rarity, side: int = 16, size: int = 14) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "RarityTag"
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rarity_gem(rarity, side))
	var word := small_label(CardData.rarity_name(rarity), size, rarity_color(rarity))
	word.name = "RarityName"
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	return row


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
	return count_badge(str(int(RunState.relic_stacks.get(relic.id, 0))), font_size)


## A small number in the bottom right corner of an icon.
static func count_badge(text: String, font_size: int) -> Label:
	var badge := small_label(text, font_size)
	badge.name = "Stacks"
	badge.add_theme_color_override("font_outline_color", Color.BLACK)
	badge.add_theme_constant_override("outline_size", 3)
	badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge


const ICON := "res://art/ui/%s_%s.png"
const HP_COLOR := Color("ff8a8a")
const COIN_COLOR := Color("f0c75a")
const CURSE_TEXT := Color("e08ab4")
const BETTER := Color("7fe08a")
const WORSE := Color("ff8a8a")


static func icon_texture(id: String, side: int = 22) -> Texture2D:
	if id.begins_with("status/"): # The status icons are one size.
		if StatusGlyphs.has(id.trim_prefix("status/")):
			return StatusGlyphs.texture(id.trim_prefix("status/"))
		return load("res://art/ui/%s.png" % id)
	return load(ICON % ["small" if side < 22 else "icon", id])


## A small picture from art/ui (heart, coin, sword, ...). The pictures are 32 px and are drawn
## at the asked size.
static func icon(id: String, side: int = 22) -> TextureRect:
	return _icon_rect(icon_texture(id, side), side)


static func _icon_rect(texture: Texture2D, side: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = picture_filter(texture, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Smooth for a picture drawn smaller than it is, sharp pixels otherwise.
static func picture_filter(texture: Texture2D, side: float) -> CanvasItem.TextureFilter:
	if texture != null and texture.get_width() > side:
		return CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return CanvasItem.TEXTURE_FILTER_NEAREST


## Puts an icon of art/ui before a button's text, drawn at `side` pixels.
static func button_icon(b: Button, id: String, side: int = 16) -> Button:
	b.icon = icon_texture(id, side)
	b.texture_filter = picture_filter(b.icon, side)
	b.add_theme_constant_override("icon_max_width", side)
	b.add_theme_constant_override("h_separation", 5)
	return b


## An icon with a number; `tip` says in words what it is.
static func stat(id: String, text: String, size: int = TEXT_SIZE, color: Color = INK, tip: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.add_child(icon(id, 16 if size < 16 else 22))
	var value := label(text, size, color)
	value.name = "Value"
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value)
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	return row


## A button that costs gold: words, then a coin with the price, then `after`.
static func price_button(text: String, price: int, on_pressed: Callable, min_width: int = 180, after: String = "",
		enabled: bool = true, main: bool = false) -> Button:
	return icon_button(text, "coin", str(price), COIN_COLOR, on_pressed, min_width, after, enabled, main)


## A button with words, then an icon with its value, then `after`.
static func icon_button(text: String, icon_id: String, value: String, value_color: Color, on_pressed: Callable,
		min_width: int = 180, after: String = "", enabled: bool = true, main: bool = false) -> Button:
	var b := primary_button("", on_pressed, min_width) if main else button("", on_pressed, min_width)
	b.disabled = not enabled
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color := INK if enabled else DISABLED_TEXT
	var words := func(part: String) -> void:
		if part == "":
			return
		var l := label(part, TEXT_SIZE, color)
		l.add_theme_font_override("font", medium_font())
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
	words.call(text)
	row.add_child(stat(icon_id, value, TEXT_SIZE, value_color if enabled else DISABLED_TEXT))
	words.call(after)
	if not enabled:
		row.modulate = Color(1, 1, 1, 0.75)
	b.add_child(row)
	# Buttons don't grow with their children.
	var fit := func() -> void: b.custom_minimum_size.x = maxf(min_width, row.get_combined_minimum_size().x + 36)
	row.minimum_size_changed.connect(fit)
	fit.call()
	return b


static func kind_color(kind: CardData.Kind) -> Color:
	return KIND_COLORS.get(kind, STONE)


## Card frame: dark body in the type color, border in the type color itself.
static func card_style(kind: CardData.Kind, border_width: int = 4) -> PixelFrame:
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
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
## `price` adds a coin with the price, `note` a word after the name.
static func relic_card(relic: RelicData, on_pressed: Callable, note: String = "", width: int = 280, price: int = 0) -> Button:
	var b := relic_button("", on_pressed, width)
	var graded := has_rarity(relic)
	var rarity := rarity_color(relic.rarity) if graded else GOLD
	b.add_theme_stylebox_override("normal", panel_style(RELIC_COLOR.darkened(0.65), rarity, 3))
	b.add_theme_stylebox_override("hover", panel_style(RELIC_COLOR.darkened(0.45), rarity, 4))
	b.add_theme_stylebox_override("disabled", panel_style(RELIC_COLOR.darkened(0.8), rarity.darkened(0.45), 2))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var picture := VBoxContainer.new()
	picture.alignment = BoxContainer.ALIGNMENT_CENTER
	picture.add_theme_constant_override("separation", 1)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var icon_box := relic_icon(relic, 64)
	picture.add_child(icon_box)
	if graded: # Gem on the icon and the word below it, so the text column stays as it was.
		var gem := rarity_gem(relic.rarity, 22)
		gem.position = Vector2(-7, -7)
		icon_box.add_child(gem)
		var word := small_label(CardData.rarity_name(relic.rarity), 13, rarity)
		word.name = "RarityName"
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fit_label(word, 64, 11)
		picture.add_child(word)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	texts.add_child(top)
	top.add_child(heading(relic.display_name, 17, rarity))
	if note != "":
		top.add_child(label(note, 15, MUTED))
	if price > 0:
		top.add_child(stat("coin", str(price), 17, COIN_COLOR))
	b.tooltip_text = relic.build_description()
	texts.add_child(RulesText.create(relic.build_description(), CardData.Element.NEUTRAL, width - 108, 15))
	# Buttons don't grow with their children, so follow the text's height.
	var fit := func() -> void: b.custom_minimum_size.y = maxf(row.get_combined_minimum_size().y + 32, 96)
	row.minimum_size_changed.connect(fit)
	fit.call()
	return b


## A whole number with thousands separators: 12,340.
static func number(value: int) -> String:
	var digits := str(absi(value))
	for at in range(digits.length() - 3, 0, -3):
		digits = digits.insert(at, ",")
	return "-" + digits if value < 0 else digits


static func combo_type_color(type: CardData.ComboType) -> Color:
	match type:
		CardData.ComboType.BRIDGE:
			return Color("9fd8ff")
		CardData.ComboType.DETONATE:
			return Color("ff9a5c")
	return Color("ffe38a")


static func element_color(element: CardData.Element) -> Color:
	return ELEMENT_COLORS.get(element, Color.GRAY)


## A pixel frame. Width 1 is thin, 2 and 3 are normal, 4 is heavy (selected).
static func panel_style(bg: Color = BLUE, border: Color = TRIM, border_width: int = 3) -> PixelFrame:
	TealTheme.install()
	var weight := 1 if border_width <= 1 else (2 if border_width <= 3 else 3)
	return PixelFrame.create(bg, border, weight)


## The frame of big panels and popups, with a diamond on each corner.
static func big_panel_style(bg: Color = BLUE, border: Color = TRIM) -> PixelFrame:
	TealTheme.install()
	var style := PixelFrame.create(bg, border, 2, true)
	style.set_content_margin_all(20)
	return style


static func label(text: String, size: int = TEXT_SIZE, color: Color = INK) -> Label:
	TealTheme.install()
	var l := Label.new()
	l.text = text
	var real_size := font_size(size)
	if real_size >= TITLE_SIZE:
		l.add_theme_font_override("font", title_font())
	elif real_size >= HEADING_SIZE:
		l.add_theme_font_override("font", heading_font())
	l.add_theme_font_size_override("font_size", real_size)
	l.add_theme_color_override("font_color", color)
	return l


## A name or small heading, in SemiBold.
static func heading(text: String, size: int = TEXT_SIZE, color: Color = GOLD) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", heading_font())
	return l


## Below the normal minimum: only for numbers and names on tiny chips and icons.
static func small_label(text: String, size: int, color: Color = INK) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", medium_font())
	l.add_theme_font_size_override("font_size", size)
	return l


static func title(text: String) -> Label:
	var l := label(text, 40, GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func button(text: String, on_pressed: Callable, min_width: int = 180) -> Button:
	TealTheme.install()
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, 44)
	b.pressed.connect(on_pressed)
	return b


## The main action of a screen.
static func primary_button(text: String, on_pressed: Callable, min_width: int = 180) -> Button:
	var b := button(text, on_pressed, min_width)
	b.theme_type_variation = &"PrimaryButton"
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


## The centered big panel that holds a screen's content; returns the panel's column.
static func screen_panel(parent: Control, separation: int = 16, under_header: bool = false) -> VBoxContainer:
	var outer := centered_column(parent)
	if under_header:
		below_header(outer)
	return group(outer, separation, 28)


## Keeps a centered_column clear of the run header.
static func below_header(column: VBoxContainer) -> void:
	(column.get_parent() as Control).offset_top = HEADER_HEIGHT + 4


## A big panel that groups things which belong together; returns its column.
static func group(parent: Control, separation: int = 8, margin: int = 16) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := big_panel_style(Color(PANEL, 0.96))
	style.set_content_margin_all(margin)
	# The trim takes about 10 px, so tight groups still need air beside the text.
	style.content_margin_left = maxf(margin, 22)
	style.content_margin_right = style.content_margin_left
	panel.add_theme_stylebox_override("panel", style)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	panel.add_child(column)
	return column


## How interest works, with the numbers of the rules.
static func interest_rule() -> String:
	return "Interest: 1 gold per %d saved, at most %d" % [RunState.rules.interest_step, RunState.rules.interest_max]


## Top bar: HP, gold, world and floor, curses, then the relics. Only icons and numbers; the
## tooltips explain them. `keep_free` is the width a screen needs for its own buttons at the right,
## `recipes` = false when the screen has its own "Recipes" button.
static func run_header(parent: Control, keep_free: float = 0.0, recipes: bool = true) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 16
	bar.offset_right = -16 - keep_free
	bar.offset_top = 6
	bar.add_theme_constant_override("separation", 24)
	bar.draw.connect(_draw_header_strip.bind(bar))
	var tip := "Your HP"
	if RunState.player_class != null:
		tip = "%s: your HP" % RunState.player_class.display_name
		if RunState.player_class.passive != null:
			tip += "\n%s: %s" % [RunState.player_class.passive.display_name, RunState.player_class.passive_text()]
	var hp := stat("heart", "%d/%d" % [RunState.hp, RunState.max_hp], 20, HP_COLOR, tip)
	hp.name = "Hp"
	bar.add_child(hp)
	var gold := stat("coin", str(RunState.gold), 20, COIN_COLOR,
		"Gold\n+%d interest after your next won fight\n%s" % [RunState.interest(), interest_rule()])
	gold.name = "Gold"
	bar.add_child(gold)
	var place := label("%s %d/%d" % [RunState.act_name(), RunState.floor_number(), RunState.act_floors()], 20)
	place.name = "Place"
	place.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place.size_flags_vertical = Control.SIZE_FILL
	place.mouse_filter = Control.MOUSE_FILTER_PASS
	place.tooltip_text = "Fight %d of %d in this world" % [RunState.floor_number(), RunState.act_floors()]
	bar.add_child(place)
	if not RunState.afflictions.is_empty():
		var curse_tips: PackedStringArray = []
		for affliction in RunState.afflictions:
			curse_tips.append("%s: %s" % [affliction.display_name, affliction.build_description()])
		var curses := stat("curse", str(RunState.afflictions.size()), 20, CURSE_TEXT, "Curses\n" + "\n".join(curse_tips))
		curses.name = "Curses"
		bar.add_child(curses)
	if recipes:
		var book := RecipeBookButton.new()
		book.host = parent
		bar.add_child(book)
	bar.add_child(RelicBar.new().setup(parent))
	parent.add_child(bar)
	return bar


## The strip behind the header, drawn by the header itself across the whole screen.
static func _draw_header_strip(bar: Control) -> void:
	var at := -bar.position
	var width := bar.get_viewport_rect().size.x
	bar.draw_style_box(panel_style(INSET, TRIM, 2), Rect2(at, Vector2(width, HEADER_HEIGHT + 4)))


const NATURAL_COLOR := Color("3f8f3a")
const MECHANIC_COLOR := Color("a8743a")
const LOCK_REASON := "Stuck until the world ends."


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
		_add_badge_letter(back, letters[i][0])
	badge.size = Vector2(maxi(letters.size(), 0) * 13, 13)
	return badge


## 5x5 letters at 2x: no font is crisp and small enough for the badge.
const BADGE_LETTERS := {
	"N": ["#...#", "##..#", "#.#.#", "#..##", "#...#"],
	"M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
}


static func _add_badge_letter(back: ColorRect, letter: String) -> void:
	for y in 5:
		for x in 5:
			if BADGE_LETTERS[letter][y][x] != "#":
				continue
			var dot := ColorRect.new()
			dot.color = INK
			dot.position = Vector2(1 + x * 2, 1 + y * 2)
			dot.size = Vector2(2, 2)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			back.add_child(dot)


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
	panel.add_theme_stylebox_override("panel", big_panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	panel.add_child(column)
	return column


## A blocked amount over a unit: shield and number, steel blue. Place it, then float_away().
static func blocked_note(text: String) -> HBoxContainer:
	var note := HBoxContainer.new()
	note.name = "Blocked"
	note.z_index = 20
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_theme_constant_override("separation", 3)
	var shield := icon("block", 22)
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(shield)
	var words := UiKit.heading(text, 19, Color("a8d4ff"))
	words.add_theme_color_override("font_outline_color", Color.BLACK)
	words.add_theme_constant_override("outline_size", 6)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(words)
	return note


## Rises and fades; `note` must be in the tree.
static func float_away(note: Control) -> void:
	var tween := note.create_tween()
	tween.tween_property(note, "position:y", note.position.y - 30.0, 1.1)
	tween.parallel().tween_property(note, "modulate:a", 0.0, 0.4).set_delay(0.7)
	tween.tween_callback(note.queue_free)
