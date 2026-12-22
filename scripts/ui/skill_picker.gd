class_name SkillPicker
extends Control
## Popup with every skill a hero can use at its level. From level 3 it picks 3 of 5; a merged
## hero picks 3 for each half.

signal changed

var hero: CardInstance
var _read_only: bool = false


static func open(parent: Control, p_hero: CardInstance, read_only: bool = false) -> SkillPicker:
	var popup := SkillPicker.new()
	popup.hero = p_hero
	popup._read_only = read_only
	parent.add_child(popup)
	return popup


func _ready() -> void:
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var column := UiKit.popup_column(self, 8)
	var heading := UiKit.heading("%s: skills at level %d" % [hero.data.display_name, hero.level], 26)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var choosing := HeroSkill.choices(hero.level).size() > HeroSkill.PICKS
	var hint := "Every full mana bar casts the next skill."
	if choosing and not _read_only:
		hint += " Click a skill to use it; the oldest choice drops out."
	elif not choosing:
		hint += " From level 3 you choose 3 of 5."
	column.add_child(_line(hint, UiKit.MUTED))
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 14)
	column.add_child(halves)
	halves.add_child(_half(false, choosing))
	if hero.part != null and hero.part.unit != null and hero.part.unit.hero_class != null:
		halves.add_child(_half(true, choosing))
	var next: PackedStringArray = []
	if hero.level < CardDB.rules.max_level:
		for index in HeroSkill.choices(hero.level + 1):
			next.append(hero.data.unit.skill_names[index])
		column.add_child(_line("Level %d replaces these with: %s" % [hero.level + 1, ", ".join(next)], UiKit.MUTED))
	var close := UiKit.button("Close", queue_free, 180)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


func _half(of_part: bool, choosing: bool) -> Control:
	var unit := hero.part.unit if of_part else hero.data.unit
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 6)
	title.add_child(HeroPanel.element_icon(unit.element, 20))
	title.add_child(UiKit.heading(unit.display_name, 18, RulesText.ELEMENT_TEXT[unit.element]))
	column.add_child(title)
	var active := hero.active_skills(of_part)
	var width := 590.0 if hero.part != null and hero.part.unit != null and hero.part.unit.hero_class != null else 660.0
	for index in HeroSkill.choices(hero.level):
		var used := active.has(index)
		var button := Button.new()
		button.name = "Skill%d%s" % [index, "p" if of_part else ""]
		button.custom_minimum_size = Vector2(width, 56)
		button.disabled = _read_only or not choosing
		var style := UiKit.panel_style(UiKit.DEEP_TEAL if used else UiKit.BLUE_DARK, UiKit.GOLD if used else UiKit.TEAL, 2)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, style)
		var description := HeroSkill.describe(unit, index, hero.level, unit.skill_power_at(hero.level))
		button.tooltip_text = description
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 0)
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		texts.offset_left = 22 # Clear of the frame.
		texts.offset_right = -22
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.add_child(UiKit.heading("%s%s" % [unit.skill_names[index], "  (in use)" if used else ""], 16,
			UiKit.GOLD if used else UiKit.INK))
		texts.add_child(RulesText.create(description, unit.element, width - 44, 15))
		button.add_child(texts)
		# Buttons don't grow with their children, so follow the text's height.
		var fit := func() -> void: button.custom_minimum_size.y = maxf(texts.get_combined_minimum_size().y + 24, 62)
		texts.minimum_size_changed.connect(fit)
		fit.call()
		button.pressed.connect(_pick.bind(index, of_part))
		column.add_child(button)
	return column


func _pick(index: int, of_part: bool) -> void:
	hero.pick_skill(index, of_part)
	changed.emit()
	_build.call_deferred()


func _line(text: String, color: Color) -> Label:
	var label := UiKit.label(text, 14, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(500, 0)
	return label


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
