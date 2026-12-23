class_name MenuOrrery
extends Control
## The main menu as a small solar system: thin rings around the title, the menu items as nodes
## spread evenly on one ring (the main one on top, then clockwise), and a marker that glides to
## the selected one. Hover or focus selects. All motion runs on one clock.

signal mood_chosen(element: CardData.Element)

const TITLE_FONT: FontFile = preload("res://art/fonts/JosefinSans-Light.woff2")
const LABEL_FONT: FontFile = preload("res://art/fonts/JosefinSans-Regular.woff2")

const MENU_RADIUS := 225.0
const TITLE_WIDTH := 190.0
const TITLE_SIZE := 34
const LABEL_SIZE := 20
const LABEL_SPACING := 3
const IDLE_ALPHA := 0.9
## Seconds of the opening, once per game start.
const OPENING := 1.4
## Room between a node and its label, wider than the marker.
const LABEL_GAP := 34.0
## Half of the click area around a node.
const NODE_REACH := 24.0
## Height of a label above or below its node, and how far its middle lies from the node.
const LABEL_HEIGHT := 30.0
const LABEL_LIFT := 46.0
## The star's dotted lines stay outside the inner double ring.
const STAR_HOLE := 150.0

## Rings around the center: [radius, width, alpha, dotted, start of the drawing (share), angle].
const RINGS: Array[Array] = [
	[141.0, 2.5, 0.95, false, 0.00, -1.6],
	[135.0, 1.2, 0.85, false, 0.05, 1.6],
	[125.0, 1.0, 0.55, false, 0.10, 0.4],
	[116.0, 1.6, 0.55, true, 0.20, 0.0],
	[MENU_RADIUS, 2.5, 0.95, false, 0.10, -1.57],
	[217.0, 1.0, 0.55, false, 0.20, 2.2],
	[400.0, 1.4, 0.42, false, 0.20, 3.1],
	[470.0, 1.6, 0.26, true, 0.30, 0.0],
	[545.0, 2.5, 0.38, false, 0.25, 0.2],
	[575.0, 1.0, 0.28, false, 0.30, 2.8],
]
## Planets: [ring radius, radians per second, start angle, dot radius, thin rings].
const PLANETS: Array[Array] = [
	[138.0, 0.11, -0.35, 4.5, 1],
	[125.0, -0.07, 0.95, 2.0, 2],
	[400.0, 0.035, 2.65, 7.0, 1],
	[400.0, 0.035, 5.9, 3.0, 1],
	[545.0, -0.022, 3.6, 4.0, 2],
	[575.0, 0.018, -0.45, 6.0, 2],
]

## The opening was shown in this game start.
static var _opened: bool = false

## Index of the selected item; exactly one is always selected.
var selected: int = 0

var _buttons: Array[Button] = []
var _moods: Array[CardData.Element] = []
var _rings := Control.new()
var _sky := Control.new()
var _clock := 0.0
var _reveal := 1.0
var _marker_angle := -PI / 2.0
var _label_font := FontVariation.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label_font.base_font = LABEL_FONT
	_label_font.spacing_glyph = LABEL_SPACING
	for layer: Control in [_rings, _sky]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(layer)
	_rings.draw.connect(_draw_rings)
	_sky.draw.connect(_draw_sky)
	resized.connect(_layout)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _opened and DisplayServer.get_name() != "headless":
		_reveal = 0.0
	_opened = true
	_layout()
	_focus_main.call_deferred()


## Replaces the menu. Each item: "name", "text", "mood" (CardData.Element), "action"
## (Callable) and optionally "tip". The first is the main one; order is clockwise.
func set_items(items: Array[Dictionary]) -> void:
	for old: Button in _buttons:
		remove_child(old)
		old.queue_free()
	_buttons.clear()
	_moods.clear()
	for item: Dictionary in items:
		var button := Button.new()
		button.name = item["name"]
		button.text = str(item["text"]).to_upper()
		button.tooltip_text = item.get("tip", "")
		button.add_theme_font_override("font", _label_font)
		button.add_theme_font_size_override("font_size", LABEL_SIZE)
		# A soft dark halo keeps the text readable on the light parts of the sky.
		button.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.15, 0.16))
		button.add_theme_constant_override("outline_size", 7)
		button.pressed.connect(item["action"] as Callable)
		button.mouse_entered.connect(button.grab_focus)
		button.focus_entered.connect(_select.bind(_buttons.size()))
		add_child(button)
		_buttons.append(button)
		_moods.append(item["mood"] as CardData.Element)
	# Right and down go clockwise, left and up back.
	var count := _buttons.size()
	for i in count:
		var button := _buttons[i]
		var next := NodePath("../" + String(_buttons[(i + 1) % count].name))
		var back := NodePath("../" + String(_buttons[(i - 1 + count) % count].name))
		button.focus_neighbor_right = next
		button.focus_neighbor_bottom = next
		button.focus_neighbor_left = back
		button.focus_neighbor_top = back
		button.focus_previous = back
		if i < count - 1:
			button.focus_next = next
	selected = 0
	_marker_angle = _angle(0)
	_layout()
	_select(0)
	if is_inside_tree():
		_focus_main.call_deferred()


func main_button() -> Button:
	return _buttons[0]


func selected_button() -> Button:
	return _buttons[selected]


func buttons() -> Array[Button]:
	return _buttons


func center() -> Vector2:
	return (size / 2.0).round()


## Where the node of item `index` lies on the menu ring.
func node_point(index: int) -> Vector2:
	return center() + Vector2.from_angle(_angle(index)) * MENU_RADIUS


## The text of item `index`, without the room around the node.
func label_rect(index: int) -> Rect2:
	var node := node_point(index)
	var text := _text_size(index)
	var side := _side(index)
	if side.x > 0.0:
		return Rect2(node + Vector2(LABEL_GAP, -text.y / 2.0), text)
	if side.x < 0.0:
		return Rect2(node + Vector2(-LABEL_GAP - text.x, -text.y / 2.0), text)
	return Rect2(node + Vector2(-text.x / 2.0, side.y * LABEL_LIFT - text.y / 2.0), text)


func _angle(index: int) -> float:
	return -PI / 2.0 + TAU * index / _buttons.size()


## (1, 0) or (-1, 0) for a label beside its node, (0, -1) or (0, 1) above or below it.
func _side(index: int) -> Vector2:
	var out := Vector2.from_angle(_angle(index))
	if absf(out.x) > 0.3:
		return Vector2(signf(out.x), 0)
	return Vector2(0, signf(out.y))


func _text_size(index: int) -> Vector2:
	var text := _label_font.get_string_size(_buttons[index].text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE)
	return Vector2(ceilf(text.x), ceilf(text.y))


## Each button covers its node and its label.
func _layout() -> void:
	for i in _buttons.size():
		var button := _buttons[i]
		var node := node_point(i)
		var side := _side(i)
		var width := _text_size(i).x
		var margins := [0.0, 0.0, 0.0, 0.0] # Left, top, right, bottom.
		var area: Rect2
		if side.x != 0.0:
			area = Rect2(node - Vector2(NODE_REACH, NODE_REACH), Vector2(NODE_REACH + LABEL_GAP + width, NODE_REACH * 2.0))
			margins[0 if side.x > 0.0 else 2] = NODE_REACH + LABEL_GAP
			if side.x < 0.0:
				area.position.x = node.x + NODE_REACH - area.size.x
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT if side.x > 0.0 else HORIZONTAL_ALIGNMENT_RIGHT
		else:
			var reach := LABEL_LIFT + LABEL_HEIGHT / 2.0
			var height := reach + NODE_REACH
			width = maxf(width, NODE_REACH * 2.0)
			area = Rect2(node.x - width / 2.0, node.y - (reach if side.y < 0.0 else NODE_REACH), width, height)
			margins[3 if side.y < 0.0 else 1] = height - LABEL_HEIGHT
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		var style := StyleBoxEmpty.new()
		style.content_margin_left = margins[0]
		style.content_margin_top = margins[1]
		style.content_margin_right = margins[2]
		style.content_margin_bottom = margins[3]
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state, style)
		button.position = area.position
		button.size = area.size
	_apply_reveal()
	_rings.queue_redraw()
	_sky.queue_redraw()


func _select(index: int) -> void:
	var changed := index != selected
	selected = index
	for i in _buttons.size():
		var color := Color(1, 1, 1, 1.0 if i == selected else IDLE_ALPHA)
		for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			_buttons[i].add_theme_color_override(state, color)
	if changed:
		mood_chosen.emit(_moods[index])


func _focus_main() -> void:
	if is_inside_tree() and not _buttons.is_empty():
		selected_button().grab_focus()


## With nothing focused (after a click beside the menu) a key returns to the selected item.
func _unhandled_key_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action: StringName in [&"ui_left", &"ui_right", &"ui_up", &"ui_down", &"ui_accept", &"ui_focus_next"]:
		if event.is_action_pressed(action):
			selected_button().grab_focus()
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	_clock += delta
	if not _buttons.is_empty():
		_marker_angle = lerp_angle(_marker_angle, _angle(selected), 1.0 - exp(-9.0 * delta))
	if _reveal < 1.0:
		_reveal = minf(_reveal + delta / OPENING, 1.0)
		_apply_reveal()
		_rings.queue_redraw()
	_sky.queue_redraw()


func _apply_reveal() -> void:
	for button: Button in _buttons:
		button.modulate.a = smoothstep(0.4, 1.0, _reveal)


func _draw_rings() -> void:
	var middle := center()
	var gaps: Array[Rect2] = []
	for i in _buttons.size():
		gaps.append(label_rect(i).grow_individual(10, 3, 8, 3))
	for ring: Array in RINGS:
		var radius: float = ring[0]
		var color := Color(1, 1, 1, ring[2])
		var share := ease(clampf((_reveal - float(ring[4])) / 0.7, 0.0, 1.0), -2.0)
		if share <= 0.0:
			continue
		if ring[3]:
			_dotted_ring(middle, radius, float(ring[1]), color, share)
		elif radius > MENU_RADIUS:
			_broken_ring(middle, radius, float(ring[1]), color, share, float(ring[5]), gaps)
		else:
			_rings.draw_arc(middle, radius, ring[5], float(ring[5]) + TAU * share, 240, color, ring[1], true)
	_draw_star(middle)
	_draw_title(middle)


func _dotted_ring(middle: Vector2, radius: float, width: float, color: Color, share: float) -> void:
	var count := int(TAU * radius / 7.0)
	var points := PackedVector2Array()
	var dash := 1.6 / radius
	for i in int(count * share):
		var angle := TAU * i / count
		points.append(middle + Vector2.from_angle(angle) * radius)
		points.append(middle + Vector2.from_angle(angle + dash) * radius)
	if not points.is_empty():
		_rings.draw_multiline(points, color, width, true)


## An outer ring that leaves room for the labels it would cross.
func _broken_ring(middle: Vector2, radius: float, width: float, color: Color, share: float,
		from: float, gaps: Array[Rect2]) -> void:
	var steps := int(radius * 0.8)
	var run := PackedVector2Array()
	for i in int(steps * share) + 1:
		var point := middle + Vector2.from_angle(from + TAU * i / steps) * radius
		if gaps.any(func(gap: Rect2) -> bool: return gap.has_point(point)):
			if run.size() > 1:
				_rings.draw_polyline(run, color, width, true)
			run = PackedVector2Array()
		else:
			run.append(point)
	if run.size() > 1:
		_rings.draw_polyline(run, color, width, true)


## Dotted lines from node to node, skipping one: a hexagram or a pentagram.
func _draw_star(middle: Vector2) -> void:
	var alpha := 0.5 * smoothstep(0.5, 1.0, _reveal)
	if alpha <= 0.0:
		return
	var points := PackedVector2Array()
	for i in _buttons.size():
		var from := node_point(i)
		var to := node_point((i + 2) % _buttons.size())
		var length := from.distance_to(to)
		var way := (to - from) / length
		for step in range(2, int(length / 7.0) - 1):
			var point := from + way * step * 7.0
			if point.distance_to(middle) > STAR_HOLE:
				points.append(point)
				points.append(point + way * 1.6)
	if not points.is_empty():
		_rings.draw_multiline(points, Color(1, 1, 1, alpha), 1.4, true)


func _draw_title(middle: Vector2) -> void:
	var color := Color(1, 1, 1, smoothstep(0.2, 0.9, _reveal))
	var lines: Array[String] = ["AUTO", "BATTLER"]
	for i in lines.size():
		var text := lines[i]
		var natural := TITLE_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		var font := FontVariation.new()
		font.base_font = TITLE_FONT
		font.spacing_glyph = roundi((TITLE_WIDTH - natural) / (text.length() - 1))
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
		_rings.draw_string(font, middle + Vector2(-width / 2.0, -10.0 + 44.0 * i), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, color)


func _draw_sky() -> void:
	var middle := center()
	var alpha := smoothstep(0.55, 1.0, _reveal)
	if alpha <= 0.0 or _buttons.is_empty():
		return
	var white := Color(1, 1, 1, alpha)
	for planet: Array in PLANETS:
		var at := middle + Vector2.from_angle(float(planet[2]) + _clock * float(planet[1])) * float(planet[0])
		var radius: float = planet[3]
		var seen := alpha * _clear_of_labels(at)
		_sky.draw_circle(at, radius, Color(white, seen), true, -1.0, true)
		for i in int(planet[4]):
			_ring_at(at, radius + 4.5 + 5.0 * i, Color(white, seen * (0.8 - 0.3 * i)))
	for i in _buttons.size():
		var at := node_point(i)
		_sky.draw_circle(at, 4.5, white, true, -1.0, true)
		_ring_at(at, 9.0, Color(white, alpha * 0.7))
	var marker := middle + Vector2.from_angle(_marker_angle) * MENU_RADIUS
	var pulse := sin(_clock * 2.2)
	_sky.draw_circle(marker, 8.0 + 0.6 * pulse, white, true, -1.0, true)
	for i in 3:
		_ring_at(marker, 12.5 + 4.5 * i + pulse * (0.5 + 0.5 * i), Color(white, alpha * (0.95 - 0.2 * i)))
	for i in 28:
		var dot := marker + Vector2.from_angle(TAU * i / 28.0 + _clock * 0.25) * (27.0 + 2.0 * pulse)
		_sky.draw_circle(dot, 0.8, Color(white, alpha * 0.8), true, -1.0, true)


## 0 on a label, 1 away from all of them: planets fade out while they pass behind one.
func _clear_of_labels(at: Vector2) -> float:
	var clear := 1.0
	for i in _buttons.size():
		var area := label_rect(i)
		var away := at.distance_to(at.clamp(area.position, area.end))
		clear = minf(clear, smoothstep(14.0, 40.0, away))
	return clear


func _ring_at(at: Vector2, radius: float, color: Color) -> void:
	_sky.draw_arc(at, radius, 0.0, TAU, 48, color, 1.0, true)
