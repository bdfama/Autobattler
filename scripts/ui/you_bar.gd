class_name YouBar
extends Panel
## The player under the board: HP, block, statuses and mana. Click it for your stats and
## gear; gear can be dropped on it; it can be the target of a card.

signal clicked
signal highlight_changed(on: bool)

## Returns true if dragged `data` may be dropped here: func(data) -> bool.
var can_drop_check: Callable
var on_drop: Callable
const HP_HEIGHT := 17.0
const CHIP_SPACE := 3.0
const MORE_WIDTH := 26.0

## Counts as the bar for pointing and dropping (the PlayerFigure).
var twin: Control
var _label: Label
var _hp_text: Label
var _chips: Control
var _badges: Array = [] ## [status (-1 = Block), stacks] per chip, as last shown.
var _chip_room: float = 0.0
var _highlight: bool = false
var _hover: bool = false
var _hp: ProgressBar
var _mana: ChargeBlocks


func setup(bar_size: Vector2) -> YouBar:
	size = bar_size
	custom_minimum_size = bar_size
	var shown := PlayerClassData.you_name()
	tooltip_text = "%s: click for your stats and gear." % shown
	var left := 0.0 # Room taken by the portrait.
	var face := PortraitView.create_player(Vector2.ONE * (bar_size.y - 6.0))
	if face != null:
		face.position = Vector2(3, 3)
		add_child(face)
		left = bar_size.y - 2.0
	_set_border(UiKit.TRIM, 1)
	_label = UiKit.label("", 15, UiKit.INK)
	_label.position = Vector2(8 + left, 1)
	_label.text = PlayerClassData.you_name()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_chips = Control.new()
	_chips.name = "Statuses"
	_chips.position = Vector2(_label.position.x + _label.get_minimum_size().x + CHIP_SPACE, 2)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_room = bar_size.x - 4 - _chips.position.x
	add_child(_chips)
	_hp = ProgressBar.new()
	_hp.show_percentage = false
	_hp.position = Vector2(6 + left, 22)
	_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := TealTheme.bar_fill(Color("d23b3b"))
	_hp.add_theme_stylebox_override("fill", fill)
	add_child(_hp)
	_hp.size = Vector2(bar_size.x - 12 - left, HP_HEIGHT)
	_hp_text = UiKit.label("", 15, UiKit.INK)
	_hp_text.name = "Hp"
	_hp_text.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_hp_text.add_theme_constant_override("outline_size", 4)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.position = _hp.position
	_hp_text.size = _hp.size
	_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hp_text)
	_mana = ChargeBlocks.new()
	_mana.name = "Charge"
	_mana.position = Vector2(6 + left, bar_size.y - ChargeBlocks.HEIGHT - 2)
	_mana.size = Vector2(bar_size.x - 12 - left, ChargeBlocks.HEIGHT)
	_mana.visible = false
	add_child(_mana)
	return self


## HP on the bar; Block and `statuses` (UnitToken.badges_of) as icons with numbers, their
## names in the tooltips.
func show_hp(hp: int, max_hp: int, block: int, statuses: Dictionary = {}) -> void:
	_hp.max_value = max_hp
	_hp.value = hp
	_hp_text.text = "%s/%s" % [UiKit.number(hp), UiKit.number(max_hp)]
	var badges: Array = []
	if block > 0:
		badges.append([-1, block])
	for status: int in statuses:
		badges.append([status, statuses[status]])
	if badges != _badges:
		_badges = badges
		_show_badges()


static func badge_tip(status: int, stacks: int) -> String:
	return "Block %s" % UiKit.number(stacks) if status < 0 else UnitToken.status_label(status, stacks)


## As many chips as fit beside the name; the rest behind "+n", which names them.
func _show_badges() -> void:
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
	if total > _chip_room:
		total = MORE_WIDTH
		shown = 0
		while shown < chips.size() and total + chips[shown].size.x + CHIP_SPACE <= _chip_room:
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
		_mana.set_charge(maxi(roundi(float(max_mana) / GameRules.CHARGE_PER_TURN), 1), float(mana) / max_mana)


## True on the bar or its twin.
func covers(point: Vector2) -> bool:
	return get_global_rect().has_point(point) or (twin != null and twin.get_global_rect().has_point(point))


func set_highlight(on: bool) -> void:
	_highlight = on
	highlight_changed.emit(on)
	_show_border()


## A click here (or on the figure) would open You.
func set_hover(on: bool) -> void:
	if on == _hover:
		return
	_hover = on
	_show_border()
	if twin != null and twin.has_method(&"set_hover"):
		twin.set_hover(on)


func is_hovered() -> bool:
	return _hover


func _show_border() -> void:
	if _hover:
		_set_border(HoverOutline.COLOR, 3)
	else:
		_set_border(Color("ffe08a") if _highlight else UiKit.TRIM, 4 if _highlight else 1)


func pop(text: String, color: Color, font_size: int = 18) -> void:
	var number := UiKit.label(text, font_size, color)
	number.position = Vector2(randf_range(size.x * 0.45, size.x * 0.75), 2)
	number.z_index = 20
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.add_theme_color_override("font_outline_color", Color.BLACK)
	number.add_theme_constant_override("outline_size", 4)
	add_child(number)
	var tween := create_tween()
	tween.tween_property(number, "position:y", -30.0, 0.6)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.6)
	tween.tween_callback(number.queue_free)


func _set_border(color: Color, width: int) -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.BLUE_DARK, color, width))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		clicked.emit()


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and can_drop_check.is_valid() and can_drop_check.call(data)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	on_drop.call(data)
