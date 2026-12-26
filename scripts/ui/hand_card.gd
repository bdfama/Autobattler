class_name HandCard
extends Control
## One place in the hand: the top card of a stack of equal cards, with the stack behind it, the
## strip on the art (the skill it sets off), a red glow when it breaks the combo.

signal clicked
## The left button went down on the card, at this screen position.
signal pressed_down(at: Vector2)
signal hovered(on: bool)

const SIZE := Vector2(120, 180)
const GHOST_STEP := Vector2(6, -6)
const BREAK_COLOR := Color("e5281e")
const DETONATE_COLOR := Color("ff7a2d")
## From this Mult on a Detonate that can be played lights up gold and pulses.
const HOT_MULT := 5.0
const HOT_COLOR := Color("ffb627")
const HOT_FACE := Color(1.22, 1.16, 1.04)
const HOT_SECONDS := 1.1 ## One pulse.
const CALM_GLOW := 0.45 ## A Detonate under HOT_MULT.
const GAIN_COLOR := Color("ffd23c")
const STRIP_BREAK := Color("b3301c")
const STRIP_BRIDGE := Color("0f6b5d")
const SHORT_COLOR := Color("ff3b30")
const ICE := Color("9be4ff")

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
## The Mult is at HOT_MULT or higher.
var hot: bool = false
var is_hovered: bool = false
## "gain", "keep", "break", "detonate" or "".
var outcome: String = ""
var strip_top: String = ""
var strip_bottom: String = ""
## Where the hand put it.
var target: Vector2
var face: CardFace
## Damage of a card that grows with your build (CardData.live_damage), -1 = none shown.
var live: int = -1
var live_base: int = -1
var _live_number: LiveNumber
var _live_glow: float = 0.0
## "No energy" or "Needs 2 energy" when the card costs more than you have, else "".
var short: String = ""
## Over the face, so dimming does not darken it: the banner and the red cost gem.
var _short := Control.new()
var _banner := PanelContainer.new()
var _gem := Panel.new()
## Why a boss or an Epic does not let you play it ("Broken Bridges"), else "".
var refusal: String = ""
## Refused because it is frozen: ice over the card.
var frozen: bool = false
## Its cost is higher than normal: the gem stays red.
var taxed: bool = false
## Gold it costs (BanRules, toll).
var toll: int = 0
var _refused := Control.new()
var _reason := PanelContainer.new()
var _toll := PanelContainer.new()
var _shake: Tween
var _face_info: Dictionary = {}
var _ghosts := Control.new()
## The golden light around a hot Detonate, behind the card.
var _halo := Panel.new()
var _count := PanelContainer.new()
var _count_label: Label
var _holding: bool = false


func _init() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ghosts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghosts)
	var light := StyleBoxFlat.new()
	light.bg_color = HOT_COLOR
	light.set_corner_radius_all(8)
	light.set_expand_margin_all(3)
	light.shadow_color = Color(HOT_COLOR, 0.8)
	light.shadow_size = 18
	_halo.name = "Halo"
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo.add_theme_stylebox_override("panel", light)
	_halo.size = SIZE
	_halo.visible = false
	add_child(_halo)

	_count.name = "Count"
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count.add_theme_stylebox_override("panel", _plate(Color("fff6df")))
	_count_label = _pixel_label(24)
	_count_label.add_theme_color_override("font_color", Color("1b1408"))
	_count.add_child(_count_label)
	_count.position = Vector2(-6, 80)
	_count.visible = false

	add_child(_count)
	_build_short()
	_build_refused()
	_build_toll()
	mouse_entered.connect(func() -> void: hovered.emit(true))
	mouse_exited.connect(func() -> void: hovered.emit(false))
	set_process(false)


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


func _build_short() -> void:
	_short.name = "Short"
	_short.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_short.visible = false
	add_child(_short)
	var style := _plate(Color("c8140c"))
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	_banner.name = "NoEnergy"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_stylebox_override("panel", style)
	var text := _pixel_label(20)
	text.name = "Text"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(text)
	_banner.position = Vector2(6, 46)
	_banner.custom_minimum_size.x = SIZE.x - 12
	_short.add_child(_banner)
	var disc := _plate(Color("c8140c"))
	disc.set_corner_radius_all(20)
	_gem.name = "RedGem"
	_gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gem.add_theme_stylebox_override("panel", disc)
	var cost := _pixel_label(20)
	cost.name = "Cost"
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gem.add_child(cost)
	_short.add_child(_gem)


## The reason lies on the card all the time, under it the ice of a frozen one.
func _build_refused() -> void:
	_refused.name = "Refused"
	_refused.size = SIZE
	_refused.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refused.visible = false
	_refused.draw.connect(_draw_ice)
	add_child(_refused)
	_reason.name = "Reason"
	_reason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reason.position = Vector2(4, 40)
	_reason.custom_minimum_size.x = SIZE.x - 8
	var text := _pixel_label(18)
	text.name = "Text"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = SIZE.x - 20
	text.add_theme_constant_override("line_spacing", -4)
	_reason.add_child(text)
	_refused.add_child(_reason)


## The gold a toll takes for this card: a coin with "-2" on the picture.
func _build_toll() -> void:
	_toll.name = "Toll"
	_toll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _plate(Color("3a1214"))
	style.content_margin_left = 3
	style.content_margin_right = 4
	_toll.add_theme_stylebox_override("panel", style)
	var row := UiKit.stat("coin", "", 15, UiKit.COIN_COLOR)
	row.name = "Row"
	row.add_theme_constant_override("separation", 2)
	(row.get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toll.add_child(row)
	_toll.position = Vector2(-6, 52) # At the left, so it also shows in a full hand.
	_toll.visible = false
	add_child(_toll)


## A sealed element's card carries a padlock above its reason.
func padlocked() -> bool:
	return refusal.ends_with(" is sealed")


func _draw_ice() -> void:
	if padlocked():
		var at := Vector2(SIZE.x / 2.0, 22)
		_refused.draw_circle(at, 19.0, UiKit.OUTLINE)
		_refused.draw_circle(at, 17.0, UiKit.INK)
		BossQueenExtra._draw_lock(_refused, at, 22.0, 1.0)
	if not frozen:
		return
	_refused.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.45, 0.8, 1.0, 0.42))
	for wide: float in [7.0, 3.0]:
		_refused.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(ICE, 0.45) if wide > 3.0 else Color.WHITE, false, wide)
	# Cracks from the corners and icicles along the top.
	for crack: Array in [[Vector2(0, 150), Vector2(26, 132), Vector2(34, 104), Vector2(52, 96)], [Vector2(26, 132), Vector2(44, 140)],
			[Vector2(120, 84), Vector2(98, 100), Vector2(92, 126), Vector2(74, 138)], [Vector2(98, 100), Vector2(80, 98)]]:
		_refused.draw_polyline(PackedVector2Array(crack), Color(1, 1, 1, 0.8), 2.0)
	for i in 9:
		var x := i * SIZE.x / 9.0
		var drop: float = [16.0, 26.0, 13.0, 22.0, 30.0, 14.0, 24.0, 12.0, 20.0][i]
		_refused.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + SIZE.x / 9.0, 0), Vector2(x + SIZE.x / 18.0, drop)]),
			Color(0.88, 0.97, 1.0, 0.92))


func set_refusal(reason: String, p_frozen: bool = false) -> void:
	refusal = reason
	frozen = p_frozen
	(_reason.get_node("Text") as Label).text = reason
	var style := _plate(Color("1d5f8f") if frozen else Color("5c1512"))
	style.border_color = ICE if frozen else ThreatPanel.BAN_TRIM
	_reason.add_theme_stylebox_override("panel", style)
	_reason.reset_size()
	_refused.queue_redraw()
	_apply()


func set_toll(gold: int) -> void:
	toll = gold
	(_toll.get_node("Row/Value") as Label).text = "-%d" % gold
	_toll.reset_size()
	_apply()


## Call before set_short(), which fills in the cost.
func set_taxed(on: bool) -> void:
	taxed = on


func set_short(text: String) -> void:
	short = text
	(_banner.get_node("Text") as Label).text = text
	_banner.reset_size()
	if face != null:
		var side := 26.0
		_gem.size = Vector2.ONE * side
		_gem.position = face.cost_center() - _gem.size / 2.0
		(_gem.get_node("Cost") as Label).text = str(_face_info.get("cost", ""))
	_apply()


## A short sideways shake: this card can't be played.
func shake() -> void:
	if _shake != null:
		_shake.kill()
	_shake = create_tween()
	for x: float in [-9.0, 8.0, -6.0, 4.0, 0.0]:
		_shake.tween_property(face, "position:x", x, 0.05)
		_shake.parallel().tween_property(_short, "position:x", x, 0.05)
		_shake.parallel().tween_property(_refused, "position:x", x, 0.05)


func shaking() -> bool:
	return _shake != null and _shake.is_running()


## The card shown; redrawn only when something on it changed.
func set_face(info: Dictionary) -> void:
	if face != null and info == _face_info:
		return
	_face_info = info.duplicate()
	if face != null:
		if _live_number != null:
			face.remove_child(_live_number)
		remove_child(face)
		face.queue_free()
	face = CardFace.make(info, SIZE.x)
	face.name = "Face"
	add_child(face)
	move_child(face, _halo.get_index() + 1)
	_pass_mouse(face)
	if _live_number != null:
		face.add_live(_live_number)
	_place_count()
	_apply()


func info() -> Dictionary:
	return _face_info


## The damage a growing card does now; -1 takes the number away. It pops when it rose.
func set_live(value: int, base: int) -> void:
	if value == live and base == live_base:
		return
	var rose := live >= 0 and value > live
	live = value
	live_base = base
	if value < 0:
		if _live_number != null:
			_live_number.get_parent().remove_child(_live_number)
			_live_number.queue_free()
			_live_number = null
		_place_count()
		return
	var fresh := _live_number == null
	if fresh:
		_live_number = face.new_live_number()
		_live_number.set_glow(_live_glow)
	_live_number.show_value(value, base)
	if fresh:
		face.add_live(_live_number)
		_place_count()
	if rose:
		_live_number.pop()


func live_number() -> LiveNumber:
	return _live_number


## 0..1: the live number glows stronger and shakes a little.
func set_live_glow(strength: float) -> void:
	_live_glow = strength
	if _live_number != null:
		_live_number.set_glow(strength)


## The "x2" badge stands above the live number.
func _place_count() -> void:
	_count.position.y = 80.0 if _live_number == null else minf(80.0, _live_number.position.y - 30.0)


## What the large card shows.
func zoom_info() -> Dictionary:
	if live < 0:
		return _face_info
	var out := _face_info.duplicate()
	out["live"] = live
	out["live_base"] = live_base
	return out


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


## What playing the card does to the combo. Nothing is written above the card: one that
## breaks the combo glows red, a Detonate orange.
func set_outcome(kind: String) -> void:
	outcome = kind
	_apply()


func set_strip(top: String, bottom: String, color: Color) -> void:
	strip_top = top
	strip_bottom = bottom
	face.set_strip(top, bottom, color)


func set_dimmed(on: bool) -> void:
	dimmed = on
	_apply()


func set_state(p_filtered: bool, p_selected: bool, p_hovered: bool) -> void:
	filtered = p_filtered
	selected = p_selected
	is_hovered = p_hovered
	_apply()


func set_hot(on: bool) -> void:
	if on == hot:
		return
	hot = on
	_apply()


## A Detonate that is hot and can be played.
func lit() -> bool:
	return hot and type == CardData.ComboType.DETONATE and not dimmed and short == "" and not filtered


## 0 to 1 and back, the same for everything that is hot.
static func pulse() -> float:
	return 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU / HOT_SECONDS)


func _process(_delta: float) -> void:
	_shine()


func _shine() -> void:
	var beat := pulse()
	face.set_glow(HOT_COLOR, lerpf(0.75, 1.0, beat), lerpf(1.4, 2.2, beat))
	_halo.modulate.a = lerpf(0.45, 1.0, beat)
	_halo.position = face.position # It shakes with the card.


func _apply() -> void:
	if face == null:
		return
	face.set_dimmed(dimmed and (not is_hovered or short != "" or refusal != ""))
	_banner.visible = short != "" and is_hovered and refusal == ""
	_gem.visible = taxed or _banner.visible
	_short.visible = _gem.visible
	_refused.visible = refusal != ""
	_toll.visible = toll > 0 and refusal == ""
	if _banner.visible or refusal != "":
		face.show_strip(false)
	var shining := lit() and not selected
	set_process(shining)
	_halo.visible = shining
	if lit():
		face.modulate = HOT_FACE
	if shining:
		_shine()
	elif selected:
		face.set_glow(Color.WHITE, 1.0)
	elif refusal != "":
		face.set_glow(ICE, 0.9 if frozen else 0.0)
	elif outcome == "break":
		face.set_glow(BREAK_COLOR, 0.7)
	else:
		face.set_glow(DETONATE_COLOR, CALM_GLOW if type == CardData.ComboType.DETONATE else 0.0)
	modulate = Color(0.45, 0.45, 0.5) if filtered and not is_hovered else Color.WHITE


## Raised, the card also counts the strip under it, so it does not drop away from the pointer.
func _has_point(point: Vector2) -> bool:
	if Rect2(Vector2.ZERO, size).has_point(point):
		return true
	return is_hovered and point.x >= 0.0 and point.x <= size.x and point.y > 0.0 and position.y + point.y * scale.y <= 720.0


func covers_point(point: Vector2) -> bool:
	return _has_point(get_global_transform().affine_inverse() * point)


func _gui_input(event: InputEvent) -> void:
	if CardZoom.wants(event):
		accept_event()
		CardZoom.open_face(get_parent(), zoom_info())
		return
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
