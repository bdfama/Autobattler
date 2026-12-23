class_name ElementsView
extends Control
## The element hexagon, the combo of the two chosen elements, who is strong against whom and
## how the card order builds the Mult, laid out on a 1280x720 stage. Used by the Elements tab and the ElementsHelp popup.

## Around the hexagon from the top left; opposites are three apart.
const RING: Array[int] = [CardData.Element.FIRE, CardData.Element.EARTH, CardData.Element.DARK,
	CardData.Element.WATER, CardData.Element.LIGHTNING, CardData.Element.LIGHT]
const CENTER := Vector2(320, 370)
const RADIUS := Vector2(218, 200)
const NODE_SIDE := 124.0
const COMBO_BOX := Rect2(640, 84, 592, 226)
const STRENGTH_BOX := Rect2(640, 316, 592, 142)
const ORDER_BOX := Rect2(640, 464, 592, 172)
## The example of the card order: [element, type].
const ORDER_EXAMPLE: Array[Array] = [
	[CardData.Element.FIRE, CardData.ComboType.CHAIN], [CardData.Element.FIRE, CardData.ComboType.CHAIN],
	[CardData.Element.WATER, CardData.ComboType.CHAIN], [CardData.Element.LIGHT, CardData.ComboType.BRIDGE],
	[CardData.Element.EARTH, CardData.ComboType.CHAIN], [CardData.Element.LIGHTNING, CardData.ComboType.CHAIN],
	[CardData.Element.DARK, CardData.ComboType.DETONATE],
]
const FX := "res://art/fx/%s.tres"

## The two chosen elements, the older one first.
var pair: Array[int] = [CardData.Element.FIRE, CardData.Element.WATER]
var _nodes: Dictionary = {}
var _lines: Control
var _combo: Control


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines = Control.new()
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.draw.connect(_draw_lines)
	add_child(_lines)
	for i in RING.size():
		_add_element(RING[i], _point(i))
	_combo = Control.new()
	_combo.name = "Combo"
	_combo.position = COMBO_BOX.position
	_combo.size = COMBO_BOX.size
	add_child(_combo)
	_strength_panel()
	_order_panel()
	var hint := UiKit.label("Thick lines are opposites. Click two elements for their combo.", 17, UiKit.MUTED)
	hint.position = Vector2(40, 668)
	hint.size = Vector2(560, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	_refresh()


static func _texture(element: int) -> Texture2D:
	return load(RulesText.ICON % CardData.element_name(element).to_lower())


static func _color(element: int) -> Color:
	return UiKit.element_color(element).darkened(0.2)


static func _point(index: int) -> Vector2:
	var angle := deg_to_rad(-120.0 + index * 60.0)
	return CENTER + Vector2(cos(angle), sin(angle)) * RADIUS


## The reaction of two elements, or null for the same element.
static func combo_of(a: int, b: int) -> SkillComboData:
	for combo: SkillComboData in BattleSim.combos:
		if combo.matches(a, b):
			return combo
	return null


func select(element: int) -> void:
	if element == pair[1]:
		return
	pair = [pair[1], element]
	_refresh()


func _add_element(element: int, at: Vector2) -> void:
	var diamond := Diamond.new().setup(NODE_SIDE, _texture(element), 54.0, _color(element))
	diamond.name = "Element_%s" % CardData.element_name(element).to_lower()
	diamond.position = at - diamond.size / 2.0
	diamond.pressed.connect(select.bind(element))
	add_child(diamond)
	_nodes[element] = diamond
	var label := UiKit.title(CardData.element_name(element))
	label.add_theme_font_size_override("font_size", 30)
	label.size = Vector2(180, 34)
	label.position = at + Vector2(-90, -NODE_SIDE / 2.0 - 34 if at.y < 300 else NODE_SIDE / 2.0 - 2)
	add_child(label)


func _draw_lines() -> void:
	for i in RING.size():
		for j in range(i + 1, RING.size()):
			var chosen := pair.has(RING[i]) and pair.has(RING[j])
			var opposite := j - i == 3
			var color := Color("fff0b0") if chosen else (UiKit.TRIM if opposite else Color("3d5257"))
			_lines.draw_line(_point(i), _point(j), color, 9.0 if chosen else (6.0 if opposite else 2.0))


func _refresh() -> void:
	_lines.queue_redraw()
	for element: int in _nodes:
		(_nodes[element] as Diamond).selected = pair.has(element)
	for child in _combo.get_children():
		_combo.remove_child(child)
		child.queue_free()
	_combo.add_child(TeamScreen.frame("F_hot", COMBO_BOX.size, 30, 2))
	var icons := HBoxContainer.new()
	icons.position = Vector2(40, 22)
	icons.add_theme_constant_override("separation", 10)
	for i in 2:
		if i > 0:
			icons.add_child(UiKit.heading("+", 26, UiKit.INK))
		var icon := TeamScreen.picture(_texture(pair[i]), Rect2(0, 0, 44, 44), false)
		icon.custom_minimum_size = Vector2(44, 44)
		icons.add_child(icon)
	_combo.add_child(icons)
	var combo := combo_of(pair[0], pair[1])
	var title := UiKit.title(combo.display_name)
	title.name = "ComboName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(170, 20)
	title.size = Vector2(380, 46)
	_combo.add_child(title)
	var animated := ResourceLoader.exists(FX % combo.id)
	var width := 330.0 if animated else 510.0
	var shown := ElementsHelp.in_fight(combo)
	var words := shown.build_description(1)
	var text := RulesText.create(words.replace(". ", ".\n"), CardData.Element.NEUTRAL, width, 19)
	text.name = "ComboText"
	text.position = Vector2(42, 72)
	text.size.x = width
	text.tooltip_text = "Hit a marked enemy with the other element. Numbers for a level 1 hero, before bonuses and resists."
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	_combo.add_child(text)
	for bridge: SkillComboData in BattleSim.bridges:
		if bridge.matches(pair[0], pair[1]):
			var extra := RulesText.create("Over a Bridge, %s: %s" % [bridge.display_name, bridge.build_description(1)],
				CardData.Element.NEUTRAL, COMBO_BOX.size.x - 84, 15)
			extra.name = "BridgeText"
			extra.position = Vector2(42, 156)
			extra.size.x = COMBO_BOX.size.x - 84
			_combo.add_child(extra)
	if animated:
		_add_animation(load(FX % combo.id))


## The combo's effect from the fight, looping.
func _add_animation(frames: SpriteFrames) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(COMBO_BOX.size.x - 118, 116)
	sprite.scale = Vector2.ONE * 2.0
	_combo.add_child(sprite)
	var anim := frames.get_animation_names()[0]
	sprite.animation_finished.connect(sprite.play.bind(anim))
	sprite.play(anim)


## A framed box with a heading.
func _box(node_name: String, area: Rect2, title_text: String) -> Control:
	var panel := Control.new()
	panel.name = node_name
	panel.position = area.position
	panel.size = area.size
	add_child(panel)
	panel.add_child(TeamScreen.frame("f_brass", area.size, 20, 2))
	var heading := UiKit.title(title_text)
	heading.add_theme_font_size_override("font_size", 28)
	heading.position = Vector2(0, 10)
	heading.size = Vector2(area.size.x, 32)
	panel.add_child(heading)
	return panel


## Who hits whom harder, with the factors of the rules.
func _strength_panel() -> void:
	var rules := CardDB.rules
	var panel := _box("Strength", STRENGTH_BOX, "Strong against")
	var fire := CardData.Element.FIRE
	var dark := CardData.Element.DARK
	var strong := "x%s" % _number(rules.element_strong)
	# Per line its parts: elements, words after them, factors, tooltip.
	var lines: Array = [
		[[[fire, CardData.Element.EARTH, CardData.Element.LIGHTNING, CardData.Element.WATER, fire], "",
			[["up", strong], ["down", "x" + _number(rules.element_weak)]],
			"Each one is strong against the next, and weak the other way round."]],
		[[[CardData.Element.LIGHT, dark, CardData.Element.LIGHT], "", [["up", strong]],
			"Light and Dark are strong against each other."]],
	]
	for i in lines.size():
		var line := HBoxContainer.new()
		line.position = Vector2(30, 46 + i * 42)
		line.size = Vector2(STRENGTH_BOX.size.x - 60, 36)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 34)
		panel.add_child(line)
		for part: Array in lines[i]:
			line.add_child(_strong_part(part))


func _strong_part(part: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Strong"
	row.add_theme_constant_override("separation", 8)
	row.tooltip_text = part[3]
	var elements: Array = part[0]
	for i in elements.size():
		if i > 0:
			row.add_child(_arrow())
		row.add_child(_chip(elements[i], 26, UiKit.TRIM))
	if part[1] != "":
		row.add_child(_arrow())
		var rest := UiKit.label(part[1], 17, UiKit.INK)
		rest.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(rest)
	for factor: Array in part[2]:
		row.add_child(UiKit.stat(factor[0], factor[1], 17, UiKit.BETTER if factor[0] == "up" else UiKit.WORSE))
	return row


## An example of the card order, with the gains the fight itself would give.
func _order_panel() -> void:
	var panel := _box("Order", ORDER_BOX, "Card order builds your Mult")
	var rules := CardDB.rules
	panel.tooltip_text = ("All your damage is multiplied by the Mult.\nChain: same element +%s, opposite element +%s, a new element after a Bridge +%s.\n"
		+ "Bridge: always fits and keeps the Mult. Two elements it links have an extra effect of their own.\n"
		+ "Detonate: hits with x%s of the Mult, then the combo starts over.\n"
		+ "A wrong element breaks the combo: the Mult you built is gone, but the combo of the two elements goes off once.") \
		% [_number(rules.mult_same), _number(rules.mult_opposite), _number(rules.mult_bridge), _number(rules.detonate_factor)]
	var row := HBoxContainer.new()
	row.name = "Example"
	row.position = Vector2(20, 46)
	row.size = Vector2(ORDER_BOX.size.x - 40, 66)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var mult := TeamMult.new(rules, func(_kind: String, _data: Dictionary) -> void: pass)
	for i in ORDER_EXAMPLE.size():
		if i > 0:
			var arrow := _arrow()
			arrow.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			arrow.custom_minimum_size.y = 40
			row.add_child(arrow)
		var before := mult.value()
		var element: int = ORDER_EXAMPLE[i][0]
		var type: CardData.ComboType = ORDER_EXAMPLE[i][1]
		mult.count_card(element, 1, type)
		var gain := mult.value() - before
		var shown := "+" + _number(gain)
		if type != CardData.ComboType.CHAIN:
			shown = "Bridge" if type == CardData.ComboType.BRIDGE else "x%s!" % _number(mult.hit_value())
		var step := VBoxContainer.new()
		step.custom_minimum_size.x = 48
		step.add_theme_constant_override("separation", 1)
		step.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chip := _chip(element, 30, UiKit.GOLD)
		chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		step.add_child(chip)
		var value := UiKit.heading(shown, 17, UiKit.BETTER if type == CardData.ComboType.CHAIN else UiKit.GOLD)
		value.name = "Gain_%d" % i
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		step.add_child(value)
		row.add_child(step)
	var words := UiKit.label("A Chain needs the same or the opposite element. After a Bridge anything\nfits. A Detonate hits with double the Mult and ends the combo.", 15, UiKit.MUTED)
	words.position = Vector2(20, 109)
	words.size = Vector2(ORDER_BOX.size.x - 40, 40)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(words)


## An element's icon on its own color.
func _chip(element: int, side: float, rim: Color) -> PanelContainer:
	var back := PanelContainer.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = _color(element)
	style.border_color = rim
	style.set_border_width_all(2)
	style.set_content_margin_all(4)
	back.add_theme_stylebox_override("panel", style)
	var icon := TeamScreen.picture(_texture(element), Rect2(0, 0, side, side), false)
	icon.custom_minimum_size = Vector2(side, side)
	back.add_child(icon)
	return back


func _arrow() -> Label:
	var label := UiKit.heading("▶", 17, UiKit.TRIM)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _number(value: float) -> String:
	return str(snappedf(value, 0.01))
