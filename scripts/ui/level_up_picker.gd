class_name LevelUpPicker
extends Control
## Full-screen overlay: a card leveled up, pick one of three perks, or the Detonate of a hero that
## reached level 3.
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


const OPTION_WIDTH := 250.0
const OPTION_TEXT := 210.0

var _root: Control
var _buttons: Array[Button] = []


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	_buttons.clear()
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
	var column := UiKit.centered_column(_root, 18)
	var heading := UiKit.title("%s: level %d!" % [card.base_name(), card.level])
	column.add_child(heading)
	if card.uses_kit():
		heading.text = _kit_heading(entry)
		var stats := HeroStatBlock.grid(HeroStats.of(card, RunState.rules), 6, 16)
		stats.name = "Stats"
		stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(stats)
		if card.level >= HeroMoveData.LEVELS:
			_add_legendary(column, card)
	if entry.has("detonates"):
		var hint := UiKit.label("Choose a Detonate. You can change it later under Skills.", 18, UiKit.MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	row.add_child(_hero_column(card) if card.data.kind == CardData.Kind.HERO else CardView.new().setup_instance(card, false))
	if entry.has("detonates"):
		var unit := card.data.unit
		var skills: Array = entry["detonates"]
		for i in skills.size():
			row.add_child(_option_button(unit.skill_names[skills[i]],
				HeroSkill.describe(unit, skills[i], card.level, unit.skill_power_at(card.level)), i))
		return
	var options: Array[PerkData] = entry["options"]
	var stats := HeroStats.for_texts(card) if card.uses_kit() else {}
	for i in options.size():
		var button := _option_button(options[i].display_name, options[i].text_for(stats), i)
		if card.uses_kit():
			_add_word(button, options[i])
		row.add_child(button)


## The ULTIMATE a hero gets at level 3, in gold above the choices; a merged hero has two.
func _add_legendary(column: Control, card: CardInstance) -> void:
	var rows := card.kit_rows().filter(func(r: Dictionary) -> bool: return SkillInfo.is_legendary(r))
	if rows.is_empty():
		return
	var blocks := HBoxContainer.new()
	blocks.name = "Legendaries"
	blocks.alignment = BoxContainer.ALIGNMENT_CENTER
	blocks.add_theme_constant_override("separation", 16)
	column.add_child(blocks)
	for row in rows:
		blocks.add_child(SkillInfo.legendary_box(row, 760.0 if rows.size() == 1 else 520.0))


static func _kit_heading(entry: Dictionary) -> String:
	var card: CardInstance = entry["card"]
	if entry.has("replace_with"):
		return "%s has 2 SKILLs. Which one makes room for %s?" % [card.base_name(), entry["replace_with"].display_name]
	if entry.has("drop"):
		return "%s can keep 2 SKILLs. Which one goes?" % card.base_name()
	return "%s, level %d: choose 1" % [card.base_name(), card.level]


## "SKILL · every 2 turns" or "PASSIVE" above the name of a choice.
static func _add_word(button: Button, perk: PerkData) -> void:
	var move := HeroMoveData.by_id(perk.skill) if perk.skill != &"" else null
	var word := UiKit.label("PASSIVE" if move == null else "SKILL · every %s" % ("turn" if move.charge == 1 else "%d turns" % move.charge),
		14, UiKit.MUTED)
	word.name = "Word"
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := button.get_child(0)
	box.add_child(word)
	box.move_child(word, 0)


## The hero with a chip per skill; hovering one tells what it does.
func _hero_column(card: CardInstance) -> Control:
	var column := VBoxContainer.new()
	column.name = "Hero"
	column.custom_minimum_size.x = 190
	column.add_theme_constant_override("separation", 3)
	var picture := PieceIcon.make_hero_picture(card.data, 112, 96, UnitSprite.merged_look(card), card.level)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(picture)
	var title := UiKit.heading(card.base_name(), 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	for of_part: bool in [false, true]:
		for info in SkillInfo.of_card(card, of_part):
			column.add_child(SkillInfo.chip(info))
	return column


func _option_button(title: String, text: String, index: int) -> Button:
	var button := Button.new()
	button.name = "Option_%d" % index
	button.custom_minimum_size = Vector2(OPTION_WIDTH, 96)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_stylebox_override("normal", UiKit.panel_style(UiKit.BLUE_DARK, UiKit.ORANGE, 3))
	button.add_theme_stylebox_override("hover", UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.SAND, 4))
	button.add_theme_stylebox_override("pressed", UiKit.panel_style(UiKit.DEEP_TEAL, UiKit.SAND, 4))
	button.pressed.connect(_pick.bind(index))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var name_label := UiKit.heading(title, 20, UiKit.SAND)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	button.tooltip_text = text
	box.add_child(RulesText.create(text, RunState.pending_level_ups[0]["card"].data.element,
		OPTION_TEXT, 16, UiKit.INK, true))
	# Buttons don't grow with their children, so follow the text's height.
	_buttons.append(button)
	box.minimum_size_changed.connect(_even_out)
	_even_out()
	return button


## All choices are as tall as the one with the most text.
func _even_out() -> void:
	var tall := 96.0
	for button in _buttons:
		tall = maxf(tall, button.get_child(0).get_combined_minimum_size().y + 40.0)
	for button in _buttons:
		button.custom_minimum_size.y = tall


func _pick(index: int) -> void:
	RunState.choose_perk(index)
	if RunState.has_pending_level_up():
		_build()
		return
	finished.emit()
	queue_free()
