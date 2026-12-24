class_name YouBar
extends Panel
## The player under the board: HP, block, statuses and mana. Click it for your stats and
## gear; gear can be dropped on it; it can be the target of a card.

signal clicked
signal highlight_changed(on: bool)

## Returns true if dragged `data` may be dropped here: func(data) -> bool.
var can_drop_check: Callable
var on_drop: Callable
## Counts as the bar for pointing and dropping (the PlayerFigure).
var twin: Control
var _label: Label
var _hp: ProgressBar
var _mana_back: ColorRect
var _mana: ColorRect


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
	_label.position = Vector2(8 + left, 3)
	_label.clip_text = true
	_label.size = Vector2(bar_size.x - 16 - left, 22)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_hp = ProgressBar.new()
	_hp.show_percentage = false
	_hp.position = Vector2(6 + left, 25)
	_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := TealTheme.bar_fill(Color("d23b3b"))
	_hp.add_theme_stylebox_override("fill", fill)
	add_child(_hp)
	_hp.size = Vector2(bar_size.x - 12 - left, 16)
	_mana_back = ColorRect.new()
	_mana_back.color = Color(0, 0, 0, 0.7)
	_mana_back.position = Vector2(6 + left, 42)
	_mana_back.size = Vector2(bar_size.x - 12 - left, 5)
	_mana_back.visible = false
	_mana_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_mana_back)
	_mana = ColorRect.new()
	_mana.color = Color("5ab4ff")
	_mana.size = Vector2(0, 5)
	_mana.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mana_back.add_child(_mana)
	return self


func show_hp(hp: int, max_hp: int, block: int, statuses: String) -> void:
	_hp.max_value = max_hp
	_hp.value = hp
	_label.text = "%s  %s/%s%s  %s" % [PlayerClassData.you_name(), UiKit.number(hp), UiKit.number(max_hp), "  Block %s" % UiKit.number(block) if block > 0 else "", statuses]


func set_mana(mana: int, max_mana: int) -> void:
	_mana_back.visible = max_mana > 0
	_mana.size.x = _mana_back.size.x * clampf(float(mana) / maxf(max_mana, 1), 0.0, 1.0)
	var count := maxi(roundi(float(max_mana) / GameRules.CHARGE_PER_TURN), 1)
	for cut in _mana_back.get_children().filter(func(c: Node) -> bool: return c != _mana):
		cut.free()
	for i in range(1, count):
		var cut := ColorRect.new()
		cut.color = Color.BLACK
		cut.position = Vector2(roundf(_mana_back.size.x * i / count) - 1, 0)
		cut.size = Vector2(3, 5)
		cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mana_back.add_child(cut)


## True on the bar or its twin.
func covers(point: Vector2) -> bool:
	return get_global_rect().has_point(point) or (twin != null and twin.get_global_rect().has_point(point))


func set_highlight(on: bool) -> void:
	highlight_changed.emit(on)
	_set_border(Color("ffe08a") if on else UiKit.TRIM, 4 if on else 1)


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
