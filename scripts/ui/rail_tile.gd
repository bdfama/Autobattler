class_name RailTile
extends Control
## One charging skill, in the pixel frame (gold while it is in the hand or queued): the hero's
## portrait, element and combo type, and how many turns it needs.

signal pressed_down(at: Vector2)

const SIZE := Vector2(158, 64)
const PORTRAIT := 48.0
const BRASS := Color("7d5b2c")
const IN_HAND := Color("ffd23c")
const AIM_GLOW := Color("7dffc0")
const DIMMED := Color(0.55, 0.55, 0.6)

## The hero of the tile.
var unit: BattleUnit
var skill_name: String = ""
var info: Dictionary = {}
var charge: float = 0.0
var in_hand: bool = false
var walking: bool = false
## Played: it casts after End turn.
var queued: bool = false
## Turns a whole bar takes: the charge is shown in that many blocks.
var blocks: int = 1
var element: int = CardData.Element.NEUTRAL
## While something is aimed: 1 = a target (glows), -1 = not one (dim), 0 = nothing aimed.
var aim_state: int = 0
## Only a portrait: a hero without a skill to show, here as a target.
var plain: bool = false
var _glow := Panel.new()
var _hover := Panel.new()
var _portrait := TextureRect.new()
var _icons := HBoxContainer.new()
var _text := Label.new()
var _gold: bool = false


func _init() -> void:
	size = SIZE
	clip_contents = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_portrait.name = "Portrait"
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)
	_icons.add_theme_constant_override("separation", 1)
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icons)
	_text.name = "Time"
	_text.add_theme_font_override("font", UiKit.title_font())
	_text.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_text.add_theme_constant_override("outline_size", 6)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)
	for part: Array in [[_glow, "Glow", AIM_GLOW, 3, 9], [_hover, "Hover", HoverOutline.COLOR, 3, 0]]:
		var panel: Panel = part[0]
		panel.name = part[1]
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.border_color = part[2]
		style.set_border_width_all(part[3])
		style.set_expand_margin_all(3)
		style.shadow_color = Color(part[2], 0.55)
		style.shadow_size = part[4]
		panel.add_theme_stylebox_override("panel", style)
		panel.visible = false
		add_child(panel)


func fit(height: float, width: float = SIZE.x) -> void:
	if size.is_equal_approx(Vector2(width, height)) and _portrait.size.y > 0.0:
		return
	size = Vector2(width, height)
	var narrow := width < SIZE.x
	var side := minf(PORTRAIT, height - 16.0)
	_portrait.position = Vector2(9, roundf((height - side) / 2.0))
	_portrait.size = Vector2(side, side)
	var icon := _icon_side()
	var left := side + (13.0 if narrow else 18.0)
	_icons.position = Vector2(left, 6 if height < SIZE.y else 8)
	_icons.size = Vector2(width - left - 10.0, icon)
	for child: Control in _icons.get_children():
		if child is TextureRect:
			child.custom_minimum_size = Vector2(icon, icon)
	# On a narrow tile the words run under the portrait too.
	_text.position = Vector2(8.0 if narrow else left, 0)
	_text.size = Vector2(width - _text.position.x - 8.0, height - 6.0)
	_text_size()
	queue_redraw()


func _icon_side() -> float:
	return clampf(size.y - 34.0, 14.0, 17.0 if size.x < SIZE.x else 22.0)


func _text_size() -> void:
	var full := 20
	_text.add_theme_font_size_override("font_size", mini(full, maxi(14, int(size.y) - 12)))


func set_skill(p_name: String, portrait: Texture2D, p_element: int, type: int, p_info: Dictionary) -> void:
	skill_name = p_name
	info = p_info
	element = p_element
	_portrait.texture = portrait
	for child in _icons.get_children():
		_icons.remove_child(child)
		child.queue_free()
	plain = false
	var side := _icon_side()
	if element != CardData.Element.NEUTRAL:
		_icons.add_child(MultView.element_icon(element, int(side)))
	var space := Control.new() # The combo stands at the right.
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons.add_child(space)
	var icon := CardFace.combo_icon(type as CardData.ComboType, side)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons.add_child(icon)


## A hero without a skill row: portrait and element.
func set_plain(portrait: Texture2D, p_element: int, title: String = "") -> void:
	plain = true
	element = p_element
	charge = 1.0
	in_hand = false
	_portrait.texture = portrait
	_text.text = title.replace(" ", "\n")
	_text.add_theme_color_override("font_color", UiKit.INK)
	_text.add_theme_font_size_override("font_size", 14)
	_text.add_theme_constant_override("line_spacing", -4)
	for child in _icons.get_children():
		_icons.remove_child(child)
		child.queue_free()
	if element != CardData.Element.NEUTRAL:
		_icons.add_child(MultView.element_icon(element, int(_icon_side())))
	_set_gold(false)


## 1 = a target of what is aimed, -1 = not one, 0 = nothing aimed.
func set_aim(state: int) -> void:
	aim_state = state
	_glow.visible = state > 0
	modulate = DIMMED if state < 0 else Color.WHITE


## A click here would do something: bright rim and the pointing hand.
func set_hover(on: bool) -> void:
	_hover.visible = on
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW


func is_hovered() -> bool:
	return _hover.visible


func time_text() -> String:
	return _text.text


func set_state(p_charge: float, ready: bool, p_walking: bool, blocked: String, turns: int,
		p_blocks: int = 1, p_queued: bool = false) -> void:
	blocks = p_blocks
	queued = p_queued
	charge = 1.0 if ready or queued else clampf(p_charge, 0.0, 1.0)
	in_hand = ready
	walking = p_walking
	_icons.visible = not queued # The words need the room.
	if queued:
		_text.text = "After\nEnd turn"
	elif blocked != "":
		_text.text = blocked
	elif walking:
		_text.text = "Walks"
	elif ready:
		_text.text = "In hand"
	else:
		_text.text = "%d turn%s" % [turns, "" if turns == 1 else "s"] if turns > 0 else "Ready"
	_text.add_theme_color_override("font_color", UiKit.WORSE if blocked != "" else (IN_HAND if ready or queued else UiKit.INK))
	_text_size()
	var two_lines := queued or blocked.contains("\n")
	if two_lines: # Smaller.
		_text.add_theme_font_size_override("font_size", clampi(int(size.y) / 3, 11, 16))
	_text.add_theme_constant_override("line_spacing", -4 if two_lines else 0)
	_set_gold(ready or queued)


func _set_gold(gold: bool) -> void:
	_gold = gold
	queue_redraw()


func is_gold() -> bool:
	return _gold


func _draw() -> void:
	draw_style_box(UiKit.panel_style(UiKit.INSET, UiKit.TRIM, 2).picture("bar_gold" if _gold else "bar"),
		Rect2(Vector2.ZERO, size))
	var face := Rect2(_portrait.position, _portrait.size)
	draw_rect(face.grow(2), UiKit.element_color(element as CardData.Element) if element != CardData.Element.NEUTRAL else BRASS)
	draw_rect(face, UiKit.OUTLINE)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		accept_event()
		pressed_down.emit(click.global_position)
