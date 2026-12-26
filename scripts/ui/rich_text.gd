class_name RulesText
extends RefCounted
## Turns a plain English description into BBCode: element names become their icon, damage
## is a number in the element's color, heal, block, the terms of Terms, percentages and
## seconds get their own color. The plain text stays available for tooltips.

const HEAL := Color("86f5ac")
const BLOCK := Color("c9cfd9") ## Steel: greyer and another hue than Water.
const MANA := Color("93eef2")
const VALUE := Color("f7e2a6") ## Percentages and seconds.
## Text colors on the dark panels, all at least 4.5:1 (also on DEEP_TEAL).
const ELEMENT_TEXT := {
	CardData.Element.NEUTRAL: Color("dbe0ea"),
	CardData.Element.WATER: Color("95d2ff"),
	CardData.Element.EARTH: Color("e7b580"),
	CardData.Element.FIRE: Color("ffb287"),
	CardData.Element.DARK: Color("dcbcff"),
	CardData.Element.LIGHT: Color("ffe27a"),
	CardData.Element.LIGHTNING: Color("8ff2e4"),
}
const FORMULA_SCALE := 0.8 ## "(1.5 x MAGIC)" reads as a side note.
static var MAGIC_TEXT := readable(Color("a45cff"))
static var ATTACK_TEXT := readable(Color("3d9bff")) ## ATTACK and Strength.
static var CRIT_TEXT := readable(Color("ff3b3b"))
const ICON := "res://art/cards/icon_%s.png"
const ELEMENT_WORDS := "water|earth|fire|dark|lightning|light"
const STATUS_WORDS := "burn(?:ing)?|poison(?:ed)?|regen|strength|weak|thorns|stun(?:ned)?|shock(?:ed)?|rage|slow(?:ed)?|blind(?:ed)?"

static var _regex: RegEx


## A label that grows with its text and lets the mouse through. `width` wraps the lines;
## `element` colors damage that names no element (the card's or skill's own).
static func create(text: String, element: CardData.Element = CardData.Element.NEUTRAL, width: float = 0.0,
		size: int = 16, color: Color = UiKit.INK, centered: bool = false, keep_names: bool = false) -> RichTextLabel:
	TealTheme.install()
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.custom_minimum_size = Vector2(width, 0)
	label.add_theme_color_override("default_color", color)
	set_size(label, size)
	set_text(label, text, element, centered, keep_names)
	return label


static func set_size(label: RichTextLabel, size: int) -> void:
	label.add_theme_font_size_override("normal_font_size", size)
	label.add_theme_font_size_override("bold_font_size", size)


static func set_text(label: RichTextLabel, text: String, element: CardData.Element = CardData.Element.NEUTRAL,
		centered: bool = false, keep_names: bool = false) -> void:
	var code := bbcode(text, element, label.get_theme_font_size("normal_font_size"), keep_names)
	label.text = "[center]%s[/center]" % code if centered else code


## `keep_names` leaves a leading "Skill name:" of a line as it is, in bold.
static func bbcode(text: String, element: CardData.Element = CardData.Element.NEUTRAL, size: int = 16,
		keep_names: bool = false) -> String:
	var lines: PackedStringArray = []
	for line in text.split("\n"):
		# A list of names ("Fire Bolt + Water Orb") has nothing to mark up.
		if keep_names and line.contains(" + ") and not line.contains(".") and not line.contains(":"):
			lines.append(_escape(line))
			continue
		var head := ""
		if keep_names:
			var colon := line.find(": ")
			if colon > 0 and colon < 40:
				var name := line.substr(0, colon)
				var digits := name.find(" (")
				if digits >= 0:
					name = name.substr(0, digits)
				if not name.contains(".") and not RegEx.create_from_string("\\d").search(name):
					head = "[b]%s[/b]" % _escape(name)
					line = line.substr(name.length())
		lines.append(head + _markup(line, element, size))
	return "\n".join(lines)


## A color lifted until it reads on the dark panels (4.5:1 on DEEP_TEAL).
static func readable(color: Color) -> Color:
	var out := Color.from_hsv(color.h, color.s, 1.0)
	while contrast(out, UiKit.DEEP_TEAL) < 4.5 and out.s > 0.0:
		out = Color.from_hsv(out.h, maxf(out.s - 0.05, 0.0), 1.0)
	return out


static func contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance() + 0.05
	var y := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(x, y) / minf(x, y)


static func element_icon(element: CardData.Element, size: int) -> String:
	var side := roundi(size * 1.1)
	return "[img=%dx%d]%s[/img]" % [side, side, ICON % CardData.element_name(element).to_lower()]


static func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


static func _paint(text: String, color: Color, bold: bool = false) -> String:
	var out := "[color=#%s]%s[/color]" % [color.to_html(false), _escape(text)]
	return "[b]%s[/b]" % out if bold else out


static func _element_of(word: String) -> CardData.Element:
	return CardData.Element[word.to_upper()]


static func _status_color(word: String) -> Color:
	var lower := word.to_lower()
	if lower == "strength":
		return ATTACK_TEXT
	for status: int in BattleUnit.STATUS_NAMES:
		if lower.begins_with(String(BattleUnit.STATUS_NAMES[status]).to_lower().left(4)):
			return readable(UnitToken.STATUS_COLORS[status])
	return UiKit.INK


static func _term_color(word: String) -> Color:
	match word:
		"Mult":
			return UiKit.GOLD
		"Crit":
			return CRIT_TEXT
		"Block":
			return BLOCK
		"Shield":
			return ShieldLook.COLOR
	return _status_color(word)


static func _pattern() -> RegEx:
	if _regex == null:
		var parts: PackedStringArray = [
			"(?<fx>\\([^()]*?(?:\\d x |% of )[^()]*?\\b(?:MAGIC|ATTACK|DEFENSE|HP)\\b[^()]*\\))",
			"\\b(?<stat>MAGIC|ATTACK)\\b",
			"(?<dn>\\+?\\d+) (?<de>(?i:%s))(?= damage\\b)" % ELEMENT_WORDS,
			"(?<hw>\\b(?i:heals?)) (?<hn>\\+?\\d+%?)",
			"(?<bn>\\+?\\d+%?) (?<bw>(?i:block))\\b",
			"(?<mn>\\+?\\d+%?) (?<mw>(?i:mana))\\b",
			"(?<sn>\\+?\\d+%?) (?<st>(?i:" + STATUS_WORDS + "))\\b",
			"(?<pn>\\+?\\d+)(?= damage\\b)",
			"(?<pc>[+\\-−]?\\d+(?:\\.\\d+)?(?:%|s\\b))",
			# The terms, capitalized, on their own.
			"\\b(?<sw>Mult|Strength|Crit|Block|Shield|Regen|Thorns|Burn(?:ing)?|Poison(?:ed)?|Weak|Shock(?:ed)?|Stun(?:ned)?|Rage|Slow(?:ed)?|Blind(?:ed)?)\\b",
			"\\b(?<el>Water|Earth|Fire|Dark|Lightning|Light)\\b|\\b(?<el2>%s)(?= damage)" % ELEMENT_WORDS,
			"\\b(?<kw>(?i:block|mana))\\b",
		]
		_regex = RegEx.create_from_string("|".join(parts))
	return _regex


static func _markup(line: String, element: CardData.Element, size: int) -> String:
	var out := ""
	var at := 0
	for found in _pattern().search_all(line):
		out += _escape(line.substr(at, found.get_start() - at))
		at = found.get_end()
		if found.get_start("fx") >= 0:
			out += "[font_size=%d]%s[/font_size]" % [roundi(size * FORMULA_SCALE), _stats(found.get_string("fx"))]
		elif found.get_start("stat") >= 0:
			out += _stats(found.get_string("stat"))
		elif found.get_start("dn") >= 0:
			var named := _element_of(found.get_string("de"))
			out += _paint(found.get_string("dn"), ELEMENT_TEXT[named], true) + element_icon(named, size)
		elif found.get_start("hn") >= 0:
			out += _escape(found.get_string("hw")) + " " + _paint(found.get_string("hn"), HEAL, true)
		elif found.get_start("bn") >= 0:
			out += _paint(found.get_string("bn"), BLOCK, true) + " " + _paint(found.get_string("bw"), BLOCK)
		elif found.get_start("mn") >= 0:
			out += _paint(found.get_string("mn"), MANA, true) + " " + _paint(found.get_string("mw"), MANA)
		elif found.get_start("sn") >= 0:
			var color := _status_color(found.get_string("st"))
			out += _paint(found.get_string("sn"), color, true) + " " + _paint(found.get_string("st"), color)
		elif found.get_start("pn") >= 0:
			out += _paint(found.get_string("pn"), ELEMENT_TEXT[element], true)
			if element != CardData.Element.NEUTRAL:
				out += element_icon(element, size)
		elif found.get_start("pc") >= 0:
			out += _paint(found.get_string("pc"), VALUE)
		elif found.get_start("sw") >= 0:
			out += _paint(found.get_string("sw"), _term_color(found.get_string("sw")))
		elif found.get_start("el") >= 0:
			out += element_icon(_element_of(found.get_string("el")), size)
		elif found.get_start("el2") >= 0:
			out += element_icon(_element_of(found.get_string("el2")), size)
		else:
			var word := found.get_string("kw")
			out += _paint(word, MANA if word.to_lower() == "mana" else BLOCK)
	return out + _escape(line.substr(at))


## A formula with its MAGIC and ATTACK in their own color.
static func _stats(text: String) -> String:
	return _escape(text).replace("MAGIC", _paint("MAGIC", MAGIC_TEXT)).replace("ATTACK", _paint("ATTACK", ATTACK_TEXT))
