class_name SkillPicker
extends Control
## Popup with every skill a hero can use at its level. From level 3 one is a Detonate
## you choose, next to 2 others; a merged hero always has one. It also has all skills of the other half,
## which go on and off, and shows its fusion skill on top.

signal changed

const KIT_HEIGHT := 500.0 ## The most the list of a kit takes; more scrolls.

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
	var heading := UiKit.heading("%s Lv%d" % [hero.data.display_name, hero.level], 26)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	if hero.uses_kit():
		_build_kit(column)
		return
	var merged := hero.part != null and hero.part.unit != null and hero.part.unit.hero_class != null
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	heading.tooltip_text = "Every full skill bar casts the next skill. From level 3 you choose a Detonate and 2 others."
	var fusion := SkillInfo.of_fusion(hero)
	if not fusion.is_empty():
		var box := SkillInfo.fusion_box(fusion, 660.0)
		box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.tooltip_text = "Cast first in every fight."
		column.add_child(box)
	if hero.has_detonate():
		column.add_child(_detonates())
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 14)
	column.add_child(halves)
	halves.add_child(_half(false))
	if merged:
		halves.add_child(_half(true))
	if hero.level < RunState.max_level_of(hero.data):
		var next := HBoxContainer.new()
		next.name = "Next"
		next.alignment = BoxContainer.ALIGNMENT_CENTER
		next.add_theme_constant_override("separation", 6)
		next.add_child(UiKit.label("Level %d:" % (hero.level + 1), 15, UiKit.MUTED))
		var unit := hero.data.unit
		for index in HeroSkill.choices(hero.level + 1):
			next.add_child(SkillInfo.chip(SkillInfo.make(unit.skill_names[index], HeroSkill.describe(unit, index,
				hero.level + 1, unit.skill_power_at(hero.level + 1)), unit.element, HeroSkill.charge_turns(index))))
		column.add_child(next)
	var close := UiKit.button("Close", queue_free, 180)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


## Everything a hero with its own CARDs does, now and at the next levels.
func _build_kit(column: Control) -> void:
	var line := HeroStatBlock.grid(HeroStats.of(hero, CardDB.rules), 6, 16)
	line.name = "Stats"
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(line)
	# The ULTIMATEs and the rest scroll when a hero has more than fits the screen.
	var scroll := ScrollContainer.new()
	scroll.name = "KitScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	list.minimum_size_changed.connect(func() -> void:
		var need := list.get_combined_minimum_size()
		var bar := scroll.get_v_scroll_bar().get_combined_minimum_size().x if need.y > KIT_HEIGHT else 0.0
		scroll.custom_minimum_size = Vector2(need.x + bar, minf(need.y, KIT_HEIGHT)))
	var grid := GridContainer.new()
	grid.name = "Kit"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	list.add_child(grid)
	for row in SkillText.rows(hero, true):
		if SkillInfo.is_legendary(row):
			var gold := SkillInfo.legendary_box(row, 824.0)
			gold.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			list.add_child(gold)
			list.move_child(gold, grid.get_index())
			continue
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		box.custom_minimum_size.x = 400
		box.add_child(UiKit.heading(row["title"], 18, UiKit.GOLD))
		box.add_child(UiKit.label(row["word"], 13, UiKit.MUTED))
		box.add_child(RulesText.create(row["text"], row["element"], 400, 16))
		grid.add_child(box)
	var close := UiKit.button("Close", queue_free, 180)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(close)


func _half(of_part: bool) -> Control:
	var picks := hero.own_picks()
	var choosing := of_part or hero.skill_choices(false).size() > picks
	var unit := hero.part.unit if of_part else hero.data.unit
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 6)
	if hero.defense_element() != CardData.Element.NEUTRAL:
		title.add_child(HeroPanel.element_icon(unit.element, 20))
	title.add_child(UiKit.heading(unit.display_name, 18, RulesText.ELEMENT_TEXT[unit.element]))
	if choosing and not _read_only:
		title.add_child(UiKit.label("Click on or off" if of_part else "Pick %d" % picks, 15, UiKit.MUTED))
	column.add_child(title)
	var active := hero.active_skills(of_part)
	var width := 590.0 if hero.part != null and hero.part.unit != null and hero.part.unit.hero_class != null else 660.0
	for index in hero.skill_choices(of_part):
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
		texts.add_child(UiKit.heading("%s · %s%s" % [unit.skill_names[index], "%d turn%s" % [HeroSkill.charge_turns(index), "" if HeroSkill.charge_turns(index) == 1 else "s"],
			"  (in use)" if used else ""], 16, UiKit.GOLD if used else UiKit.INK))
		texts.add_child(RulesText.create(description, unit.element, width - 44, 15))
		button.add_child(texts)
		# Buttons don't grow with their children, so follow the text's height.
		var fit := func() -> void: button.custom_minimum_size.y = maxf(texts.get_combined_minimum_size().y + 24, 62)
		texts.minimum_size_changed.connect(fit)
		fit.call()
		button.pressed.connect(_pick.bind(index, of_part))
		column.add_child(button)
	return column


## The Detonate to choose, in a row.
func _detonates() -> Control:
	var row := HBoxContainer.new()
	row.name = "Detonates"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var unit := hero.data.unit
	for index in HeroSkill.DETONATES:
		var info := SkillInfo.make(unit.skill_names[index], HeroSkill.describe(unit, index, hero.level,
			unit.skill_power_at(hero.level)), unit.element, HeroSkill.charge_turns(index))
		info["combo_type"] = CardData.ComboType.DETONATE
		var used := hero.detonate_skill() == index
		var button := UiKit.button(unit.skill_names[index], func() -> void:
			hero.pick_detonate(index)
			changed.emit()
			_build.call_deferred(), 210)
		button.name = "Detonate%d" % index
		button.disabled = _read_only
		var style := UiKit.panel_style(UiKit.DEEP_TEAL if used else UiKit.BLUE_DARK, UiKit.GOLD if used else UiKit.TEAL, 2)
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, style)
		SkillInfo.attach(button, info)
		row.add_child(button)
	row.add_child(CardFace.combo_icon(CardData.ComboType.DETONATE, 24))
	row.move_child(row.get_child(-1), 0)
	return row


func _pick(index: int, of_part: bool) -> void:
	hero.pick_skill(index, of_part)
	changed.emit()
	_build.call_deferred()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
