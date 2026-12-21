class_name CardView
extends PanelContainer
## Placeholder card visual (2x the 96x144 card template).
## Replace with the Aseprite card frame later; the layout stays the same.

signal pressed

const CARD_SIZE := Vector2(192, 288)

var card_data: CardData
var level: int = 0
var interactive: bool = true


func setup(p_card: CardData, p_level: int = 0, p_interactive: bool = true) -> CardView:
	card_data = p_card
	level = p_level
	interactive = p_interactive
	_build()
	return self


func _build() -> void:
	for child in get_children():
		child.queue_free()
	custom_minimum_size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	var element_color := UiKit.element_color(card_data.element)
	add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.BLUE, UiKit.GOLD, 4))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	var cost := UiKit.label(str(card_data.cost), 22, UiKit.GOLD)
	cost.custom_minimum_size = Vector2(26, 0)
	top.add_child(cost)
	var name_label := UiKit.label(card_data.display_name + "+".repeat(level), 17, UiKit.INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	top.add_child(name_label)

	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(0, 104)
	art_frame.add_theme_stylebox_override("panel", UiKit.panel_style(element_color.darkened(0.35), element_color, 2))
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(art_frame)
	if card_data.art != null:
		var art := TextureRect.new()
		art.texture = card_data.art
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art_frame.add_child(art)
	else:
		var placeholder := UiKit.label(CardData.element_name(card_data.element), 16, element_color.lightened(0.4))
		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		art_frame.add_child(placeholder)

	var text := UiKit.label(card_data.build_description(level), 14, UiKit.INK)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(text)

	var footer := UiKit.label("%s · %s" % [CardData.element_name(card_data.element), CardData.rarity_name(card_data.rarity)], 12, UiKit.MUTED)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(footer)

	if interactive:
		mouse_entered.connect(func() -> void: modulate = Color(1.15, 1.15, 1.15))
		mouse_exited.connect(func() -> void: modulate = Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()
