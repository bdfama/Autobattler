class_name ElementsHelp
extends Control
## Popup with the element wheel and the reactions.


static func open(parent: Control) -> void:
	parent.add_child(ElementsHelp.new())


func _ready() -> void:
	var rules := CardDB.rules
	var column := UiKit.popup_column(self, 8)
	var heading := UiKit.title("Elements")
	heading.add_theme_font_size_override("font_size", UiKit.font_size(30))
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
		_number(rules.shadow_factor), _number(rules.shadow_factor)], UiKit.ELEMENT_COLORS[CardData.Element.SHADOW].lightened(0.4)))
	column.add_child(_line("Light: x%s damage against Shadow, normal against the rest." % _number(rules.element_strong),
		UiKit.ELEMENT_COLORS[CardData.Element.LIGHT].lightened(0.3)))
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
		var text := UiKit.label(combo.build_description(1), 14, UiKit.INK)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(600, 0)
		grid.add_child(text)
	var close := UiKit.button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


func _element(element: CardData.Element, font_size: int) -> Label:
	return UiKit.label(CardData.element_name(element), font_size, UiKit.element_color(element).lightened(0.25))


func _line(text: String, color: Color = UiKit.INK) -> Label:
	var label := UiKit.label(text, 15, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(860, 0)
	return label


func _number(value: float) -> String:
	return str(snappedf(value, 0.01))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
