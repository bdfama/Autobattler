class_name MultView
extends Control
## The Mult of a fight as a big "x1.4" near the top of the field, with the order under it (the
## element played last, an arrow, the elements that fit now) and the length of the combo. It pops
## when it rises, with a floating "+0.2" and its cause. Hover: what built it.

const SIZE := Vector2(180, 108)
const RULE := "Chain: same element +%s, opposite +%s, after a Bridge +%s.\nBridge: fits everything.\nDetonate: double Mult, then start over.\nA wrong element breaks the combo."
const FONT_MIN := 44
const FONT_MAX := 70
## Value at which the number has its full size.
const FULL_SIZE_AT := 5.0
## [value, color]; in between the colors blend.
const HEAT := [[1.0, Color("f5eedd")], [1.6, Color("ffd23f")], [2.6, Color("ff9a3c")], [4.0, Color("ff5340")]]
const ELEMENTS: Array[int] = [CardData.Element.FIRE, CardData.Element.WATER, CardData.Element.EARTH,
	CardData.Element.LIGHTNING, CardData.Element.LIGHT, CardData.Element.DARK]
const FLOAT_SECONDS := 1.1
const BREAK_COLOR := Color("ff5340")

var value: float = 1.0

var _number := Label.new()
var _order := HBoxContainer.new()
var _plate := PanelContainer.new()
var _streak: int = 0
var _show_streak: bool = false
var _tween: Tween


func _init() -> void:
	name = "Mult"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_number.name = "Value"
	_number.size = Vector2(SIZE.x, 66)
	_number.pivot_offset = _number.size / 2.0
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number.add_theme_font_override("font", UiKit.title_font())
	_number.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_number.add_theme_constant_override("outline_size", 10)
	add_child(_number)
	_plate.name = "Order"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiKit.INSET, 0.9)
	style.set_corner_radius_all(6)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	_plate.add_theme_stylebox_override("panel", style)
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order.add_theme_constant_override("separation", 2)
	_order.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(_order)
	_plate.visible = false
	add_child(_plate)
	set_value(1.0)
	tooltip_text = rule_text()


func set_value(p_value: float) -> void:
	value = p_value
	_number.text = text_of(value)
	_number.add_theme_font_size_override("font_size", font_size_for(value))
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
	_float_text(gain_text(event["gain"]), Color("ffe38a"), event["id"], mult.last_element)
	Sfx.play_chain(1 + mini(mult.streak, 5))


## Shows the order as it stands now, and the breakdown in the tooltip.
func refresh(mult: TeamMult) -> void:
	tooltip_text = "%s\n%s" % [breakdown(mult.value(), mult.rows()), rule_text()]
	_streak = mult.streak
	_show_streak = true
	queue_redraw()
	var state := [mult.last_element, fitting(mult)]
	if _plate.visible and _order.get_meta(&"state", []) == state:
		return
	_order.set_meta(&"state", state)
	for child in _order.get_children():
		_order.remove_child(child)
		child.queue_free()
	if mult.last_element != CardData.Element.NEUTRAL:
		var last := element_icon(mult.last_element, 28)
		last.name = "Last"
		_order.add_child(last)
	var arrow := UiKit.heading("→", 17, UiKit.INK)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order.add_child(arrow)
	for element: int in state[1]:
		var icon := element_icon(element, 24)
		icon.name = "Fits_%s" % CardData.element_name(element as CardData.Element)
		_order.add_child(icon)
	_plate.visible = true
	_plate.reset_size()
	_plate.position = Vector2(roundf((SIZE.x - _plate.get_combined_minimum_size().x) / 2.0), 66)


static func rule_text() -> String:
	return RULE % [number_of(CardDB.rules.mult_same), number_of(CardDB.rules.mult_opposite), number_of(CardDB.rules.mult_bridge)]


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
		var amount: float = row["amount"]
		match row["op"]:
			CharmData.Op.ADD:
				if count > 0 and amount > 0.0:
					lines.append("%s %s%s" % [title, gain_text(amount * count), " (%d times)" % count if count > 1 else ""])
				elif id != &"cards":
					lines.append("%s: nothing yet" % title)
			CharmData.Op.TIMES:
				lines.append("%s %s" % [title, text_of(amount) if count > 0 else "(not active)"])
			CharmData.Op.KEEP:
				if charm != null and charm.rule == &"forgive":
					lines.append("%s: %d wrong left" % [title, count])
				elif charm != null:
					lines.append("%s: %s" % [title, charm.build_description()])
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


## The chip on a card that changes the Mult: gold "+0.3", or red "-1.2" when it breaks the
## combo; gone when `gain` is 0.
## `note` goes under the number: what else the card sets off.
static func set_chip(parent: Control, gain: float, at: Vector2, note: String = "", detonates: bool = false) -> void:
	var chip := parent.get_node_or_null("MultChip") as PanelContainer
	if absf(gain) < 0.0001 and note == "":
		if chip != null:
			parent.remove_child(chip)
			chip.queue_free()
		return
	if chip == null:
		chip = PanelContainer.new()
		chip.name = "MultChip"
		var style := StyleBoxFlat.new()
		style.border_color = UiKit.OUTLINE
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = 5
		style.content_margin_right = 5
		chip.add_theme_stylebox_override("panel", style)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.z_index = 2
		var label := UiKit.heading("", 15, UiKit.OUTLINE)
		label.name = "Gain"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var column := VBoxContainer.new()
		column.name = "Column"
		column.add_theme_constant_override("separation", -4)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(label)
		var line := UiKit.small_label("", 13, UiKit.OUTLINE)
		line.name = "Note"
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(line)
		chip.add_child(column)
		parent.add_child(chip)
	chip.position = at
	(chip.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("ff9a5c") if detonates else (Color("ffd23f") if gain > -0.0001 else BREAK_COLOR)
	var number := chip.get_node("Column/Gain") as Label
	number.text = gain_text(gain)
	number.visible = absf(gain) >= 0.0001 and not detonates
	var small := chip.get_node("Column/Note") as Label
	small.text = note
	small.visible = note != ""
	chip.reset_size()


## What a card does besides its number, from BattleSim.outlook().
static func note_of(outlook: Dictionary, type: int) -> String:
	if type == CardData.ComboType.DETONATE:
		return "Hits with x%s" % number_of(outlook["mult"])
	if outlook["kind"] == &"break":
		return "Breaks chain:\n%s" % outlook["skill_name"]
	return outlook["skill_name"]


## The element of a hand card on its top left corner: the order depends on it. None when neutral.
static func set_element(parent: Control, element: int, at: Vector2) -> void:
	if element == CardData.Element.NEUTRAL or parent.has_node("OrderElement"):
		return
	var badge := PanelContainer.new()
	badge.name = "OrderElement"
	var style := StyleBoxFlat.new()
	style.bg_color = UiKit.OUTLINE
	style.border_color = UiKit.element_color(element as CardData.Element)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(4)
	badge.add_theme_stylebox_override("panel", style)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 2
	badge.position = at
	badge.add_child(element_icon(element, 22))
	parent.add_child(badge)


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
	row.position = Vector2((SIZE.x + width) / 2.0 + 8.0, 22 + 28 * (waiting % 4))
	row.modulate.a = 0.0
	add_child(row, true) # Readable names: "Gain", "Gain2".
	var tween := row.create_tween()
	tween.tween_interval(0.14 * waiting)
	tween.tween_callback(func() -> void: row.modulate.a = 1.0)
	tween.tween_property(row, "position:y", row.position.y - 30.0, FLOAT_SECONDS)
	tween.parallel().tween_property(row, "modulate:a", 0.0, FLOAT_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(row.queue_free)


func _draw() -> void:
	if not _show_streak or _streak < 2:
		return
	var font := UiKit.title_font()
	var at := Vector2(0, 118)
	draw_string_outline(font, at, "Combo %d" % _streak, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 20, 6, UiKit.OUTLINE)
	draw_string(font, at, "Combo %d" % _streak, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 20, Color("ffd23f"))
