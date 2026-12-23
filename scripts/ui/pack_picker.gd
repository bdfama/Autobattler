class_name PackPicker
extends Control
## Full-screen overlay: an opened surprise pack. Its cards pop up one after another; click
## one to take it, or skip. Emits `finished` with what was gained ("" when skipped), then
## frees itself.

signal finished(message: String)

## Seconds between two cards popping up.
const POP_GAP := 0.18
const TITLES := {&"heroes": "Hero pack", &"cards": "Spell pack", &"charms": "Charm pack"}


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
