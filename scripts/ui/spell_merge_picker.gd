class_name SpellMergePicker
extends Control
## Merge two spells (RunState.merge_spells, only for a Player that can): click one, then another;
## below them the result, and "Merge". Spells that can't be merged with the first are dim.

signal merged

var first: CardInstance
var second: CardInstance
var _grid: GridContainer
var _result: HBoxContainer


static func open(host: Control, on_merged: Callable = Callable()) -> SpellMergePicker:
	var picker := SpellMergePicker.new()
	picker.name = "SpellMergePicker"
	if on_merged.is_valid():
		picker.merged.connect(on_merged)
	host.add_child(picker)
	return picker


## Whether there are two spells to merge at all, also when this fight's merge is used.
static func possible() -> bool:
	var cards := RunState.draw_pile()
	return cards.any(func(a: CardInstance) -> bool:
		return cards.any(func(b: CardInstance) -> bool: return RunState.are_mergeable_spells(a, b)))


static func _has_partner(card: CardInstance, cards: Array[CardInstance]) -> bool:
	return cards.any(func(b: CardInstance) -> bool: return RunState.can_merge_spells(card, b))


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	row.add_child(left)
	left.add_child(UiKit.title("Merge two spells"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	_result = HBoxContainer.new()
	_result.custom_minimum_size.x = 260
	row.add_child(_result)
	_refresh()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func pick(card: CardInstance) -> void:
	if card == first:
		first = second
		second = null
	elif card == second:
		second = null
	elif first == null:
		first = card
	elif RunState.can_merge_spells(first, card):
		second = card
	Sfx.play("card")
	_refresh()


func confirm() -> void:
	if first == null or second == null:
		return
	RunState.merge_spells(first, second)
	Sfx.play("reaction")
	var host := get_parent() as Control
	merged.emit()
	queue_free()
	LevelUpPicker.open_if_pending(host, func() -> void: merged.emit())


func _refresh() -> void:
	for child in _grid.get_children() + _result.get_children():
		child.get_parent().remove_child(child)
		child.queue_free()
	var cards := RunState.draw_pile()
	for card in cards:
		if not _has_partner(card, cards):
			continue
		var view := CardView.new().setup_instance(card, true)
		view.name = "Spell_%d" % card.uid
		view.pressed.connect(pick.bind(card))
		if card == first or card == second:
			view.modulate = Color(1.25, 1.2, 0.9)
		elif second != null or (first != null and not RunState.can_merge_spells(first, card)):
			view.modulate = Color(0.45, 0.45, 0.5)
		_grid.add_child(view)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 12)
	_result.add_child(side)
	var result := RunState.spell_merge_preview(first, second) if first != null and second != null else null
	if result != null:
		var view := CardView.new().setup_instance(result, false)
		view.name = "Result"
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		side.add_child(view)
		var text := RulesText.create(result.get_description(), result.data.element, 250, 15)
		side.add_child(text)
		var go := UiKit.primary_button("Merge", confirm, 200)
		go.name = "Confirm"
		go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		side.add_child(go)
	else:
		var hint := UiKit.label("Pick a spell." if first == null else "Pick a second spell.", 18, UiKit.MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(hint)
	var close := UiKit.button("Close", queue_free, 200)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(close)
