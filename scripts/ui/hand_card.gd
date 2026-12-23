class_name HandCard
extends Control
## One place in the hand: the top card of a stack of equal cards, with the stack behind it, the
## badge above (what it does to the Mult), the strip on the art (the skill it sets off) and,
## for a hero skill, the bar that runs down until it casts by itself.

signal clicked
## The left button went down on the card, at this screen position.
signal pressed_down(at: Vector2)
signal hovered(on: bool)

const SIZE := Vector2(120, 180)
const GHOST_STEP := Vector2(6, -6)
const BREAK_COLOR := Color("ff6a4f")
const BRIDGE_COLOR := Color("78ecd6")
const DETONATE_COLOR := Color("ff7a2d")
const GAIN_COLOR := Color("ffd23c")
const STRIP_BREAK := Color("b3301c")
const STRIP_BRIDGE := Color("0f6b5d")

## "c:<card>:<level>" or "s:<skill>".
var key: String = ""
## The deck card played by this place, or null for a hero skill.
var instance: CardInstance
## The hero whose skill is played by this place, or null.
var unit: BattleUnit
var element: int = CardData.Element.NEUTRAL
var type: int = -1
var count: int = 1
var dimmed: bool = false
## Filtered out: at the back and darker.
var filtered: bool = false
var selected: bool = false
var is_hovered: bool = false
var badge_text: String = ""
## "gain", "keep", "break", "detonate" or "".
var badge_kind: String = ""
var strip_top: String = ""
var strip_bottom: String = ""
## Share of the time left before the skill casts by itself; -1 for deck cards.
var time_left: float = -1.0
## Where the hand put it.
var target: Vector2
var face: CardFace
var _face_info: Dictionary = {}
var _ghosts := Control.new()
var _badge := PanelContainer.new()
var _badge_icon: TextureRect
var _badge_label: Label
var _count := PanelContainer.new()
var _count_label: Label
var _bar := ColorRect.new()
var _bar_fill := ColorRect.new()
var _holding: bool = false


func _init() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ghosts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghosts)

	_bar.name = "TimeBar"
	_bar.color = UiKit.OUTLINE
	_bar.position = Vector2(6, -6)
	_bar.size = Vector2(SIZE.x - 12, 5)
	_bar.visible = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_fill.color = GAIN_COLOR
	_bar_fill.position = Vector2(1, 1)
	_bar_fill.size = Vector2(0, 3)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_bar_fill)

	_badge.name = "Badge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(row)
	_badge_icon = CardFace.combo_icon(CardData.ComboType.BRIDGE, 16)
	_badge_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_badge_icon)
	_badge_label = _pixel_label(22)
	_badge_label.name = "Value"
	row.add_child(_badge_label)
	_badge.visible = false

	_count.name = "Count"
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count.add_theme_stylebox_override("panel", _plate(Color("fff6df")))
	_count_label = _pixel_label(24)
	_count_label.add_theme_color_override("font_color", Color("1b1408"))
	_count.add_child(_count_label)
	_count.position = Vector2(-6, 80)
	_count.visible = false

	add_child(_bar)
	add_child(_badge)
	add_child(_count)
	mouse_entered.connect(func() -> void: hovered.emit(true))
	mouse_exited.connect(func() -> void: hovered.emit(false))


static func _plate(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = UiKit.OUTLINE
	style.set_border_width_all(2)
	style.content_margin_left = 6
	style.content_margin_right = 6
	return style


static func _pixel_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", UiKit.title_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## The card shown; redrawn only when something on it changed.
func set_face(info: Dictionary) -> void:
	if face != null and info == _face_info:
		return
	_face_info = info.duplicate()
	if face != null:
		remove_child(face)
		face.queue_free()
	face = CardFace.make(info, SIZE.x)
	face.name = "Face"
	add_child(face)
	move_child(face, 1)
	_pass_mouse(face)
	_apply()


func info() -> Dictionary:
	return _face_info


static func _pass_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_pass_mouse(child)


func set_count(p_count: int) -> void:
	count = p_count
	_count.visible = count > 1
	_count_label.text = "x%d" % count
	_count.reset_size()
	var ghosts := mini(count, 3) - 1
	while _ghosts.get_child_count() > ghosts:
		var old := _ghosts.get_child(0)
		_ghosts.remove_child(old)
		old.queue_free()
	while _ghosts.get_child_count() < ghosts:
		var ghost := CardFace.make(_face_info, SIZE.x)
		ghost.modulate = Color(0.55, 0.55, 0.55)
		_pass_mouse(ghost)
		_ghosts.add_child(ghost)
	for i in _ghosts.get_child_count():
		(_ghosts.get_child(i) as Control).position = GHOST_STEP * (_ghosts.get_child_count() - i)


## The plate and the text color of a badge, also for the player skills on the field.
static func badge_style(kind: String) -> StyleBoxFlat:
	var colors := {"gain": GAIN_COLOR, "keep": BRIDGE_COLOR, "break": BREAK_COLOR, "detonate": DETONATE_COLOR}
	return _plate(colors[kind])


static func badge_ink(kind: String) -> Color:
	return Color.WHITE if kind in ["break", "detonate"] else Color("1b1408")


func set_badge(kind: String, text: String) -> void:
	badge_kind = kind
	badge_text = text
	_badge.visible = kind != ""
	if kind == "":
		return
	_badge.add_theme_stylebox_override("panel", badge_style(kind))
	_badge_icon.visible = kind == "keep"
	_badge_label.visible = text != ""
	_badge_label.text = text
	_badge_label.add_theme_color_override("font_color", badge_ink(kind))
	_badge.reset_size()
	_badge.position = Vector2(roundf((SIZE.x - _badge.get_combined_minimum_size().x) / 2.0), -30)


func set_strip(top: String, bottom: String, color: Color) -> void:
	strip_top = top
	strip_bottom = bottom
	face.set_strip(top, bottom, color)


func set_time(share: float) -> void:
	time_left = share
	_bar.visible = share >= 0.0
	_bar_fill.size.x = roundf((_bar.size.x - 2) * clampf(share, 0.0, 1.0))


func set_dimmed(on: bool) -> void:
	dimmed = on
	_apply()


func set_state(p_filtered: bool, p_selected: bool, p_hovered: bool) -> void:
	filtered = p_filtered
	selected = p_selected
	is_hovered = p_hovered
	_apply()


func _apply() -> void:
	if face == null:
		return
	face.set_dimmed(dimmed and not is_hovered)
	var glow := Color.WHITE if selected else DETONATE_COLOR
	face.set_glow(glow, 1.0 if selected or type == CardData.ComboType.DETONATE else 0.0)
	modulate = Color(0.45, 0.45, 0.5) if filtered and not is_hovered else Color.WHITE


## Raised, the card also counts the strip under it, so it does not drop away from the pointer.
func _has_point(point: Vector2) -> bool:
	if Rect2(Vector2.ZERO, size).has_point(point):
		return true
	return is_hovered and point.x >= 0.0 and point.x <= size.x and point.y > 0.0 and position.y + point.y * scale.y <= 720.0


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_holding = true
		pressed_down.emit(click.global_position)
	elif _holding:
		_holding = false
		if _has_point(get_global_transform().affine_inverse() * click.global_position):
			accept_event()
			clicked.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_holding = false
