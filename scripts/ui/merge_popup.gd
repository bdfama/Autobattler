class_name MergePopup
extends Control
## Confirm merging two heroes or fusing two skills: the two pieces, the result and, for
## heroes, which one stays. Changes nothing itself; emits `confirmed`.

signal confirmed(keep: CardInstance, other: CardInstance)

var keep: CardInstance
var other: CardInstance
## Set for two heroes on the board: swaps their places instead of merging.
var on_swap: Callable


func setup(p_keep: CardInstance, p_other: CardInstance) -> MergePopup:
	keep = p_keep
	other = p_other
	return self


func _ready() -> void:
	_build()


func _is_hero() -> bool:
	return keep.data.kind == CardData.Kind.HERO


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var column := UiKit.popup_column(self)
	var preview := RunState.merge_preview(keep, other)
	var heading := UiKit.heading("Merge heroes?" if _is_hero() else "Fuse skills?", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	row.add_child(_piece_column("Stays" if _is_hero() else "First skill", keep, false))
	row.add_child(_sign("+"))
	row.add_child(_piece_column("Merges in" if _is_hero() else "Second skill", other, false))
	row.add_child(_sign("="))
	row.add_child(_piece_column("Result", preview, true))
	if _is_hero():
		var choice := HBoxContainer.new()
		choice.alignment = BoxContainer.ALIGNMENT_CENTER
		choice.add_theme_constant_override("separation", 10)
		column.add_child(choice)
		var first := keep if keep.uid < other.uid else other
		var second := other if first == keep else keep
		for hero: CardInstance in [first, second]:
			var button := UiKit.button("Keep %s (%s)" % [hero.data.display_name, hero.origin_name()], _keep.bind(hero), 260)
			button.toggle_mode = true
			button.button_pressed = hero == keep
			if hero == keep:
				button.add_theme_stylebox_override("pressed", UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.GOLD, 3))
			choice.add_child(button)
		var note := UiKit.label("The other hero leaves your team; its skills go back to the bag.", 14, UiKit.MUTED)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(note)
	var warning := UiKit.label("This can't be undone.", 16, Color("ff8a8a"))
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(warning)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	column.add_child(buttons)
	buttons.add_child(UiKit.primary_button("Merge", func() -> void:
		queue_free()
		confirmed.emit(keep, other), 180))
	if on_swap.is_valid():
		buttons.add_child(UiKit.button("Swap places", func() -> void:
			queue_free()
			on_swap.call(), 180))
	buttons.add_child(UiKit.button("Cancel", queue_free, 180))


func _keep(hero: CardInstance) -> void:
	if hero != keep:
		other = keep
		keep = hero
	_build.call_deferred()


func _piece_column(heading: String, piece: CardInstance, result: bool) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(420 if result else 280, 0)
	column.add_theme_constant_override("separation", 4)
	column.add_child(_centered(heading, 14, UiKit.MUTED))
	var icon := PieceIcon.new().setup(piece)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(icon)
	var title := _wrapped(piece.get_display_name(), 17, UiKit.GOLD, column.custom_minimum_size.x)
	title.add_theme_font_override("font", UiKit.heading_font())
	column.add_child(title)
	var line := "Level %d" % piece.level
	if _is_hero():
		line += " · %s" % piece.origin_name()
	column.add_child(_centered(line, 13, UiKit.INK))
	if result and _is_hero():
		var unit := RunState.preview_unit(piece)
		column.add_child(_centered("HP %d · Attack %d · %d gear slot%s" % [unit.max_hp, unit.attack,
			piece.item_slots(), "" if piece.item_slots() == 1 else "s"], 13, UiKit.SAND))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(column.custom_minimum_size.x, 224)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var plain := "\n".join(HeroPanel.hero_lines(piece)) if _is_hero() else piece.get_description()
	var text := RulesText.create(plain, piece.data.element, column.custom_minimum_size.x - 8, 15, UiKit.INK, true, true)
	text.tooltip_text = plain
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(text)
	column.add_child(scroll)
	return column


func _sign(text: String) -> Label:
	var label := UiKit.label(text, 34, UiKit.GOLD)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _centered(text: String, font_size: int, color: Color) -> Label:
	var label := UiKit.label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _wrapped(text: String, font_size: int, color: Color, width: float) -> Label:
	var label := _centered(text, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(width, 0)
	return label


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
