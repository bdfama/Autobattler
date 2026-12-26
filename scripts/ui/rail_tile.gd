class_name RailTile
extends Control
## One charging skill: the hero's portrait, the skill picture turning from grey to color left to
## right, element and combo type, and how many turns it needs.

signal pressed_down(at: Vector2)

const SIZE := Vector2(124, 56)
const PORTRAIT := 52.0
const IN_HAND := Color("ffd23c")
const AIM_GLOW := Color("7dffc0")
const DIMMED := Color(0.42, 0.42, 0.46)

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
var _art := TextureRect.new()
var _shade := Control.new()
var _portrait := TextureRect.new()
var _icons := HBoxContainer.new()
var _text := Label.new()
var _frame := Panel.new()


func _init() -> void:
	size = SIZE
	clip_contents = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var back := ColorRect.new()
	back.color = Color("0c1418")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	for rect: TextureRect in [_art, _portrait]:
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)
	_art.name = "Picture"
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# The part still to charge is darkened by a cover, so no shader is needed for it.
	_shade.name = "Uncharged"
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.draw.connect(func() -> void:
		var left := roundf(size.x * (charge if not in_hand else 0.0))
		_shade.draw_rect(Rect2(left, 0, size.x - left, size.y), Color(0.05, 0.07, 0.09, 0.72))
		if not in_hand:
			for i in range(1, blocks):
				_shade.draw_rect(Rect2(roundf(size.x * i / blocks) - 1, 0, 3, size.y), UiKit.INK))
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	move_child(_shade, 2)
	_portrait.name = "Portrait"
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icons.add_theme_constant_override("separation", 1)
	_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icons)
	_text.name = "Time"
	_text.add_theme_font_override("font", UiKit.title_font())
	_text.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_text.add_theme_constant_override("outline_size", 6)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text)
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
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
	var side := minf(PORTRAIT, height - 4.0)
	if narrow:
		side = minf(side, floorf(width * 0.5))
	_portrait.position = Vector2(2, 2)
	_portrait.size = Vector2(side, side if not narrow else height - 4.0)
	_art.position = Vector2(side + 2, 2)
	_art.size = Vector2(width - side - 4, height - 4)
	var icon := _icon_side()
	_icons.position = Vector2(side + (2 if narrow else 5), 2)
	for child: Control in _icons.get_children():
		child.custom_minimum_size = Vector2(icon, icon)
	# On a narrow tile the words run under the portrait too.
	_text.position = Vector2(0 if narrow else side, 0)
	_text.size = Vector2(width - _text.position.x - 4, height)
	_text_size()


func _icon_side() -> float:
	return clampf(size.y - 30.0, 14.0, 17.0 if size.x < SIZE.x else 22.0)


func _text_size() -> void:
	var full := 19
	_text.add_theme_font_size_override("font_size", mini(full, maxi(14, int(size.y) - 12)))


func set_skill(p_name: String, picture: Texture2D, portrait: Texture2D, p_element: int, type: int, p_info: Dictionary) -> void:
	skill_name = p_name
	info = p_info
	element = p_element
	_art.texture = picture
	_portrait.texture = portrait
	for child in _icons.get_children():
		_icons.remove_child(child)
		child.queue_free()
	plain = false
	var side := _icon_side()
	if element != CardData.Element.NEUTRAL:
		_icons.add_child(MultView.element_icon(element, int(side)))
	var icon := CardFace.combo_icon(type as CardData.ComboType, side)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icons.add_child(icon)


## A hero without a skill row: portrait in its element's rim.
func set_plain(portrait: Texture2D, p_element: int) -> void:
	plain = true
	element = p_element
	charge = 1.0
	in_hand = false
	_portrait.texture = portrait
	_art.texture = null
	_text.text = ""
	_shade.visible = false
	_set_rim(UiKit.element_color(element as CardData.Element))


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
	_art.modulate = Color(0.4, 0.4, 0.4) if ready else Color(0.85, 0.85, 0.85)
	_shade.visible = true
	_shade.queue_redraw()
	_set_rim(IN_HAND if ready or queued else UiKit.element_color(element as CardData.Element))


func _set_rim(rim: Color) -> void:
	if _frame.get_meta(&"rim", Color.BLACK) == rim:
		return
	_frame.set_meta(&"rim", rim)
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = rim
	style.set_border_width_all(2)
	style.shadow_size = 0
	style.set_expand_margin_all(1)
	_frame.add_theme_stylebox_override("panel", style)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
		accept_event()
		pressed_down.emit(click.global_position)
