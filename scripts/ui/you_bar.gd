class_name YouBar
extends Control
## You on the plate bottom left: the portrait in an arched brass frame with your HP in a red
## drop, a slim HP bar, your name, Block and statuses. Click it for your stats and gear; gear
## can be dropped on it; it can be the target of a card.

signal clicked
signal highlight_changed(on: bool)

const SIZE := Vector2(116, 130)
const FRAME := Rect2(6, 3, 100, 112)
const RISE := 36.0
const HP_AREA := Rect2(8, 120, 96, 7)
const HP_RED := Color("d23b3b")
const DROP := Vector2(98, 100) ## Middle of the round part of the drop.
const DROP_RADIUS := 19.0
const CHIP_SPACE := 3.0
const MORE_WIDTH := 26.0
const CHIPS_AT := Vector2(116, 6)
const CHIP_ROOM := 214.0
const SHAKE_SECONDS := 0.4
const BLINK_SECONDS := 0.9

## Returns true if dragged `data` may be dropped here: func(data) -> bool.
var can_drop_check: Callable
var on_drop: Callable
## Counts as the bar for pointing and dropping (the PlayerFigure).
var twin: Control
var _label: Label
var _hp_text: Label
var _chips: Control
var _badges: Array = [] ## [status (-1 = Block), stacks] per chip, as last shown.
var _highlight: bool = false
var _hover: bool = false
var _hp: ProgressBar
var _mana: ChargeBlocks
var _frame: Control
var _drop: Control
var _shields: BlockShields
var _shake: float = 0.0
var _losing: int = 0 ## HP about to be lost this turn.
var _blink: float = 0.0


func setup() -> YouBar:
	name = "You"
	position = PlateArt.YOU_AT
	size = SIZE
	custom_minimum_size = SIZE
	tooltip_text = "%s: click for your stats%s." % [PlayerClassData.you_name(),
		" and gear" if RunState.you != null and RunState.you.item_slots() > 0 else ""]
	_add_portrait()
	_hp = ProgressBar.new()
	_hp.show_percentage = false
	_hp.position = HP_AREA.position
	_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp.add_theme_stylebox_override("fill", TealTheme.bar_fill(HP_RED))
	_hp.custom_minimum_size = Vector2.ZERO
	add_child(_hp)
	_hp.size = HP_AREA.size
	_drop = _layer("Drop", _draw_drop)
	_hp_text = UiKit.heading("", 19, Color.WHITE)
	_hp_text.name = "Hp"
	_hp_text.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_hp_text.add_theme_constant_override("outline_size", 6)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.position = DROP - Vector2(24, 13)
	_hp_text.size = Vector2(48, 28)
	_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop.add_child(_hp_text)
	_label = UiKit.heading(PlayerClassData.you_name(), 17, UiKit.INK)
	_label.position = Vector2(124, 104)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_chips = Control.new()
	_chips.name = "Statuses"
	_chips.position = CHIPS_AT
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	_shields = BlockShields.new(3)
	_shields.position = CHIPS_AT + Vector2(0, -2)
	_shields.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_shields)
	_mana = ChargeBlocks.new()
	_mana.name = "Charge"
	_mana.position = Vector2(180, 111) # Right of your name.
	_mana.visible = false
	add_child(_mana)
	set_process(false)
	return self


func _add_portrait() -> void:
	var face := Control.new() # Its shape cuts the portrait to the arch.
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	face.draw.connect(func() -> void:
		face.draw_colored_polygon(PlateArt.arch(FRAME, RISE), PlateArt.WOOD_DARK))
	add_child(face)
	var picture := PortraitView.create_player(FRAME.size)
	if picture != null:
		picture.position = FRAME.position
		face.add_child(picture)
	_frame = _layer("Frame", _draw_frame)


func _layer(layer_name: String, painter: Callable) -> Control:
	var layer := Control.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(painter)
	add_child(layer)
	return layer


func _draw_frame() -> void:
	var color := PlateArt.BRASS
	if _hover:
		color = HoverOutline.COLOR
	elif _highlight:
		color = Color("ffe08a")
	PlateArt.rim(_frame, PlateArt.arch(FRAME, RISE), color, 9.0 if _highlight or _hover else 7.0)
	_frame.draw_circle(Vector2(FRAME.get_center().x, FRAME.position.y), 6.0, UiKit.OUTLINE)
	PlateArt.crystal(_frame, Vector2(FRAME.get_center().x, FRAME.position.y), Vector2(11, 13), 1.0, color)


func _draw_drop() -> void:
	var shape: PackedVector2Array = [DROP + Vector2(0, -DROP_RADIUS * 1.7)]
	for step in 17:
		shape.append(DROP + Vector2.from_angle(-PI * 0.2 + step * PI * 1.4 / 16.0) * DROP_RADIUS)
	_drop.draw_colored_polygon(shape, Color.WHITE if _shake > SHAKE_SECONDS * 0.6 else HP_RED.darkened(0.12))
	_drop.draw_circle(DROP + Vector2(-7, -6), 5.0, Color(1, 1, 1, 0.3))
	if _losing > 0 and _hp.value > 0:
		_draw_losing(shape)
	PlateArt.rim(_drop, shape, PlateArt.BRASS, 4.0)


## The share of your HP that is about to go, blinking: from the top of the drop and off the end of the bar.
func _draw_losing(shape: PackedVector2Array) -> void:
	var color := Color("ffe08a") if _blink < BLINK_SECONDS / 2.0 else Color("3d0b10")
	var share := clampf(_losing / _hp.value, 0.0, 1.0)
	var top := DROP.y - DROP_RADIUS * 1.7
	var band := Rect2(0, top, SIZE.x * 2.0, (DROP.y + DROP_RADIUS - top) * share)
	var cut := PackedVector2Array([band.position, Vector2(band.end.x, band.position.y), band.end, Vector2(band.position.x, band.end.y)])
	for part: PackedVector2Array in Geometry2D.intersect_polygons(shape, cut):
		_drop.draw_colored_polygon(part, color)
	var end := HP_AREA.size.x * _hp.value / _hp.max_value
	var length := end * share
	_drop.draw_rect(Rect2(HP_AREA.position + Vector2(end - length, 0), Vector2(length, HP_AREA.size.y)), color)


## The part of the drop and the bar that blinks; 0 stops it.
func show_danger(losing: int) -> void:
	if losing == _losing:
		return
	_losing = losing
	_blink = 0.0
	_drop.queue_redraw()
	if losing > 0:
		set_process(true)


func losing() -> int:
	return _losing


## HP in the drop and on the bar; Block and `statuses` (UnitToken.badges_of) as icons with
## numbers or shields, their names in the tooltips.
func show_hp(hp: int, max_hp: int, block: int, statuses: Dictionary = {}, shield: int = 0) -> void:
	if _hp_text.text != "" and hp < _hp.value:
		_shake = SHAKE_SECONDS
		set_process(true)
	_hp.max_value = max_hp
	_hp.value = hp
	_hp_text.text = UiKit.number(hp)
	_drop.tooltip_text = "%s/%s HP" % [UiKit.number(hp), UiKit.number(max_hp)]
	_shields.set_count(block if BlockShields.block_is_hits else 0)
	var badges: Array = []
	if shield > 0:
		badges.append([ShieldLook.BADGE, shield])
	if block > 0 and not BlockShields.block_is_hits:
		badges.append([-1, block])
	for status: int in statuses:
		badges.append([status, statuses[status]])
	var left := _shields.row_size().x + 8.0 if _shields.count > 0 else 0.0
	if badges != _badges or _chips.position.x != CHIPS_AT.x + left:
		_badges = badges
		_chips.position.x = CHIPS_AT.x + left
		_show_badges(CHIP_ROOM - left)


## True while the drop shakes from a hit.
func hurting() -> bool:
	return _shake > 0.0


func advance(delta: float) -> void:
	_shake = maxf(_shake - delta, 0.0)
	_drop.position.x = roundf(sin(_shake * 70.0) * 5.0 * (_shake / SHAKE_SECONDS))
	_blink = fmod(_blink + delta, BLINK_SECONDS)
	_drop.queue_redraw()
	set_process(_shake > 0.0 or _losing > 0)


func _process(delta: float) -> void:
	advance(delta)


static func badge_tip(status: int, stacks: int) -> String:
	if status == ShieldLook.BADGE:
		return ShieldLook.tip(stacks)
	return "Block %s" % UiKit.number(stacks) if status < 0 else UnitToken.status_label(status, stacks)


## As many chips as fit in `room`; the rest behind "+n", which names them.
func _show_badges(room: float) -> void:
	for child in _chips.get_children():
		_chips.remove_child(child)
		child.queue_free()
	var chips: Array[Control] = []
	var total := 0.0
	for badge: Array in _badges:
		var chip := UnitToken._status_chip(badge[0], badge[1])
		chip.tooltip_text = badge_tip(badge[0], badge[1])
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chips.append(chip)
		total += chip.size.x + CHIP_SPACE
	var shown := chips.size()
	if total > room:
		total = MORE_WIDTH
		shown = 0
		while shown < chips.size() and total + chips[shown].size.x + CHIP_SPACE <= room:
			total += chips[shown].size.x + CHIP_SPACE
			shown += 1
	var left := 0.0
	for i in shown:
		chips[i].position = Vector2(left, 0)
		left += chips[i].size.x + CHIP_SPACE
		_chips.add_child(chips[i])
	if shown == chips.size():
		return
	var rest: PackedStringArray = []
	for i in range(shown, chips.size()):
		rest.append(badge_tip(_badges[i][0], _badges[i][1]))
		chips[i].free()
	var more := UiKit.label("+%d" % rest.size(), 15, UiKit.GOLD)
	more.name = "More"
	more.position = Vector2(left, -2)
	more.tooltip_text = "\n".join(rest)
	more.mouse_filter = Control.MOUSE_FILTER_PASS
	_chips.add_child(more)


func set_mana(mana: int, max_mana: int) -> void:
	_mana.visible = max_mana > 0
	if max_mana > 0:
		_mana.size = Vector2(66, ChargeBlocks.HEIGHT)
		_mana.set_charge(maxi(roundi(float(max_mana) / GameRules.CHARGE_PER_TURN), 1), float(mana) / max_mana)


## True on the plate portrait or its twin.
func covers(point: Vector2) -> bool:
	return get_global_rect().has_point(point) or (twin != null and twin.get_global_rect().has_point(point))


func set_highlight(on: bool) -> void:
	_highlight = on
	highlight_changed.emit(on)
	_frame.queue_redraw()


## A click here (or on the figure) would open You.
func set_hover(on: bool) -> void:
	if on == _hover:
		return
	_hover = on
	_frame.queue_redraw()
	if twin != null and twin.has_method(&"set_hover"):
		twin.set_hover(on)


func is_hovered() -> bool:
	return _hover


func pop(text: String, color: Color, font_size: int = 18) -> void:
	var number := UiKit.label(text, font_size, color)
	number.position = Vector2(randf_range(size.x * 0.25, size.x * 0.65), 30)
	number.z_index = 20
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.add_theme_color_override("font_outline_color", Color.BLACK)
	number.add_theme_constant_override("outline_size", 4)
	add_child(number)
	var tween := create_tween()
	tween.tween_property(number, "position:y", -2.0, 0.6)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.6)
	tween.tween_callback(number.queue_free)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		clicked.emit()


## No tooltip over the figure or plate while a held card can go on You.
func _get_tooltip(_at_position: Vector2) -> String:
	return "" if _highlight else tooltip_text


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and can_drop_check.is_valid() and can_drop_check.call(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	on_drop.call(data)
