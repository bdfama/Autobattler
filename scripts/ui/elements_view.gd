class_name ElementsView
extends Control
## The element hexagon, the combo of the two chosen elements and who is strong against whom,
## laid out on a 1280x720 stage. Used by the Elements tab and the ElementsHelp popup.

## Lightning is not in the game yet: only a dimmed entry here, no CardData element.
const LIGHTNING := -1
## Around the hexagon from the top left; opposites are three apart.
const RING: Array[int] = [CardData.Element.FIRE, CardData.Element.NATURE, CardData.Element.SHADOW,
	CardData.Element.WATER, LIGHTNING, CardData.Element.LIGHT]
const CENTER := Vector2(320, 370)
const RADIUS := Vector2(218, 200)
const NODE_SIDE := 124.0
const COMBO_BOX := Rect2(640, 88, 592, 292)
const LOWER_BOX := Rect2(640, 392, 592, 238)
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
	var hint := UiKit.label("Thick lines are opposites. Click two elements for their combo.", 17, UiKit.MUTED)
	hint.position = Vector2(40, 668)
	hint.size = Vector2(560, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	_refresh()


static func element_name(element: int) -> String:
	return "Lightning" if element == LIGHTNING else CardData.element_name(element)


static func _texture(element: int) -> Texture2D:
	return load(TeamScreen.DIR + "e_lightning.png" if element == LIGHTNING
		else RulesText.ICON % element_name(element).to_lower())


static func _color(element: int) -> Color:
	return Color("2a8f96") if element == LIGHTNING else UiKit.element_color(element).darkened(0.2)


static func _point(index: int) -> Vector2:
	var angle := deg_to_rad(-120.0 + index * 60.0)
	return CENTER + Vector2(cos(angle), sin(angle)) * RADIUS


## The reaction of two elements, or null (also for Lightning).
static func combo_of(a: int, b: int) -> SkillComboData:
	if a == LIGHTNING or b == LIGHTNING:
		return null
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
	diamond.name = "Element_%s" % element_name(element).to_lower()
	diamond.position = at - diamond.size / 2.0
	diamond.pressed.connect(select.bind(element))
	add_child(diamond)
	_nodes[element] = diamond
	var label := UiKit.title(element_name(element))
	label.add_theme_font_size_override("font_size", 30)
	label.size = Vector2(180, 34)
	label.position = at + Vector2(-90, -NODE_SIDE / 2.0 - 34 if at.y < 300 else NODE_SIDE / 2.0 - 2)
	add_child(label)
	if element == LIGHTNING:
		diamond.modulate = Color(0.6, 0.6, 0.6, 0.75)
		diamond.tooltip_text = "Lightning comes later."
		label.text = "Lightning · Soon"
		label.modulate = Color(1, 1, 1, 0.65)


func _draw_lines() -> void:
	for i in RING.size():
		for j in range(i + 1, RING.size()):
			var chosen := pair.has(RING[i]) and pair.has(RING[j])
			var opposite := j - i == 3
			var color := Color("fff0b0") if chosen else (UiKit.TRIM if opposite else Color("3d5257"))
			if not chosen and (RING[i] == LIGHTNING or RING[j] == LIGHTNING):
				color.a = 0.45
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
	icons.position = Vector2(40, 30)
	icons.add_theme_constant_override("separation", 10)
	for i in 2:
		if i > 0:
			icons.add_child(UiKit.heading("+", 26, UiKit.INK))
		var icon := TeamScreen.picture(_texture(pair[i]), Rect2(0, 0, 44, 44), false)
		icon.custom_minimum_size = Vector2(44, 44)
		icons.add_child(icon)
	_combo.add_child(icons)
	var combo := combo_of(pair[0], pair[1])
	var title := UiKit.title(combo.display_name if combo != null else "Coming with Lightning")
	title.name = "ComboName"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.position = Vector2(42, 82)
	title.size = Vector2(500, 46)
	_combo.add_child(title)
	var animated := combo != null and ResourceLoader.exists(FX % combo.id)
	var width := 330.0 if animated else 510.0
	var shown := ElementsHelp.in_fight(combo) if combo != null else null
	var words := shown.build_description(1) if shown != null else "This combo comes later, with Lightning."
	var text := RulesText.create(words.replace(". ", ".\n"), CardData.Element.NEUTRAL, width, 19)
	text.name = "ComboText"
	text.position = Vector2(42, 136)
	text.size.x = width
	text.tooltip_text = "Hit a marked enemy with the other element. Numbers for a level 1 hero, before bonuses and resists."
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	_combo.add_child(text)
	if animated:
		_add_animation(load(FX % combo.id))


## The combo's effect from the fight, looping.
func _add_animation(frames: SpriteFrames) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(COMBO_BOX.size.x - 118, 150)
	sprite.scale = Vector2.ONE * 2.0
	_combo.add_child(sprite)
	var anim := frames.get_animation_names()[0]
	sprite.animation_finished.connect(sprite.play.bind(anim))
	sprite.play(anim)


## Who hits whom harder, with the factors of the rules. On its own so another lower panel
## can take its place.
func _strength_panel() -> void:
	var rules := CardDB.rules
	var panel := Control.new()
	panel.name = "Strength"
	panel.position = LOWER_BOX.position
	panel.size = LOWER_BOX.size
	add_child(panel)
	panel.add_child(TeamScreen.frame("f_brass", LOWER_BOX.size, 20, 2))
	var heading := UiKit.title("Strong against")
	heading.add_theme_font_size_override("font_size", 30)
	heading.position = Vector2(0, 14)
	heading.size = Vector2(LOWER_BOX.size.x, 34)
	panel.add_child(heading)
	var fire := CardData.Element.FIRE
	var shadow := CardData.Element.SHADOW
	var strong := "x%s" % _number(rules.element_strong)
	var rows: Array = [
		[[fire, CardData.Element.NATURE, CardData.Element.WATER, fire], "",
			[["up", strong], ["down", "x" + _number(rules.element_weak)]],
			"Each one is strong against the next, and weak the other way round."],
		[[shadow], "all others", [["up", "x" + _number(rules.shadow_factor)], ["down", "x" + _number(rules.shadow_factor)]],
			"Shadow deals more damage to every other element, and takes more from them."],
		[[CardData.Element.LIGHT, shadow], "", [["up", strong]],
			"Light is strong against Shadow, and normal against the rest."],
	]
	for i in rows.size():
		var row := HBoxContainer.new()
		row.name = "Strong_%d" % i
		row.position = Vector2(34, 62 + i * 52)
		row.size = Vector2(LOWER_BOX.size.x - 68, 44)
		row.add_theme_constant_override("separation", 10)
		row.tooltip_text = rows[i][3]
		panel.add_child(row)
		var elements: Array = rows[i][0]
		for j in elements.size():
			if j > 0:
				row.add_child(_arrow())
			var back := PanelContainer.new()
			back.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var style := StyleBoxFlat.new()
			style.bg_color = _color(elements[j])
			style.border_color = UiKit.TRIM
			style.set_border_width_all(2)
			style.set_content_margin_all(5)
			back.add_theme_stylebox_override("panel", style)
			var icon := TeamScreen.picture(_texture(elements[j]), Rect2(0, 0, 32, 32), false)
			icon.custom_minimum_size = Vector2(32, 32)
			back.add_child(icon)
			row.add_child(back)
		if rows[i][1] != "":
			row.add_child(_arrow())
			var rest := UiKit.label(rows[i][1], 17, UiKit.INK)
			rest.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(rest)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)
		for factor: Array in rows[i][2]:
			row.add_child(UiKit.stat(factor[0], factor[1], 18, UiKit.BETTER if factor[0] == "up" else UiKit.WORSE))


func _arrow() -> Label:
	var label := UiKit.heading("▶", 17, UiKit.TRIM)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _number(value: float) -> String:
	return str(snappedf(value, 0.01))
