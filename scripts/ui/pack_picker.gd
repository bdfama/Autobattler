class_name PackPicker
extends Control
## Full-screen overlay: an opened surprise pack. Its cards pop up one after another; a
## click shows one up close with "Take", or skip. Emits `finished` with what was gained ("" when skipped), then
## frees itself.

signal finished(message: String)

## Seconds between two cards popping up.
const POP_GAP := 0.18
const TITLES := {&"heroes": "Hero pack", &"cards": "Spell pack", &"charms": "Charm pack", &"recipes": "Recipe pack"}


var _kind: StringName
var _cards: Array[CardData] = []
var _taken: bool = false
## func(index: int) -> String, "" = refused. Default: RunState.acquire.
var take: Callable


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
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	foot.add_child(TeamScreen.deck_button(self))
	foot.add_child(skip)
	column.add_child(foot)


func _card_slot(index: int) -> Control:
	var card := _cards[index]
	var level := RunState.level_after_acquire(card)
	var origin := RunState.offered_origin(card)
	var tile := OfferTile.for_card(card, level, origin)
	tile.pressed.connect(func() -> void:
		OfferPopup.open_reward(self, OfferPopup.card_info(card, level, origin), _take.bind(index)))
	return OfferTile.slot(tile, "PackCard_%d" % index, card.display_name, OfferPopup.kind_word(card))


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
	var message: String = take.call(index) if take.is_valid() else RunState.acquire(_cards[index])
	if take.is_valid() and message == "":
		return
	Sfx.play("coin")
	_finish(message)


func _finish(message: String) -> void:
	if _taken:
		return
	_taken = true
	finished.emit(message)
	queue_free()
