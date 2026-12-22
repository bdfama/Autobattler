class_name ElementsHelp
extends Control
## Popup with the element wheel and the reactions, as icons and numbers; sentences are tooltips.


static func open(parent: Control) -> void:
	parent.add_child(ElementsHelp.new())


func _ready() -> void:
	var rules := CardDB.rules
	var column := UiKit.popup_column(self, 12)
	var heading := UiKit.heading("Elements", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var boxes := HBoxContainer.new()
	boxes.alignment = BoxContainer.ALIGNMENT_CENTER
	boxes.add_theme_constant_override("separation", 12)
	column.add_child(boxes)
	var fire := CardData.Element.FIRE
	var strong := _number(rules.element_strong)
	var shadow := _number(rules.shadow_factor)
	_wheel(boxes, [fire, CardData.Element.NATURE, CardData.Element.WATER, fire], "", [["up", strong], ["down", _number(rules.element_weak)]],
		"Strong against the next one: x%s damage. The other way round: x%s." % [strong, _number(rules.element_weak)])
	_wheel(boxes, [CardData.Element.SHADOW], "all others", [["up", shadow], ["down", shadow]],
		"Shadow deals x%s damage to every other element, and takes x%s from them." % [shadow, shadow])
	_wheel(boxes, [CardData.Element.LIGHT, CardData.Element.SHADOW], "", [["up", strong]],
		"Light deals x%s damage to Shadow, and normal damage to the rest." % strong)

	var how := UiKit.label("Hit a marked enemy with another element for a reaction", 16, UiKit.MUTED)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	how.mouse_filter = Control.MOUSE_FILTER_PASS
	how.tooltip_text = "Elemental damage marks an enemy with a colored dot.\nThe numbers are for a level 1 hero, before its bonuses and the enemy's resists."
	column.add_child(how)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for combo: SkillComboData in BattleSim.combos:
		grid.add_child(_reaction(in_fight(combo)))
	var close := UiKit.button("Close", queue_free)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


## The combo with the amounts it has as a reaction at level 1. The scaling and rounding are
## those of the fight itself (BattleSim._scaled).
static func in_fight(combo: SkillComboData) -> SkillComboData:
	var sim := RunState._preview_sim([], 1)
	sim._reacting = true
	var copy: SkillComboData = combo.duplicate()
	var effects: Array[Effect] = []
	for effect in combo.effects:
		if effect == null:
			continue
		var scaled: Effect = effect.duplicate()
		for field: StringName in [&"amount", &"stacks"]:
			if field in scaled:
				scaled.set(field, sim._scaled(scaled.get(field)))
		effects.append(scaled)
	copy.effects = effects
	return copy


## Elements with arrows between them (strong against the next) and the damage factors.
func _wheel(parent: Control, elements: Array, last: String, factors: Array, tip: String) -> void:
	var panel := _strip(tip)
	panel.size_flags_vertical = Control.SIZE_FILL
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	for i in elements.size():
		if i > 0:
			row.add_child(_arrow())
		row.add_child(_element(elements[i]))
	if last != "":
		row.add_child(_arrow())
		var rest := UiKit.heading(last, 16, UiKit.INK)
		rest.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rest)
	var numbers := HBoxContainer.new()
	numbers.alignment = BoxContainer.ALIGNMENT_CENTER
	numbers.add_theme_constant_override("separation", 18)
	numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(numbers)
	for factor: Array in factors:
		numbers.add_child(UiKit.stat(factor[0], "x" + factor[1], 18, UiKit.BETTER if factor[0] == "up" else UiKit.WORSE))


func _arrow() -> Label:
	var label := UiKit.heading("→", 22, UiKit.MUTED)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## The element's icon with its name: this popup teaches which is which.
func _element(element: CardData.Element) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := HeroPanel.element_icon(element, 44)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	var title := UiKit.heading(CardData.element_name(element), 15, RulesText.ELEMENT_TEXT[element])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	return box


func _reaction(combo: SkillComboData) -> Control:
	var panel := _strip("%s: %s" % [combo.display_name, combo.build_description(1)])
	panel.name = "Reaction_%s" % combo.id
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	row.add_child(HeroPanel.element_icon(combo.element_a, 22))
	row.add_child(EffectIcons.words("+", 15, UiKit.MUTED))
	row.add_child(HeroPanel.element_icon(combo.element_b, 22))
	var title := UiKit.heading(combo.display_name, 15, UiKit.GOLD)
	title.custom_minimum_size = Vector2(118, 0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title)
	row.add_child(EffectIcons.row(EffectIcons.of_effects(combo.effects, 1, combo.element_a)))
	return panel


func _strip(tip: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiKit.INSET, 0.8)
	style.set_content_margin_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	panel.add_theme_stylebox_override("panel", style)
	panel.tooltip_text = tip
	return panel


func _number(value: float) -> String:
	return str(snappedf(value, 0.01))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
