class_name ElementsHelp
extends Control
## Popup with the element wheel and the reactions.


static func open(parent: Control) -> void:
	parent.add_child(ElementsHelp.new())


func _ready() -> void:
	var rules := CardDB.rules
	var column := UiKit.popup_column(self, 8)
	var heading := UiKit.heading("Elements", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var wheel := HBoxContainer.new()
	wheel.alignment = BoxContainer.ALIGNMENT_CENTER
	wheel.add_theme_constant_override("separation", 10)
	column.add_child(wheel)
	for element: CardData.Element in [CardData.Element.FIRE, CardData.Element.NATURE, CardData.Element.WATER, CardData.Element.FIRE]:
		if wheel.get_child_count() > 0:
			wheel.add_child(UiKit.label(">", 22, UiKit.MUTED))
		wheel.add_child(_element(element, 22))
	column.add_child(_line("Strong against the next one: x%s damage. The other way round: x%s." % [
		_number(rules.element_strong), _number(rules.element_weak)]))
	column.add_child(_line("Shadow: x%s damage against every other element, and takes x%s from them." % [
		_number(rules.shadow_factor), _number(rules.shadow_factor)]))
	column.add_child(_line("Light: x%s damage against Shadow, normal against the rest." % _number(rules.element_strong)))
	column.add_child(HSeparator.new())
	column.add_child(_line("Your elemental damage marks an enemy (colored dot). Hit a marked enemy with another element to set off a reaction at %d%% strength:" % int(round(rules.reaction_power * 100))))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for combo: SkillComboData in BattleSim.combos:
		var pair := HBoxContainer.new()
		pair.add_child(_element(combo.element_a, 15))
		pair.add_child(UiKit.label("+", 15, UiKit.MUTED))
		pair.add_child(_element(combo.element_b, 15))
		grid.add_child(pair)
		grid.add_child(UiKit.label(combo.display_name, 15, UiKit.GOLD))
		var text := RulesText.create(combo.build_description(1), CardData.Element.NEUTRAL, 600, 15)
		text.tooltip_text = combo.build_description(1)
		text.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(text)
	var close := UiKit.button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


## The element's icon with its name: this popup teaches which is which.
func _element(element: CardData.Element, font_size: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(HeroPanel.element_icon(element, font_size + 2))
	row.add_child(UiKit.heading(CardData.element_name(element), font_size, RulesText.ELEMENT_TEXT[element]))
	return row


func _line(text: String) -> RichTextLabel:
	var label := RulesText.create(text, CardData.Element.NEUTRAL, 860, 16, UiKit.INK, true)
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label.tooltip_text = text
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	return label


func _number(value: float) -> String:
	return str(snappedf(value, 0.01))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
