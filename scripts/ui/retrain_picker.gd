class_name RetrainPicker
extends Control
## The shop's Retrain service (see Retrain): pick a SKILL or PASSIVE of a hero, then 1 of 3 others.
## Emits `done` with the result text after a swap, then frees itself; Cancel or Esc only frees it.

signal done(message: String)

const OPTION_WIDTH := 260.0

var _body: Control


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.92)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_show_owned()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


## Step 1: what every hero can give up.
func _show_owned() -> void:
	var column := _new_column("Retrain: swap which one?")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 14)
	column.add_child(grid)
	var count := 0
	for hero in Retrain.heroes(RunState):
		var own := VBoxContainer.new()
		own.add_theme_constant_override("separation", 6)
		grid.add_child(own)
		var picture := PieceIcon.make_hero_picture(hero.data, 96, 80, UnitSprite.merged_look(hero), hero.level)
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		own.add_child(picture)
		var title := UiKit.heading(hero.base_name(), 18)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		own.add_child(title)
		for perk in Retrain.swappable(hero):
			var button := UiKit.button("%s: %s" % [_word(perk), perk.display_name], _show_options.bind(hero, perk), 240)
			button.name = "Old_%d" % count
			button.tooltip_text = SkillText.of_perk(perk, HeroStats.for_texts(hero), hero, hero.level)
			own.add_child(button)
			count += 1
	_add_button(column, "Cancel", queue_free)


## Step 2: what comes in its place.
func _show_options(hero: CardInstance, old: PerkData) -> void:
	var column := _new_column("%s: instead of %s" % [hero.base_name(), old.display_name])
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	column.add_child(row)
	var options := Retrain.options(RunState, hero, old)
	var stats := HeroStats.for_texts(hero)
	for i in options.size():
		var button := Button.new()
		button.name = "New_%d" % i
		button.custom_minimum_size = Vector2(OPTION_WIDTH, 180)
		button.pressed.connect(_take.bind(hero, old, options[i]))
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(box)
		for line: Label in [UiKit.label(_word(options[i]), 15, UiKit.MUTED), UiKit.heading(options[i].display_name, 20, UiKit.SAND)]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(line)
		box.add_child(RulesText.create(SkillText.of_perk(options[i], stats, hero, hero.level), hero.data.element, OPTION_WIDTH - 32, 16, UiKit.INK, true))
		# Buttons don't grow with their children, so follow the text's height.
		box.minimum_size_changed.connect(func() -> void:
			button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, box.get_combined_minimum_size().y + 32.0))
		row.add_child(button)
	_add_button(column, "Back", _show_owned)


func _take(hero: CardInstance, old: PerkData, new: PerkData) -> void:
	var message := Retrain.take(RunState, hero, old, new)
	if message == "":
		return
	done.emit(message)
	queue_free()


func _new_column(title: String) -> VBoxContainer:
	if _body != null:
		remove_child(_body)
		_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	var column := UiKit.centered_column(_body, 18)
	column.add_child(UiKit.title(title))
	return column


func _add_button(column: Control, text: String, on_pressed: Callable) -> void:
	var button := UiKit.button(text, on_pressed)
	button.name = text
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)


static func _word(perk: PerkData) -> String:
	return "PASSIVE" if perk.skill == &"" else "SKILL"
