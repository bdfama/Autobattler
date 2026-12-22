class_name PackPicker
extends Control
## Full-screen overlay: an opened surprise pack. Its cards pop up one after another; click
## one to take it, or skip. Emits `finished` with what was gained ("" when skipped), then
## frees itself.

signal finished(message: String)

## Seconds between two cards popping up.
const POP_GAP := 0.18
const TITLES := {&"heroes": "Hero pack", &"cards": "Spell pack", &"charms": "Charm pack"}


## The sealed pack: its picture on a slow glow with a few twinkles. A click opens it.
class PackArt extends Control:
	signal pressed

	const PICTURE := "res://art/ui/pack_%s.png"
	const GLOWS := {&"heroes": Color("5fc4b0"), &"cards": Color("f0a040"), &"charms": Color("b48cff")}
	## Twinkle places around the picture, each with its own moment.
	const TWINKLES: Array[Vector3] = [Vector3(-50, -46, 0.0), Vector3(52, -18, 0.9), Vector3(-44, 40, 1.7),
		Vector3(46, 52, 0.4), Vector3(30, -62, 1.3)]

	var kind: StringName = &"heroes"
	var _time: float = 0.0
	var _picture: Texture2D

	func setup(p_kind: StringName) -> PackArt:
		kind = p_kind
		_picture = load(PICTURE % kind)
		custom_minimum_size = Vector2(120, 156)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		return self

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
				and Rect2(Vector2.ZERO, size).has_point(click.position):
			pressed.emit()

	func _draw() -> void:
		var middle := (size / 2.0).floor()
		var pulse := 0.5 + 0.5 * sin(_time * 2.4)
		var glow: Color = GLOWS[kind]
		for i in 5:
			draw_circle(middle, 74.0 - i * 9.0 + pulse * 3.0, Color(glow, 0.035 + 0.02 * pulse))
		var drawn := _picture.get_size() * 3.0
		var at := middle - drawn / 2.0 + Vector2(0, roundf(sin(_time * 1.7) * 3.0))
		draw_texture_rect(_picture, Rect2(at.round(), drawn), false)
		for twinkle: Vector3 in TWINKLES:
			var shine := maxf(0.0, sin(_time * 2.2 + twinkle.z * 3.0))
			if shine < 0.3:
				continue
			var spot := middle + Vector2(twinkle.x, twinkle.y)
			var arm := roundf(shine * 3.0) * 2.0
			var color := Color(UiKit.TRIM_LIGHT, shine)
			draw_rect(Rect2(spot - Vector2(1, arm + 1), Vector2(2, arm * 2 + 2)), color)
			draw_rect(Rect2(spot - Vector2(arm + 1, 1), Vector2(arm * 2 + 2, 2)), color)


var _kind: StringName
var _cards: Array[CardData] = []
var _taken: bool = false


func setup(kind: StringName, cards: Array[CardData]) -> PackPicker:
	_kind = kind
	_cards = cards
	name = "PackPicker"
	return self


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var column := UiKit.centered_column(self, 22)
	var heading := UiKit.title(TITLES[_kind])
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	column.add_child(row)
	for i in _cards.size():
		var slot := _card_slot(i)
		row.add_child(slot)
		_pop(slot, i)
	var skip := UiKit.button("Skip", _finish.bind(""), 140)
	skip.name = "Skip"
	skip.tooltip_text = "Take nothing"
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(skip)


func _card_slot(index: int) -> Control:
	var card := _cards[index]
	var level := RunState.level_after_acquire(card)
	var shown := mini(level, RunState.rules.max_level)
	var graded := UiKit.has_rarity(card)
	var rim := UiKit.rarity_color(card.rarity) if graded else UiKit.TRIM
	var slot := PanelContainer.new()
	slot.name = "PackCard_%d" % index
	var style := UiKit.panel_style(UiKit.PANEL, rim, 3)
	style.set_content_margin_all(16)
	slot.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	slot.add_child(column)
	var view: CardView
	var origin := RunState.offered_origin(card)
	if origin != CardInstance.Origin.NONE:
		var offered := CardInstance.new(card, shown)
		offered.origin = origin
		view = CardView.new().setup_instance(offered, true) # Draws the origin badge.
	else:
		view = CardView.new().setup(card, shown, true)
	view.name = "Card"
	view.pressed.connect(_take.bind(index))
	column.add_child(view)
	var foot := HBoxContainer.new()
	foot.name = "Foot"
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.custom_minimum_size.y = 24
	foot.add_theme_constant_override("separation", 16)
	column.add_child(foot)
	if graded:
		foot.add_child(UiKit.rarity_tag(card.rarity, 16, 16))
	if level > 1:
		var up := UiKit.heading("→ Lv %d" % shown, 17, UiKit.BETTER)
		up.name = "LevelUp"
		foot.add_child(up)
	return slot


## The card appears with a small bounce. Only looks: it can be clicked right away.
func _pop(slot: Control, index: int) -> void:
	slot.modulate.a = 0.0
	var tween := slot.create_tween()
	tween.tween_interval(0.1 + POP_GAP * index)
	tween.tween_callback(func() -> void:
		slot.pivot_offset = slot.size / 2.0
		Sfx.play("card", 1.0 + 0.12 * index))
	tween.tween_property(slot, "scale", Vector2.ONE, 0.28).from(Vector2(0.4, 0.4)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(slot, "modulate:a", 1.0, 0.14)


func _take(index: int) -> void:
	if _taken:
		return
	Sfx.play("coin")
	_finish(RunState.acquire(_cards[index]))


func _finish(message: String) -> void:
	if _taken:
		return
	_taken = true
	finished.emit(message)
	queue_free()
