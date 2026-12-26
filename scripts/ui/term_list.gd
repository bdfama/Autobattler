class_name TermList
extends RefCounted
## Explains the game words of Terms wherever a text is shown large or hovered, and lists all of
## them (pause menu). The meanings come from Terms.TEXT only.

const ICONS := {
	"Mult": "gem", "Strength": "up", "Crit": "crit", "Block": "block", "Shield": "block", "Regen": "heal",
	"Thorns": "status/thorns", "Burn": "status/fire", "Poison": "status/poison", "Weak": "status/weak",
	"Shock": "status/lightning", "Stun": "status/stun", "Silence": "status/silence",
	"Rage": "status/rage", "Slow": "status/slow", "Blind": "status/blind",
}
## Other forms of a term in a text. Mult only counts written with a capital.
const PATTERNS := {
	"Mult": "\\bMult\\b", "Burn": "(?i)\\bburn(?:s|ing)?\\b",
	"Poison": "(?i)\\bpoison(?:ed)?\\b", "Shock": "(?i)\\bshock(?:ed)?\\b", "Stun": "(?i)\\bstun(?:s|ned)?\\b", "Silence": "(?i)\\bsilenc(?:e|es|ed)\\b",
}
const STATUS_OF := {
	"Strength": BattleUnit.Status.STRENGTH, "Regen": BattleUnit.Status.REGEN, "Thorns": BattleUnit.Status.THORNS,
	"Silence": BattleUnit.Status.SILENCE, "Burn": BattleUnit.Status.BURN, "Poison": BattleUnit.Status.POISON, "Weak": BattleUnit.Status.WEAK,
	"Shock": BattleUnit.Status.SHOCK, "Stun": BattleUnit.Status.STUN, "Rage": BattleUnit.Status.RAGE,
	"Slow": BattleUnit.Status.SLOW, "Blind": BattleUnit.Status.BLIND,
}


## The terms that occur in `text`, in the order of Terms.TEXT.
static func found(text: String) -> Array[String]:
	var result: Array[String] = []
	for term: String in Terms.TEXT:
		if RegEx.create_from_string(PATTERNS.get(term, "(?i)\\b%s\\b" % term)).search(text) != null:
			result.append(term)
	return result


## "Weak: Deals 35% less damage." per term in `text`, "" when there is none.
static func plain(text: String) -> String:
	return "\n".join(found(text).map(func(t: String) -> String: return "%s: %s" % [t, Terms.text_of(t)]))


## `text` followed by the meaning of its terms, for tooltips.
static func explained(text: String) -> String:
	var more := plain(text)
	return text if more == "" else "%s\n\n%s" % [text, more]


static func color(term: String) -> Color:
	if STATUS_OF.has(term):
		return RulesText.readable(UnitToken.STATUS_COLORS[STATUS_OF[term]])
	if term == "Shield":
		return ShieldLook.COLOR
	return RulesText.BLOCK if term == "Block" else UiKit.GOLD


## One row per term: icon, name, meaning.
static func box(terms: Array, width: float, size: int = 15) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = "Terms"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	for term: String in terms:
		var row := HBoxContainer.new()
		row.name = "Term_%s" % term
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		var icon := UiKit.icon(ICONS[term], 16)
		if term == "Shield":
			icon.modulate = ShieldLook.COLOR
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.scroll_active = false
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.custom_minimum_size.x = width - 22
		label.add_theme_color_override("default_color", UiKit.INK)
		RulesText.set_size(label, size)
		label.text = "[b][color=#%s]%s[/color][/b]  %s" % [color(term).to_html(false), term, Terms.text_of(term)]
		row.add_child(label)
		column.add_child(row)
	return column


## Adds the box to `parent`; returns its height, known at once because the width is set.
static func append(parent: Control, terms: Array, width: float, size: int = 15) -> float:
	var column := box(terms, width, size)
	parent.add_child(column)
	var height := 0.0
	for row in column.get_children():
		var label := row.get_child(1) as RichTextLabel
		label.size.x = width - 22
		height += maxf(label.get_content_height(), 16.0) + 2.0
	return height
