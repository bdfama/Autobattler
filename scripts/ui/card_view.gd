class_name CardView
extends PanelContainer
## Placeholder card visual. Full size is 2x the 96x144 card template; compact is for the hand.
## Replace with the Aseprite card frame later; the layout stays the same.

signal pressed

const FULL_SIZE := Vector2(192, 288)
const COMPACT_SIZE := Vector2(120, 180)

var card_data: CardData
var instance: CardInstance
var level: int = 1
var uses_left: int = -1
var interactive: bool = true
var compact: bool = false
## When set, the card can be dragged onto the board.
var draggable: bool = false
## Grayed out (e.g. not enough energy). Hover keeps it gray.
var dimmed: bool = false:
	set(value):
		dimmed = value
		_apply_tint(false)


func setup(p_card: CardData, p_level: int = 1, p_interactive: bool = true, p_compact: bool = false) -> CardView:
	card_data = p_card
	level = p_level
	interactive = p_interactive
	compact = p_compact
	uses_left = p_card.max_uses if p_card.is_castable() and p_card.max_uses > 0 else -1
	_build()
	return self


func setup_instance(p_instance: CardInstance, p_interactive: bool = true, p_compact: bool = false) -> CardView:
	instance = p_instance
	setup(p_instance.data, p_instance.level, p_interactive, p_compact)
	uses_left = p_instance.uses_left
	_build()
	return self


func _build() -> void:
	for child in get_children():
		child.queue_free()
	var scale_factor := 0.65 if compact else 1.0
	custom_minimum_size = COMPACT_SIZE if compact else FULL_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP if interactive or draggable else Control.MOUSE_FILTER_PASS
	var element_color := UiKit.element_color(card_data.element)
	add_theme_stylebox_override("panel", UiKit.card_style(card_data.kind, 3 if compact else 4))
	tooltip_text = "%s\n%s" % [card_data.display_name, card_data.build_description(level)]
	if card_data.kind == CardData.Kind.HERO and card_data.unit != null and card_data.unit.has_ability():
		tooltip_text += "\n" + card_data.unit.ability_text(level)
	if instance != null:
		tooltip_text += instance.perk_text()

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2 if compact else 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	var cost := _label(str(card_data.cost), int(22 * scale_factor), UiKit.GOLD)
	cost.custom_minimum_size = Vector2(18 if compact else 26, 0)
	top.add_child(cost)
	var name_label := _label(card_data.display_name, int(17 * scale_factor) + (1 if compact else 0), UiKit.INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	top.add_child(name_label)
	if level > 1:
		top.add_child(_label("Lv%d" % level, int(16 * scale_factor) + 1, UiKit.SAND))

	var art_frame := PanelContainer.new()
	art_frame.custom_minimum_size = Vector2(0, 104 * scale_factor)
	art_frame.add_theme_stylebox_override("panel", UiKit.panel_style(element_color.darkened(0.35), element_color, 2))
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(art_frame)
	var art_texture: Texture2D = card_data.art
	if art_texture == null and card_data.kind == CardData.Kind.HERO and card_data.unit != null:
		art_texture = card_data.unit.art
	if art_texture != null:
		var art := TextureRect.new()
		art.texture = art_texture
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art_frame.add_child(art)
	else:
		var placeholder := _label(CardData.kind_name(card_data.kind), int(16 * scale_factor) + 1, element_color.lightened(0.4))
		placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		art_frame.add_child(placeholder)

	column.add_child(_label(_kind_line(), int(13 * scale_factor) + 2, UiKit.kind_color(card_data.kind).lightened(0.3)))

	var text := _label(_body_text(), int(14 * scale_factor) + 1, UiKit.INK)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.clip_text = true
	column.add_child(text)

	if not compact:
		var footer := _label("%s · %s" % [CardData.element_name(card_data.element), CardData.rarity_name(card_data.rarity)], 12, UiKit.MUTED)
		footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(footer)

	if interactive:
		if not mouse_entered.is_connected(_hover_on):
			mouse_entered.connect(_hover_on)
			mouse_exited.connect(_hover_off)


func _kind_line() -> String:
	match card_data.kind:
		CardData.Kind.HERO:
			if card_data.unit == null:
				return "Hero"
			return "Hero · %s · %s" % [UnitData.class_name_of(card_data.unit.unit_class), UnitData.zone_name(card_data.unit.preferred_zone)]
		CardData.Kind.ITEM:
			return "Item"
		CardData.Kind.CURSE:
			return "Curse · remove at shop or rest"
		_:
			return "%s · %s" % [CardData.kind_name(card_data.kind), ("%d uses left" % uses_left) if uses_left >= 0 else "unlimited"]


func _body_text() -> String:
	return _base_body_text() + _perk_names()


func _perk_names() -> String:
	if instance == null or instance.perks.is_empty():
		return ""
	var names: PackedStringArray = []
	for perk in instance.perks:
		names.append(perk.display_name)
	return "\n+ " + ", ".join(names)


func _base_body_text() -> String:
	if card_data.kind == CardData.Kind.HERO and card_data.unit != null and card_data.description == "":
		var u := card_data.unit
		var mult := 1.0
		if CardDB.rules != null:
			mult = CardDB.rules.level_multiplier(level)
		var text := "HP %d  ATK %d\nRange %d · %.1fs" % [int(round(u.max_hp * mult)), int(round(u.attack * mult)), u.attack_range, u.attack_interval]
		if not compact:
			text += "\n%d item slot%s" % [level, "" if level == 1 else "s"]
			for effect in u.on_hit_effects:
				if effect != null:
					text += "\nOn hit: " + effect.describe(level - 1)
			if u.has_ability():
				text += "\n" + u.ability_text(level)
		return text
	return card_data.build_description(level)


func _label(text: String, size: int, color: Color) -> Label:
	var l := UiKit.label(text, size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _hover_on() -> void:
	_apply_tint(true)


func _hover_off() -> void:
	_apply_tint(false)


func _apply_tint(hovered: bool) -> void:
	var base := Color(0.55, 0.55, 0.55) if dimmed else Color.WHITE
	modulate = base * (Color(1.15, 1.15, 1.15) if hovered else Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.double_click == false:
		pressed.emit()


func _get_drag_data(_at_position: Vector2) -> Variant:
	if not draggable or instance == null:
		return null
	var preview := CardView.new().setup_instance(instance, false, true)
	preview.modulate = Color(1, 1, 1, 0.85)
	set_drag_preview(preview)
	return {"card": instance}
