class_name LevelUpPicker
extends Control
## Full-screen overlay: a card leveled up, pick a perk (a hero with CARDs: PASSIVE, SKILL or CARD, at
## level 3 it takes its ULTIMATE), or the Detonate of a hero that reached level 3.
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
## Four choices and the hero have to fit beside each other.
const KIT_WIDTH := 232.0
const KIT_TEXT := 196.0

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
		if entry.has("passive"):
			_add_passive(column, card, entry["passive"])
		if entry.has("ultimate"):
			_add_legendary(column, card)
	if entry.has("detonates"):
		var hint := UiKit.label("Choose a Detonate. You can change it later under Skills.", 18, UiKit.MUTED)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14 if card.uses_kit() else 24)
	column.add_child(row)
	row.add_child(_hero_column(card) if card.data.kind == CardData.Kind.HERO else CardView.new().setup_instance(card, false))
	if entry.has("detonates"):
		var unit := card.data.unit
		var skills: Array = entry["detonates"]
		for i in skills.size():
			row.add_child(_option_button(unit.skill_names[skills[i]],
				HeroSkill.describe(unit, skills[i], card.level, unit.skill_power_at(card.level)), i))
		return
	if entry.has("ultimate"):
		var take := UiKit.primary_button("Take ULTIMATE", _pick.bind(0))
		take.name = "Option_0"
		take.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(take)
		return
	var options: Array[PerkData] = entry["options"]
	var stats := HeroStats.for_texts(card) if card.uses_kit() else {}
	for i in options.size():
		var is_card := card.uses_kit() and options[i].card != &""
		var button := _card_button(card, options[i], stats, i) if is_card \
				else _option_button(options[i].display_name,
					SkillText.of_perk(options[i], stats, card, entry.get("level", card.level)), i)
		if card.uses_kit():
			_add_word(button, options[i])
		row.add_child(button)


## A merged hero already got a random PASSIVE with this level: name it, its text on hover.
func _add_passive(column: Control, card: CardInstance, perk: PerkData) -> void:
	var line := UiKit.label("Got a PASSIVE: %s" % perk.display_name, 18, UiKit.SAND)
	line.name = "GotPassive"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_STOP
	line.tooltip_text = perk.text_for(HeroStats.for_texts(card))
	column.add_child(line)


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
		return "%s has 2 SKILLs of its own. Which one makes room for %s?" % [card.base_name(), entry["replace_with"].display_name]
	if entry.has("drop"):
		return "%s can keep 2 SKILLs of its own. Which one goes?" % card.base_name()
	if entry.has("ultimate"):
		return "%s, level %d: LEGENDARY ULTIMATE" % [card.base_name(), entry.get("level", card.level)]
	return "%s, level %d: choose 1" % [card.base_name(), entry.get("level", card.level)]


## "SKILL · every 2 turns", "CARD · 1 energy" or "PASSIVE" above a choice.
static func _add_word(button: Button, perk: PerkData) -> void:
	var move := perk.move_of()
	var text := "PASSIVE"
	if perk.card != &"":
		text = "CARD · %d energy" % move.cost
	elif move != null:
		text = "SKILL · every %s" % ("turn" if move.charge == 1 else "%d turns" % move.charge)
	var word := UiKit.label(text, 14, UiKit.SAND if perk.card != &"" else UiKit.MUTED)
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
	column.add_child(SkillInfo.chips(SkillInfo.of_card(card) + SkillInfo.of_card(card, true)))
	return column


## A CARD choice, drawn as the card it puts in your deck.
func _card_button(hero: CardInstance, perk: PerkData, stats: Dictionary, index: int) -> Button:
	var move := perk.move_of()
	var unit := hero.part.unit if hero.part != null and HeroMoveData.owns(hero.part.unit, move) else hero.data.unit
	var button := _tile(index, perk.text_for(stats))
	var view := CardView.new().setup(move.make_card(unit, stats), 1, false)
	view.name = "Card"
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.get_child(0).add_child(view)
	_even_out()
	return button


## An empty choice; its first child is the column its content goes in.
func _tile(index: int, tooltip: String) -> Button:
	var button := Button.new()
	button.name = "Option_%d" % index
	var kit: bool = RunState.pending_level_ups[0]["card"].uses_kit()
	button.custom_minimum_size = Vector2(KIT_WIDTH if kit else OPTION_WIDTH, 96)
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
	button.tooltip_text = tooltip
	_buttons.append(button)
	box.minimum_size_changed.connect(_even_out)
	return button


func _option_button(title: String, text: String, index: int) -> Button:
	var button := _tile(index, text)
	var box := button.get_child(0)
	var name_label := UiKit.heading(title, 20, UiKit.SAND)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	box.add_child(RulesText.create(text, RunState.pending_level_ups[0]["card"].data.element,
		KIT_TEXT if button.custom_minimum_size.x == KIT_WIDTH else OPTION_TEXT, 16, UiKit.INK, true))
	# Buttons don't grow with their children, so follow the text's height.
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
