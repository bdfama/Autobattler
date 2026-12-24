class_name MultView
extends Control
## The Mult of a fight, left of the field: a big "x1.4", beside it the element played last (the
## next card must fit it) and the length of the combo, and under the number the trail of what was
## played, chain jumps of charms with a small diamond. It pops when it rises; a charm's gain floats
## at its seat (CharmBar), not here. Hover: what built it and what each element does next.

const SIZE := Vector2(150, 94)
const RULE := "Chain: same element +%s, opposite +%s, after a Bridge +%s.\nBridge: fits everything.\nDetonate: double Mult, then start over.\nA wrong element breaks the combo."
const FONT_MIN := 58
const FONT_MAX := 76
## Value at which the number has its full size.
const FULL_SIZE_AT := 5.0
## [value, color]; in between the colors blend.
const HEAT := [[1.0, Color("f5eedd")], [1.6, Color("ffd23f")], [2.6, Color("ff9a3c")], [4.0, Color("ff5340")]]
const ELEMENTS: Array[int] = [CardData.Element.FIRE, CardData.Element.WATER, CardData.Element.EARTH,
	CardData.Element.LIGHTNING, CardData.Element.LIGHT, CardData.Element.DARK]
const FLOAT_SECONDS := 1.1
const BREAK_COLOR := Color("ff5340")
const TRAIL_LENGTH := 6
## Trail type of a jump a charm made (no card).
const JUMP := -1
const LAST_SIDE := 64.0

var value: float = 1.0
## The element whose cards add no Mult (a boss sealed it); NEUTRAL = none.
var sealed: int = CardData.Element.NEUTRAL
var _seal: Control

## Played since the combo started, oldest first: [element, CardData.ComboType or JUMP].
var trail: Array = []

var _number := Label.new()
var _combo := Label.new()
var _power := Label.new()
var _last := Control.new()
var _last_icon: TextureRect
var _last_bridge: TextureRect
var _last_element: int = CardData.Element.NEUTRAL
var _trail_row := HBoxContainer.new()
var _streak: int = 0
var _tween: Tween


func _init() -> void:
	name = "Mult"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_number.name = "Value"
	_number.size = Vector2(0, 66)
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number.add_theme_font_override("font", UiKit.title_font())
	_number.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_number.add_theme_constant_override("outline_size", 10)
	add_child(_number)
	_combo = _outlined(24, UiKit.TRIM_LIGHT)
	_combo.name = "Combo"
	add_child(_combo)
	_power = _outlined(20, UiKit.COIN_COLOR)
	_power.name = "Power"
	_power.position = Vector2(0, -26)
	_power.tooltip_text = "Power multiplies all damage of your team. Every won fight adds to it: elites more, bosses most."
	_power.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_power)
	_build_last()
	_trail_row.name = "Trail"
	_trail_row.position = Vector2(0, 70)
	_trail_row.add_theme_constant_override("separation", 1)
	_trail_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_trail_row)
	set_value(1.0)
	tooltip_text = rule_text()


static func _outlined(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", UiKit.title_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Adds a played card to the trail; a break starts it over, a Detonate empties it.
func push_trail(element: int, type: int, breaks: bool) -> void:
	if breaks or type == CardData.ComboType.DETONATE:
		trail.clear()
	if type != CardData.ComboType.DETONATE:
		trail.append([element, type])
	_show_trail()


## A `charm` event of the fight: a jump of the chain joins the trail.
func on_charm(event: Dictionary) -> void:
	if not event["worked"] or event["element"] == CardData.Element.NEUTRAL:
		return
	trail.append([event["element"], JUMP])
	_show_trail()


func _show_trail() -> void:
	if trail.size() > TRAIL_LENGTH:
		trail.pop_front()
	for child in _trail_row.get_children():
		_trail_row.remove_child(child)
		child.queue_free()
	for entry: Array in trail:
		var icon: TextureRect
		if entry[1] == CardData.ComboType.BRIDGE or entry[0] == CardData.Element.NEUTRAL:
			icon = CardFace.combo_icon(entry[1] as CardData.ComboType, 22)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			icon = element_icon(entry[0], 22)
		if entry[1] == JUMP:
			icon.add_child(_jump_mark())
		_trail_row.add_child(icon)


## A small gold diamond in the corner of a trail icon.
static func _jump_mark() -> Control:
	var mark := Control.new()
	mark.name = "Jump"
	mark.position = Vector2(12, 12)
	mark.size = Vector2(12, 12)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func() -> void:
		for part: Array in [[6.0, UiKit.OUTLINE], [4.0, UiKit.GOLD]]:
			var r: float = part[0]
			mark.draw_colored_polygon(PackedVector2Array([Vector2(6, 6 - r), Vector2(6 + r, 6),
				Vector2(6, 6 + r), Vector2(6 - r, 6)]), part[1]))
	return mark


## The round socket beside the number. It stays empty until an element is played.
func _build_last() -> void:
	_last.name = "Last"
	_last.size = Vector2(LAST_SIDE, LAST_SIDE)
	_last.pivot_offset = _last.size / 2.0
	_last.mouse_filter = Control.MOUSE_FILTER_PASS
	_last.draw.connect(func() -> void:
		var middle := _last.size / 2.0
		var empty := _last_element == CardData.Element.NEUTRAL
		var color := UiKit.DISABLED_TRIM if empty else UiKit.element_color(_last_element as CardData.Element)
		_last.draw_circle(middle, LAST_SIDE / 2.0, UiKit.OUTLINE)
		_last.draw_circle(middle, LAST_SIDE / 2.0 - 2.0, color)
		_last.draw_circle(middle, LAST_SIDE / 2.0 - 5.0, Color("0c1418")))
	add_child(_last)
	_last_icon = element_icon(CardData.Element.FIRE, 52)
	_last_icon.name = "LastIcon"
	_last_icon.position = Vector2(6, 6)
	_last_icon.size = Vector2(52, 52)
	_last.add_child(_last_icon)
	_last_bridge = CardFace.combo_icon(CardData.ComboType.BRIDGE, 28)
	_last_bridge.name = "LastBridge"
	_last_bridge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_last_bridge.position = Vector2(40, 38)
	_last_bridge.size = Vector2(28, 28)
	_last.add_child(_last_bridge)
	show_last(CardData.Element.NEUTRAL, false)


## The element the next card must fit; with the Bridge icon on it, everything fits.
func show_last(element: int, bridged: bool) -> void:
	var changed := element != _last_element
	_last_element = element
	var empty := element == CardData.Element.NEUTRAL
	_last_icon.visible = not empty
	_last_bridge.visible = bridged and not empty
	if empty:
		_last.tooltip_text = "No element yet: every card fits."
	else:
		var title := CardData.element_name(element as CardData.Element)
		_last_icon.texture = element_icon(element, 52).texture
		_last.tooltip_text = "Last element: %s\n%s" % [title, "After a Bridge every element fits." if bridged else "The next card must fit it."]
	_last.queue_redraw()
	if changed and not empty and is_inside_tree():
		_last.scale = Vector2.ONE * 1.35
		_last.create_tween().tween_property(_last, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_value(p_value: float) -> void:
	value = p_value
	_number.text = text_of(value)
	_number.add_theme_font_size_override("font_size", font_size_for(value))
	_number.size = Vector2(_number.get_minimum_size().x, 66)
	_number.pivot_offset = Vector2(0, 33)
	_last.position = Vector2(_number.size.x + 8, 1)
	_combo.position = Vector2(_number.size.x + LAST_SIDE + 16, 20)
	_number.add_theme_color_override("font_color", heat_color(value))


## A `mult` event of the fight.
func on_event(event: Dictionary, mult: TeamMult) -> void:
	set_value(event["value"])
	refresh(mult)
	if event["id"] == &"start":
		return
	if event["id"] == TeamMult.BREAK:
		_show_break(event["gain"])
		return
	if event["id"] == TeamMult.DETONATE:
		_show_break(event["gain"], "Detonated")
		return
	if event["id"] == &"bridge":
		_float_text("Bridge: any element fits", Color("ffe38a"), event["id"])
		return
	if float(event["gain"]) <= 0.0:
		_float_text("Combo saved", UiKit.INK, event["id"])
		return
	if _tween != null:
		_tween.kill()
	_number.position = Vector2.ZERO
	_number.scale = Vector2.ONE * 1.45
	_tween = create_tween()
	_tween.tween_property(_number, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if int(event["index"]) < 0: # A charm's gain floats at its seat.
		_float_text(gain_text(event["gain"]), Color("ffe38a"), event["id"], mult.last_element)
	Sfx.play_chain(1 + mini(mult.streak, 5))


## Shows the combo length and, in the tooltip, the breakdown and what each element does next.
func refresh(mult: TeamMult) -> void:
	tooltip_text = "%s\n%s\n%s" % [breakdown(mult.value(), mult.rows()), "\n".join(next_lines(mult)), rule_text()]
	_streak = mult.streak
	show_last(mult.last_element, mult.bridged)
	_combo.text = "Combo %d" % _streak if _streak > 1 else ""


## One line per element: "Next Fire: +0.2", with "(breaks)" when it does not fit.
static func next_lines(mult: TeamMult) -> PackedStringArray:
	var lines: PackedStringArray = []
	for element: int in ELEMENTS:
		var fits := mult.fits(element)
		var gain := mult.preview(element, 1, CardData.ComboType.CHAIN) - mult.value()
		# A wrong element that costs nothing: at x1, or a guard of a charm stops the break.
		var saved := not fits and absf(gain) <= 0.0001 and mult.value() > 1.0
		var text := gain_text(gain) if absf(gain) > 0.0001 else "+0" if fits or saved else "x1.0"
		var note := "" if fits or saved else " (breaks)"
		if element == mult.sealed_element:
			text = "+0" if fits or saved else text
			note += " (sealed)"
		lines.append("Next %s: %s%s" % [CardData.element_name(element as CardData.Element), text, note])
	return lines


## A sealed element, greyed with a padlock, under the trail.
func show_sealed(element: int) -> void:
	if element == sealed:
		return
	sealed = element
	if _seal != null:
		remove_child(_seal)
		_seal.queue_free()
		_seal = null
	if element == CardData.Element.NEUTRAL:
		return
	_seal = HBoxContainer.new()
	_seal.name = "Sealed"
	_seal.position = Vector2(0, 98)
	_seal.mouse_filter = Control.MOUSE_FILTER_PASS
	_seal.tooltip_text = "%s is sealed: its cards add no Mult." % CardData.element_name(element as CardData.Element)
	_seal.add_theme_constant_override("separation", 6)
	var icon := element_icon(element, 34)
	icon.modulate = Color(0.55, 0.55, 0.6)
	_seal.add_child(icon)
	var lock := Control.new()
	lock.name = "Lock"
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.position = Vector2(12, 4)
	lock.draw.connect(func() -> void: BossQueenExtra._draw_lock(lock, Vector2(10, 14), 20.0, 1.0))
	icon.add_child(lock)
	var label := UiKit.heading("Sealed", 16, BossQueenExtra.VIOLET.lightened(0.35))
	label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	label.add_theme_constant_override("outline_size", 6)
	_seal.add_child(label)
	add_child(_seal)


## The Power of the run (RunState.power), above the Mult.
func set_power(power: float) -> void:
	_power.text = "Power x%s" % number_of(power)


static func rule_text() -> String:
	var rules := CardDB.rules
	var factor := rules.mult_gain_factor(RunState.act)
	return RULE % [number_of(rules.mult_same * factor), number_of(rules.mult_opposite * factor), number_of(rules.mult_bridge * factor)]


static func fitting(mult: TeamMult) -> Array:
	return ELEMENTS.filter(func(element: int) -> bool: return mult.fits(element))


## "x1.4", "x2.35".
static func number_of(amount: float) -> String:
	var text := "%.2f" % amount
	return text.left(-1) if text.ends_with("0") else text


static func text_of(amount: float) -> String:
	return "x" + number_of(amount)


static func gain_text(amount: float) -> String:
	return ("+" if amount >= 0.0 else "-") + number_of(absf(amount))


static func heat_color(amount: float) -> Color:
	for i in range(1, HEAT.size()):
		if amount <= HEAT[i][0]:
			var share := inverse_lerp(HEAT[i - 1][0], HEAT[i][0], amount)
			return (HEAT[i - 1][1] as Color).lerp(HEAT[i][1], clampf(share, 0.0, 1.0))
	return HEAT.back()[1]


static func font_size_for(amount: float) -> int:
	return roundi(remap(clampf(amount, 1.0, FULL_SIZE_AT), 1.0, FULL_SIZE_AT, FONT_MIN, FONT_MAX))


## The rows of TeamMult as lines: "Combo +0.4", "Alloy Charm x1.5".
static func breakdown(total: float, rows: Array) -> String:
	var lines: PackedStringArray = ["Mult %s" % text_of(total)]
	for row: Dictionary in rows:
		var id: StringName = row["id"]
		var charm: CharmData = CardDB.library.charms.get(id)
		var title: String = "Combo" if id == &"cards" else (charm.display_name if charm != null else String(id).capitalize())
		var count: int = row["count"]
		var amount: String = text_of(row["amount"]) if row["op"] == &"times" else gain_text(row["amount"])
		lines.append("%s %s%s" % [title, amount, " (%d times)" % count if count > 1 and id != &"cards" else ""])
	return "\n".join(lines)


static func element_icon(element: int, side: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load("res://art/cards/skill_icon_%s.png" % CardData.element_name(element as CardData.Element).to_lower())
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## The combo broke: the number shakes in red and what was lost floats away.
func _show_break(gain: float, word: String = "Broken") -> void:
	if _tween != null:
		_tween.kill()
	_number.scale = Vector2.ONE
	_number.add_theme_color_override("font_color", BREAK_COLOR)
	var home := Vector2.ZERO
	_tween = create_tween()
	for x: float in [9.0, -9.0, 6.0, -6.0]:
		_tween.tween_property(_number, "position", home + Vector2(x, 0), 0.05)
	_tween.tween_property(_number, "position", home, 0.05)
	_tween.tween_interval(0.35)
	_tween.tween_callback(func() -> void: _number.add_theme_color_override("font_color", heat_color(value)))
	_float_text("%s %s" % [word, gain_text(gain)], BREAK_COLOR)


## A text with the charm or the element of the card that did it, rising beside the number.
func _float_text(text: String, color: Color, id: StringName = &"", element: int = CardData.Element.NEUTRAL) -> void:
	var row := HBoxContainer.new()
	row.name = "Gain"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	var charm: CharmData = CardDB.library.charms.get(id)
	if charm != null:
		var icon := TextureRect.new()
		icon.texture = charm.art
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(24, 24)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	elif element != CardData.Element.NEUTRAL:
		row.add_child(element_icon(element, 22))
	var label := UiKit.heading(text, 22, color)
	label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var width := _number.get_theme_font("font").get_string_size(_number.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size_for(value)).x
	# Several at once (card and charms): each in its own line, one after the other.
	var waiting := 0
	for child in get_children():
		if child is HBoxContainer and not child.is_queued_for_deletion():
			waiting += 1
	# Right of the last element, under the combo length.
	row.position = Vector2(width + LAST_SIDE + 18.0, 66 + 28 * (waiting % 4))
	row.modulate.a = 0.0
	add_child(row, true) # Readable names: "Gain", "Gain2".
	var tween := row.create_tween()
	tween.tween_interval(0.14 * waiting)
	tween.tween_callback(func() -> void: row.modulate.a = 1.0)
	tween.tween_property(row, "position:y", row.position.y - 30.0, FLOAT_SECONDS)
	tween.parallel().tween_property(row, "modulate:a", 0.0, FLOAT_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(row.queue_free)

