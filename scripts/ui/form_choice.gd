class_name FormChoice
extends Control
## Which of its cards an own skill with `choices` becomes (Eclipse Form: Sun Form or Moon Form), over the
## fight. A click or 1 / 2 chooses, Esc, a right click or a click beside it cancels.

signal chosen(index: int)
signal closed

const PANEL := Vector2(286, 306)
const GAP := 24.0
const ART := 124.0

var _options: Array[Dictionary] = []


## `options` in the order of BattleSim.own_skill_choices(): {"card", "refusal", "note"}; the note says what it
## does to the combo.
func setup(title: String, options: Array[Dictionary]) -> FormChoice:
	name = "FormChoice"
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_options = options
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.01, 0.04, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var heading := UiKit.title(title)
	heading.name = "Title"
	heading.add_theme_font_size_override("font_size", 54)
	heading.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	heading.add_theme_constant_override("outline_size", 12)
	heading.position = Vector2(0, 118)
	heading.size = Vector2(1280, 60)
	add_child(heading)
	var wide := options.size() * PANEL.x + (options.size() - 1) * GAP
	for i in options.size():
		var tile := _tile(i, options[i])
		tile.position = Vector2((1280.0 - wide) / 2.0 + i * (PANEL.x + GAP), 190)
		add_child(tile)
	return self


func choose(index: int) -> void:
	if index < 0 or index >= _options.size() or _options[index]["refusal"] != "":
		return
	close()
	chosen.emit(index)


func close() -> void:
	if is_queued_for_deletion():
		return
	visible = false
	queue_free()
	closed.emit()


func _tile(index: int, option: Dictionary) -> Button:
	var card: CardInstance = option["card"]
	var color := UiKit.element_color(card.data.element)
	var refused: bool = option["refusal"] != ""
	var b := Button.new()
	b.name = "Form_%d" % index
	b.focus_mode = Control.FOCUS_NONE
	b.size = PANEL
	b.disabled = refused
	b.add_theme_stylebox_override("normal", UiKit.panel_style(UiKit.INSET, color, 3))
	b.add_theme_stylebox_override("disabled", UiKit.panel_style(UiKit.INSET, UiKit.TRIM_DARK, 2))
	for state: String in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, UiKit.panel_style(UiKit.INSET.lerp(color, 0.28), color.lightened(0.4), 4))
	b.pressed.connect(choose.bind(index))
	var halo := Control.new()
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.draw.connect(func() -> void: BossFx.glow(halo, Vector2(PANEL.x / 2.0, 84), 116.0, Color(color, 0.2 if refused else 0.75)))
	b.add_child(halo)
	b.add_child(round_art(card.data.art, Vector2(PANEL.x / 2.0, 84), ART, Color(0.45, 0.45, 0.5) if refused else Color.WHITE, color))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.position = Vector2(0, 156)
	row.size = Vector2(PANEL.x, 32)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(MultView.element_icon(card.data.element, 24))
	row.add_child(UiKit.heading(card.data.display_name, 24, color.lightened(0.4)))
	b.add_child(row)
	var words := RulesText.create(card.data.build_description(card.level), card.data.element, PANEL.x - 36, 18, UiKit.INK, true)
	words.name = "Words"
	words.position = Vector2(18, 194)
	b.add_child(words)
	var note := UiKit.label(option["refusal"] if refused else option.get("note", ""), 15, UiKit.WORSE if refused else UiKit.GOLD)
	note.name = "Note"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.position = Vector2(10, PANEL.y - 34)
	note.size = Vector2(PANEL.x - 20, 24)
	b.add_child(note)
	var key := OfferTile.plate(Color("ffd76a"), UiKit.OUTLINE, 6)
	key.name = "Key"
	key.add_child(UiKit.heading(str(index + 1), 17, Color("1c1200")))
	key.position = Vector2(-8, -8)
	b.add_child(key)
	for part in b.get_children():
		if part is Control:
			part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## A card picture cut round, with a ring; `at` is its middle.
static func round_art(texture: Texture2D, at: Vector2, side: float, tint: Color, ring: Color) -> Control:
	var box := Control.new()
	box.position = at - Vector2.ONE * side / 2.0
	box.size = Vector2.ONE * side
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.size = box.size
	picture.self_modulate = tint
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = PlayerSkillTiles.ROUND
	var cut := ShaderMaterial.new()
	cut.shader = shader
	picture.material = cut
	box.add_child(picture)
	var rim := Control.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.draw.connect(func() -> void:
		rim.draw_arc(box.size / 2.0, side / 2.0, 0.0, TAU, 64, UiKit.OUTLINE, 10.0)
		rim.draw_arc(box.size / 2.0, side / 2.0, 0.0, TAU, 64, ring.lightened(0.25), 5.0))
	box.add_child(rim)
	return box


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		accept_event()
		close()


## Before the fight below: nothing there may hear these keys.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		close()
	var key := event as InputEventKey
	if key == null or CardZoom.is_open():
		return
	get_viewport().set_input_as_handled()
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE:
		close()
	elif key.keycode >= KEY_1 and key.keycode <= KEY_9:
		choose(key.keycode - KEY_1)
