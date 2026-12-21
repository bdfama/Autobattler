class_name UnitView
extends PanelContainer
## Placeholder for the hero or an enemy in combat: name, art box, HP bar, block, statuses, intent.

var unit_id: String
var _hp_bar: ProgressBar
var _hp_label: Label
var _block_label: Label
var _status_label: Label
var _intent_label: Label
var _art: Control


func setup(p_id: String, display_name: String, element: CardData.Element, art_texture: Texture2D) -> UnitView:
	unit_id = p_id
	custom_minimum_size = Vector2(200, 0)
	add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.BLUE_DARK, UiKit.GOLD, 2))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)

	_intent_label = UiKit.label("", 14, Color("ffd479"))
	_intent_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intent_label.custom_minimum_size = Vector2(0, 40)
	column.add_child(_intent_label)

	var name_label := UiKit.label(display_name, 18, UiKit.GOLD)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)

	if art_texture != null:
		var tex := TextureRect.new()
		tex.texture = art_texture
		tex.custom_minimum_size = Vector2(128, 128)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_art = tex
	else:
		var box := ColorRect.new()
		box.color = UiKit.element_color(element)
		box.custom_minimum_size = Vector2(128, 128)
		_art = box
	_art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_art)

	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 14)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("d23b3b")
	_hp_bar.add_theme_stylebox_override("fill", fill)
	column.add_child(_hp_bar)
	_hp_label = UiKit.label("", 16)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hp_label)
	_block_label = UiKit.label("", 16, Color("8fc8ff"))
	_block_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_block_label)
	_status_label = UiKit.label("", 14, UiKit.MUTED)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status_label)
	return self


func refresh(state: Dictionary) -> void:
	var hp: int = state.get("hp", 0)
	_hp_bar.max_value = state.get("max_hp", 1)
	_hp_bar.value = hp
	_hp_label.text = "%d / %d" % [hp, state.get("max_hp", 1)]
	var block: int = state.get("block", 0)
	_block_label.text = "Block %d" % block if block > 0 else ""
	var parts: PackedStringArray = []
	var statuses: Dictionary = state.get("statuses", {})
	for status_name in statuses:
		parts.append("%s %d" % [status_name, statuses[status_name]])
	_status_label.text = "  ".join(parts)
	_intent_label.text = state.get("intent", "") if hp > 0 else ""
	modulate = Color(1, 1, 1, 0.35) if hp <= 0 else Color.WHITE


## Small hit animation plus a floating number.
func pop_number(text: String, color: Color) -> void:
	var number := UiKit.label(text, 28, color)
	number.position = Vector2(size.x / 2 - 20, size.y * 0.35)
	number.z_index = 10
	add_child(number)
	var tween := create_tween()
	tween.tween_property(number, "position:y", number.position.y - 50, 0.6)
	tween.parallel().tween_property(number, "modulate:a", 0.0, 0.6)
	tween.tween_callback(number.queue_free)


func shake() -> void:
	var tween := create_tween()
	var start := _art.position
	for offset in [Vector2(6, 0), Vector2(-6, 0), Vector2(3, 0), Vector2.ZERO]:
		tween.tween_property(_art, "position", start + offset, 0.04)
