class_name LevelUpPicker
extends Control
## Full-screen overlay: a card leveled up, pick one of three perks.
## Handles every pending level-up in RunState, then frees itself and emits `finished`.

signal finished


## Opens the picker on top of `parent` if a level-up is waiting. Returns it, or null.
static func open_if_pending(parent: Control, on_finished: Callable = Callable()) -> LevelUpPicker:
	if not RunState.has_pending_level_up():
		return null
	var picker := LevelUpPicker.new()
	if on_finished.is_valid():
		picker.finished.connect(on_finished)
	parent.add_child(picker)
	return picker


var _root: Control


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	var entry: Dictionary = RunState.pending_level_ups[0]
	var card: CardInstance = entry["card"]
	var options: Array[PerkData] = entry["options"]
	var column := UiKit.centered_column(_root, 18)
	var heading := UiKit.title("%s: level %d!" % [card.base_name(), card.level])
	column.add_child(heading)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	row.add_child(_hero_column(card) if card.data.kind == CardData.Kind.HERO else CardView.new().setup_instance(card, false))
	for i in options.size():
		row.add_child(_option_button(options[i], i))


## The hero with a chip per skill; hovering one tells what it does.
func _hero_column(card: CardInstance) -> Control:
	var column := VBoxContainer.new()
	column.name = "Hero"
	column.custom_minimum_size.x = 190
	column.add_theme_constant_override("separation", 3)
	var picture := PieceIcon.make_hero_picture(card.data, 112, 96, PieceIcon.is_hybrid(card), card.level)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(picture)
	var title := UiKit.heading(card.base_name(), 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	for of_part: bool in [false, true]:
		var skills := SkillInfo.of_card(card, of_part)
		if of_part and not skills.is_empty():
			var half := UiKit.label("+ %s" % card.part.display_name, 15, UiKit.MUTED)
			half.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			column.add_child(half)
		for info in skills:
			column.add_child(SkillInfo.chip(info))
	return column


func _option_button(perk: PerkData, index: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(220, 96)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_stylebox_override("normal", UiKit.panel_style(UiKit.BLUE_DARK, UiKit.ORANGE, 3))
	button.add_theme_stylebox_override("hover", UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.SAND, 4))
	button.add_theme_stylebox_override("pressed", UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.SAND, 4))
	button.pressed.connect(_pick.bind(index))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	box.add_theme_constant_override("separation", 6)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var name_label := UiKit.heading(perk.display_name, 20, UiKit.SAND)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	button.tooltip_text = perk.build_description()
	box.add_child(RulesText.create(perk.build_description(), RunState.pending_level_ups[0]["card"].data.element,
		180, 16, UiKit.INK, true))
	# Buttons don't grow with their children, so follow the text's height.
	var fit := func() -> void: button.custom_minimum_size.y = maxf(box.get_combined_minimum_size().y + 40, 96)
	box.minimum_size_changed.connect(fit)
	fit.call()
	return button


func _pick(index: int) -> void:
	RunState.choose_perk(index)
	if RunState.has_pending_level_up():
		_build()
		return
	finished.emit()
	queue_free()
