class_name CharmBar
extends Control
## The five charm seats ("Charm_0".."Charm_4"), left to right. Outside a fight each shows its
## charge time, is dim when its condition fails at the start, and moves by drag or by clicking
## two seats. The large seats of the Relics tab (`setup_large`) are diamonds: a click opens the
## charm, a drag moves it.
##
## In a fight (`set_fight`) the charms charge one at a time: the charging seat fills from the
## bottom and shows the seconds left (`advance`, on the fight's clock), the next one is marked
## "next", the rest after a lap is a bar that runs out. A charm that goes off pops with a word
## on what it did, inside the bar; one that passes shakes grey. Open windows and guards are badges on the seat that opened them.

signal opened(charm: CharmData)

const SEAT := 36.0
const GAP := 3.0
const LARGE_SEAT := 116.0
const LARGE_GAP := 28.0
const ORDER_TEXT := "They go off one by one, from left to right."
const RUSH_SECONDS := 2.0
const STALL_SECONDS := 5.0
const FLOAT_SECONDS := 1.2
const CALM := Color(0.74, 0.77, 0.8)
const PASSED := Color(0.55, 0.55, 0.55)
const CHARGE_RIM := Color("ffe9a8")
const GRAY_SHADER := "shader_type canvas_item;\nvoid fragment() { COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))) * 0.8; }"

static var _gray: ShaderMaterial

var editable: bool = false
var large: bool = false
## Side of a seat and the space between two.
var side: float = SEAT
var gap: float = GAP
## Seat picked up by a click, -1 = none.
var picked: int = -1
var _follows_run: bool = true
## The charms of the running fight; null outside one.
var _fight: CharmRules
var _rest: Control
var _rest_total: float = 0.0
## Seat -> the longest "seconds left" its open window showed.
var _window_totals: Dictionary = {}
## Seat -> the floating row of its last pop, while it lives.
var _floats: Dictionary = {}


func _init() -> void:
	name = "Charms"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(width(), SEAT)
	custom_minimum_size = size


static func width() -> float:
	return RunState.rules.charm_seats * (SEAT + GAP) - GAP


func setup(p_editable: bool) -> CharmBar:
	editable = p_editable
	RunState.changed.connect(refresh)
	refresh()
	return self


## The bigger seats of the fight screen.
func roomy() -> CharmBar:
	side = 46.0
	gap = 8.0
	size = Vector2(RunState.rules.charm_seats * (side + gap) - gap, side)
	custom_minimum_size = size
	return self


## Large diamond seats, for a screen of their own.
func setup_large() -> CharmBar:
	large = true
	size = Vector2(RunState.rules.charm_seats * (LARGE_SEAT + LARGE_GAP) - LARGE_GAP, LARGE_SEAT)
	custom_minimum_size = size
	return setup(true)


## The charms are fixed from here on; `rules` charges them.
func set_fight(rules: CharmRules) -> void:
	editable = false
	picked = -1
	_follows_run = false
	_fight = rules
	_window_totals.clear()
	_floats.clear()
	_rest_total = 0.0
	_build(_active_in_fight())
	_rest = Control.new()
	_rest.name = "Rest"
	_rest.position = Vector2(0, side + 2)
	_rest.size = Vector2(size.x, 5)
	_rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rest.visible = false
	_rest.draw.connect(_draw_rest)
	add_child(_rest)
	advance(0.0)


## `tick_share` is the part of the next tick that already passed, so the fill moves between
## ticks. It is not called while the fight stands still.
func advance(tick_share: float) -> void:
	if _fight == null:
		return
	var sequence := _fight.sequence
	var charging := sequence.charging_seat()
	var next := sequence.next_seat()
	var windows := _fight.windows()
	var guards := _fight.guards()
	for i in RunState.rules.charm_seats:
		var seat := get_node_or_null("Charm_%d" % i) as Button
		if seat == null or not seat.has_node("Art"):
			continue
		var charm := RunState.charms[i]
		var state := &"calm"
		var fill := 0.0
		var left_seconds := 0.0
		if i == charging:
			state = &"charging"
			# A hurried charge needs fewer ticks than the charm says, known from its first tick.
			var ticks: float = sequence._needed if sequence.progress() > 0.0 else charm.charge_seconds * BattleSim.TICKS_PER_SECOND
			fill = clampf(sequence.progress() + clampf(tick_share, 0.0, 1.0) / ticks, 0.0, 1.0)
			left_seconds = (1.0 - fill) * ticks / BattleSim.TICKS_PER_SECOND
		elif i == next and charging >= 0:
			state = &"next"
		var passes := state == &"charging" and not _fight.would_work(i)
		seat.set_meta(&"state", state)
		seat.set_meta(&"fill", fill)
		seat.set_meta(&"passes", passes)
		seat.modulate = Color.WHITE if state == &"charging" else CALM
		(seat.get_node("Art") as TextureRect).material = _gray_material() if passes else null
		var time := seat.get_node("Left") as Control
		time.visible = state == &"charging"
		if time.visible:
			(time.get_node("Text") as Label).text = str(maxi(ceili(left_seconds - 0.001), 1))
		(seat.get_node("Next") as Control).visible = state == &"next"
		(seat.get_node("Fill") as Control).queue_redraw()
		(seat.get_node("Over") as Control).queue_redraw()
		_show_badge(seat, i, windows.filter(func(w: Dictionary) -> bool: return w["index"] == i))
		(seat.get_node("Guard") as Control).visible = guards.any(func(g: Dictionary) -> bool: return g["index"] == i)
	var left := sequence.rest_seconds_left()
	if left <= 0.0:
		_rest_total = 0.0
	else:
		_rest_total = maxf(_rest_total, left)
	_rest.visible = left > 0.0
	_rest.set_meta(&"share", 0.0 if left <= 0.0 else clampf(
		(left - tick_share / BattleSim.TICKS_PER_SECOND) / _rest_total, 0.0, 1.0))
	_rest.queue_redraw()


func update_fight() -> void:
	advance(0.0)


func refresh() -> void:
	if not _follows_run:
		return
	var active: Array = RunState.start_mult()["active"] if not RunState.charms.is_empty() else []
	_build(active)


## `charm` and `mult` events of the fight.
func on_event(event: Dictionary) -> void:
	var index: int = event["index"]
	if index < 0 or not has_node("Charm_%d" % index):
		return
	if event["type"] == "charm":
		_floats.erase(index)
		if not event["worked"]:
			_shake(index)
			return
		flash(index)
		var repeats: int = event["repeats"]
		if repeats >= 0:
			flash(repeats)
		_pop(index, _parts_of(RunState.charms[repeats if repeats >= 0 else index], event["element"]))
		return
	flash(index)
	var gain: float = event["gain"]
	if gain <= 0.0:
		_pop(index, [[UiKit.icon("block", 16), ""]]) # A guard saved the combo.
		return
	var charm := RunState.charms[index]
	if charm.special == &"repeat":
		for seat in range(index - 1, -1, -1):
			if RunState.charms[seat].special != &"repeat":
				charm = RunState.charms[seat]
				break
	var before: float = event["value"] - gain
	var times := charm.times != 1.0 and absf(event["value"] / before - charm.times) < 0.01
	_pop(index, [[null, "x" + MultView.number_of(charm.times).trim_suffix(".0") if times else MultView.gain_text(gain)]])


## The charm in this seat did something.
func flash(index: int) -> void:
	var seat := get_node_or_null("Charm_%d" % index) as Control
	if seat == null:
		return
	seat.pivot_offset = seat.size / 2.0
	# The same growth in pixels on the bigger seats: they stay clear of the header.
	var grown := 1.0 + 0.4 * SEAT / side
	var tween := seat.create_tween()
	tween.tween_property(seat, "scale", Vector2(grown, grown), 0.08)
	tween.parallel().tween_property(seat, "self_modulate", Color(2.0, 1.8, 1.2), 0.08)
	tween.tween_property(seat, "scale", Vector2.ONE, 0.3)
	tween.parallel().tween_property(seat, "self_modulate", Color.WHITE, 0.3)


static func time_text(charm: CharmData) -> String:
	return str(snappedf(charm.charge_seconds, 0.1)).trim_suffix(".0") + "s"


static func pace_of(charm: CharmData) -> String:
	if charm.charge_seconds <= RUSH_SECONDS:
		return "Rush"
	return "Stall" if charm.charge_seconds >= STALL_SECONDS else "Build-up"


static func tooltip_of(charm: CharmData) -> String:
	return "%s · %s\n%s · %s\n%s\n%s" % [charm.display_name, CardData.rarity_name(charm.rarity),
		time_text(charm), pace_of(charm), charm.build_description(), ORDER_TEXT]


## The charge time on a small dark plate, for the corner of a seat or a tile.
static func time_plate(charm: CharmData, size_px: int) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.name = "Time"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiKit.OUTLINE, 0.9)
	style.set_corner_radius_all(4)
	style.content_margin_left = 3
	style.content_margin_right = 3
	plate.add_theme_stylebox_override("panel", style)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiKit.small_label(time_text(charm), size_px)
	label.name = "Seconds"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	plate.add_child(label)
	return plate


func _active_in_fight() -> Array:
	return RunState.start_mult()["active"] if not RunState.charms.is_empty() else []


func _build(active: Array) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for i in RunState.rules.charm_seats:
		var charm: CharmData = RunState.charms[i] if i < RunState.charms.size() else null
		if large:
			_add_large_seat(i, charm, i < active.size() and active[i])
			continue
		var seat := Button.new()
		seat.name = "Charm_%d" % i
		seat.position = Vector2(i * (side + gap), 0)
		seat.size = Vector2(side, side)
		seat.focus_mode = Control.FOCUS_NONE
		var rim := UiKit.TRIM_DARK
		var fill := Color(UiKit.INSET, 0.92)
		if charm != null:
			rim = UiKit.rarity_color(charm.rarity)
			fill = UiKit.PANEL
		if picked == i:
			rim = Color.WHITE
		var style := UiKit.panel_style(fill, rim, 2 if charm != null else 1)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			seat.add_theme_stylebox_override(state, style)
		seat.tooltip_text = tooltip_of(charm) if charm != null else "Empty charm seat"
		if charm != null:
			if _fight != null:
				seat.add_child(_layer("Fill", _draw_fill.bind(seat, charm)))
			var icon := TextureRect.new()
			icon.name = "Art"
			icon.texture = charm.art
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.position = Vector2(2, 2)
			icon.size = Vector2(side - 4, side - 4)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seat.add_child(icon)
			_light(seat, _fight != null or (i < active.size() and active[i]))
			if _fight != null:
				_add_fight_marks(seat)
			else:
				var plate := time_plate(charm, 11)
				seat.add_child(plate)
				in_corner(plate, seat.size)
		seat.pressed.connect(_click.bind(i))
		seat.set_drag_forwarding(_drag_from.bind(i), _can_drop_on, _drop_on.bind(i))
		add_child(seat)


func _add_large_seat(index: int, charm: CharmData, on: bool) -> void:
	var seat := Diamond.new().setup(LARGE_SEAT, charm.art if charm != null else null, 64.0, Color("0d1416"))
	seat.name = "Charm_%d" % index
	seat.position = Vector2(index * (LARGE_SEAT + LARGE_GAP), 0)
	seat.rim = UiKit.rarity_color(charm.rarity) if charm != null else Color("4a483e")
	seat.tooltip_text = "Empty charm seat"
	if charm != null:
		seat.picture_tint = Color.WHITE if on else Color(0.55, 0.58, 0.6)
		seat.tooltip_text = tooltip_of(charm) + "\nDrag to move."
		seat.pressed.connect(func() -> void: opened.emit(charm))
	if charm != null:
		var plate := time_plate(charm, 15)
		seat.add_child(plate)
		in_corner(plate, Vector2(LARGE_SEAT, LARGE_SEAT) * 0.86)
	seat.set_meta(&"lit", on)
	seat.set_drag_forwarding(_drag_from.bind(index), _can_drop_on, _drop_on.bind(index))
	add_child(seat)


func _light(seat: Button, on: bool) -> void:
	seat.set_meta(&"lit", on)
	var icon := seat.get_node_or_null("Art") as TextureRect
	if icon != null:
		icon.modulate = Color.WHITE if on else Color(0.42, 0.45, 0.48, 0.85)


## Puts a time plate with its bottom right corner on `corner`. An empty rect that grows up and
## left, so it follows the text size, which is only known inside the tree.
static func in_corner(plate: Control, corner: Vector2) -> void:
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_left = corner.x
	plate.offset_right = corner.x
	plate.offset_top = corner.y
	plate.offset_bottom = corner.y


static func _gray_material() -> ShaderMaterial:
	if _gray == null:
		var shader := Shader.new()
		shader.code = GRAY_SHADER
		_gray = ShaderMaterial.new()
		_gray.shader = shader
	return _gray


func _layer(node_name: String, painter: Callable) -> Control:
	var layer := Control.new()
	layer.name = node_name
	layer.size = Vector2(side, side)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(painter.bind(layer))
	return layer


## Ring and seconds left of the charging seat, "next" on the next one, window badge and guard shield.
func _add_fight_marks(seat: Button) -> void:
	seat.add_child(_layer("Over", _draw_over.bind(seat)))
	_add_corner_text(seat, "Left", "", 13, UiKit.INK)
	_add_corner_text(seat, "Next", "next", 11, CHARGE_RIM)
	var badge := _layer("Badge", _draw_badge)
	badge.size = Vector2(18, 18)
	badge.position = Vector2(side - 13, side - 12)
	badge.visible = false
	seat.add_child(badge)
	var guard := UiKit.icon("block", 16)
	guard.name = "Guard"
	guard.position = Vector2(side - 12, -5)
	guard.size = Vector2(16, 16)
	guard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guard.visible = false
	seat.add_child(guard)


## A small dark plate in the bottom left corner of a seat; the window badge has the right one.
func _add_corner_text(seat: Button, node_name: String, text: String, size_px: int, color: Color) -> void:
	var plate := PanelContainer.new()
	plate.name = node_name
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiKit.OUTLINE, 0.92)
	style.set_corner_radius_all(4)
	style.content_margin_left = 3
	style.content_margin_right = 3
	plate.add_theme_stylebox_override("panel", style)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiKit.small_label(text, size_px)
	label.name = "Text"
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	plate.add_child(label)
	plate.visible = false
	seat.add_child(plate)
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_top = seat.size.y
	plate.offset_bottom = seat.size.y


func _draw_fill(layer: Control, seat: Button, charm: CharmData) -> void:
	var height := roundf((side - 4) * float(seat.get_meta(&"fill", 0.0)))
	if height <= 0.0:
		return
	var color := UiKit.rarity_color(charm.rarity).lightened(0.2)
	layer.draw_rect(Rect2(2, side - 2 - height, side - 4, height), Color(color, 0.6))
	layer.draw_rect(Rect2(2, side - 2 - height, side - 4, 2), Color.WHITE)


## Over the icon: the fill shows there too, faint, so it reads over a full picture.
func _draw_over(layer: Control, seat: Button) -> void:
	var state: StringName = seat.get_meta(&"state", &"calm")
	if state != &"charging":
		return
	var share: float = seat.get_meta(&"fill", 0.0)
	var height := roundf((side - 4) * share)
	if height > 0.0:
		layer.draw_rect(Rect2(2, side - 2 - height, side - 4, height), Color(1.0, 0.95, 0.7, 0.22))
		layer.draw_rect(Rect2(2, side - 2 - height, side - 4, 2), Color.WHITE)
	layer.draw_rect(Rect2(-1, -1, side + 2, side + 2), CHARGE_RIM, false, 2.0)


func _show_badge(seat: Button, index: int, open: Array) -> void:
	var badge := seat.get_node("Badge") as Control
	badge.visible = not open.is_empty()
	if open.is_empty():
		_window_totals.erase(index)
		return
	var left: float = open[0]["seconds_left"]
	_window_totals[index] = maxf(_window_totals.get(index, 0.0), left)
	badge.set_meta(&"left", left)
	badge.set_meta(&"share", left / _window_totals[index])
	badge.queue_redraw()


func _draw_badge(badge: Control) -> void:
	var mid := badge.size / 2.0
	badge.draw_circle(mid, 9.0, UiKit.OUTLINE)
	badge.draw_arc(mid, 8.0, -PI / 2.0, -PI / 2.0 + TAU * float(badge.get_meta(&"share", 1.0)), 24, CHARGE_RIM, 2.0)
	var text := str(ceili(float(badge.get_meta(&"left", 0.0))))
	badge.draw_string(UiKit.heading_font(), Vector2(0, mid.y + 4.5), text, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 12, UiKit.INK)


func _draw_rest() -> void:
	_rest.draw_rect(Rect2(Vector2.ZERO, _rest.size), Color(UiKit.OUTLINE, 0.9))
	_rest.draw_rect(Rect2(1, 1, (_rest.size.x - 2) * float(_rest.get_meta(&"share", 0.0)), _rest.size.y - 2), UiKit.MUTED)


## [icon or null, text] of what a charm does besides raising the Mult (that comes as `mult` events).
func _parts_of(charm: CharmData, element: int) -> Array:
	var parts := []
	if charm.shield > 0.0:
		parts.append([UiKit.icon("block", 16), ""])
	if charm.heal > 0.0:
		parts.append([UiKit.icon("heal", 16), ""])
	match charm.special:
		&"crit":
			parts.append([UiKit.icon("crit", 16), ""])
		&"mana":
			parts.append([UiKit.icon("mana", 16), ""])
		&"burn":
			parts.append([MultView.element_icon(CardData.Element.FIRE, 18), ""])
		&"hurry":
			parts.append([UiKit.icon("speed", 16), ""])
		&"pain":
			parts.append([UiKit.icon("heart", 16), "-"])
		&"cleanse":
			parts.append([UiKit.icon("up", 16), ""])
	if element != CardData.Element.NEUTRAL:
		parts.append([MultView.element_icon(element, 18), ""])
	return parts


## Adds to the floating row of a seat, a new one when there is none.
func _pop(index: int, parts: Array) -> void:
	if parts.is_empty():
		return
	var row: HBoxContainer = _floats.get(index) if is_instance_valid(_floats.get(index)) else null
	if row == null:
		row = HBoxContainer.new()
		row.name = "Float"
		row.z_index = 3
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 2)
		row.draw.connect(func() -> void: # A dark backing: it lies over the seat pictures.
			row.draw_style_box(UiKit.panel_style(Color(UiKit.OUTLINE, 0.88), UiKit.TRIM_DARK, 1), Rect2(Vector2(-3, 0), row.size + Vector2(6, 0))))
		add_child(row, true)
		_floats[index] = row
		# Over its own seat and never above the bar: the header is right over it.
		row.position.y = side / 2.0
		var tween := row.create_tween()
		tween.tween_property(row, "position:y", 0.0, FLOAT_SECONDS).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.parallel().tween_property(row, "modulate:a", 0.0, FLOAT_SECONDS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)
		tween.tween_callback(row.queue_free)
	for part: Array in parts:
		var picture: TextureRect = part[0]
		if picture != null:
			picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(picture)
		if part[1] != "":
			var label := UiKit.heading(part[1], 18, Color("ffe38a"))
			label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
			label.add_theme_constant_override("outline_size", 6)
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(label)
	row.reset_size()
	# Centered on the seat, but the first one stays on screen.
	row.position.x = maxf(roundf(index * (side + gap) + (side - row.get_combined_minimum_size().x) / 2.0), -8.0)
	row.queue_redraw()


## Passed without effect: a short grey shake.
func _shake(index: int) -> void:
	var seat := get_node("Charm_%d" % index) as Control
	var home := index * (side + gap)
	seat.self_modulate = PASSED
	var art := seat.get_node_or_null("Art") as TextureRect
	if art != null:
		art.material = _gray_material()
	var tween := seat.create_tween()
	for x: float in [4.0, -4.0, 3.0, -3.0, 0.0]:
		tween.tween_property(seat, "position:x", home + x, 0.05)
	tween.tween_interval(0.25)
	tween.tween_callback(func() -> void:
		seat.self_modulate = Color.WHITE
		if art != null and not seat.get_meta(&"passes", false):
			art.material = null)


func _click(index: int) -> void:
	if not editable:
		return
	if picked < 0:
		if index >= RunState.charms.size():
			return
		picked = index
		refresh()
		return
	var from := picked
	picked = -1
	RunState.move_charm(from, mini(index, RunState.charms.size() - 1))
	refresh()


func _drag_from(_at: Vector2, index: int) -> Variant:
	if not editable or index >= RunState.charms.size():
		return null
	var preview := TextureRect.new()
	preview.texture = RunState.charms[index].art
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(32, 32)
	set_drag_preview(preview)
	return {"charm_seat": index}


func _can_drop_on(_at: Vector2, data: Variant) -> bool:
	return editable and data is Dictionary and data.has("charm_seat")


func _drop_on(_at: Vector2, data: Variant, index: int) -> void:
	picked = -1
	RunState.move_charm(data["charm_seat"], mini(index, RunState.charms.size() - 1))
	refresh()
