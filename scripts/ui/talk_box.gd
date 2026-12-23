class_name TalkBox
extends Control
## A talk with a hero at the campfire: a line and three answers, then the reply.
## Esc or a click beside the box before answering closes it without counting.

signal answered(result: Dictionary)
signal closed

## Frame, portrait (and the background, RestScreen.PLACE) are replaced by detailed art later.
const BOX_COLOR := Color("13252b")
const BOX_AT := Vector2(130, 150)
const BOX_WIDTH := 1020.0
## The portrait is this big and sticks out this far above the box.
const PORTRAIT_SIDE := 256.0
const PORTRAIT_RISE := 60.0
const LINE_SIZE := 22

var hero: CardInstance
var _talk: Dictionary = {}
var _result: Dictionary = {}
var _box: PanelContainer
var _column: VBoxContainer
var _hearts: BondHearts
var _done: bool = false


static func frame_style() -> StyleBox:
	var style := PixelFrame.create(BOX_COLOR, UiKit.TRIM, 3, true)
	style.content_margin_left = PORTRAIT_SIDE + 26.0
	style.content_margin_right = 24
	style.content_margin_top = 16
	style.content_margin_bottom = 18
	return style


static func portrait_texture(unit: UnitData) -> Texture2D:
	return UnitSprite.portrait_of(unit.art)


func setup(p_hero: CardInstance) -> TalkBox:
	hero = p_hero
	_talk = RunState.start_talk(hero)
	return self


func _ready() -> void:
	name = "TalkBox"
	z_index = 100
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_box = PanelContainer.new()
	_box.name = "Box"
	_box.add_theme_stylebox_override("panel", frame_style())
	_box.position = BOX_AT
	_box.custom_minimum_size = Vector2(BOX_WIDTH, PORTRAIT_SIDE - PORTRAIT_RISE + 6.0)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 10)
	_box.add_child(_column)
	var portrait := TextureRect.new()
	portrait.name = "Bust"
	portrait.texture = portrait_texture(hero.data.unit)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size = Vector2(PORTRAIT_SIDE, PORTRAIT_SIDE)
	portrait.position = BOX_AT + Vector2(10, -PORTRAIT_RISE)
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(portrait)
	# It stands on the bottom edge, also when the box grows for the bond skill.
	_box.resized.connect(func() -> void: portrait.position.y = BOX_AT.y + _box.size.y - PORTRAIT_SIDE - 6.0)
	_show_question()


func _show_question() -> void:
	_add_head(_talk.get("line", ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_column.add_child(row)
	var answers: Array = _talk.get("answers", [])
	for i in answers.size():
		var button := UiKit.button(answers[i], choose.bind(i), 0)
		button.name = "Answer_%d" % i
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 70
		row.add_child(button)
		if i == 0:
			button.grab_focus.call_deferred()


## Name and hearts, then one line.
func _add_head(line: String) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	_column.add_child(top)
	var name_label := UiKit.label(hero.data.display_name, 34, UiKit.GOLD)
	name_label.add_theme_font_override("font", UiKit.title_font())
	top.add_child(name_label)
	_hearts = BondHearts.create(hero.bond, 3)
	_hearts.name = "Hearts"
	top.add_child(_hearts)
	var text := UiKit.label(line, LINE_SIZE, UiKit.INK)
	text.name = "Line"
	text.add_theme_font_override("font", UiKit.text_font())
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(text)


func choose(index: int) -> void:
	if not _result.is_empty():
		return
	var before := hero.bond
	_result = RunState.answer_talk(hero, index)
	if _result.is_empty():
		return
	RunSave.checkpoint("rest")
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_add_head(_result["reply"])
	var gain: int = _result["gain"]
	var love: bool = _result["love"]
	if love:
		_column.add_child(_skill_card())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	_column.add_child(foot)
	if gain > 0:
		var plus := UiKit.heading("+1" if gain >= 2 else "+½", 24, BondHearts.SHINE)
		plus.name = "Gain"
		foot.add_child(plus)
		foot.add_child(BondHearts.create(mini(gain, 2), 3, 1))
		_pop_hearts(before)
		Sfx.play("record" if love else "relic")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	var ok := UiKit.primary_button("OK", close, 140)
	ok.name = "Ok"
	foot.add_child(ok)
	ok.grab_focus.call_deferred()
	answered.emit(_result)


## The hearts fill a moment after the reply, with a short pop.
func _pop_hearts(before: int) -> void:
	var hearts := _hearts
	var after := hero.bond
	hearts.halves = before
	var tween := hearts.create_tween()
	tween.tween_interval(0.25)
	tween.tween_callback(func() -> void:
		hearts.halves = after
		hearts.pivot_offset = hearts.size / 2.0
		hearts.scale = Vector2(1.35, 1.35))
	tween.tween_property(hearts, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _skill_card() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "SkillCard"
	panel.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.GOLD, 2, true).roomy())
	var column := VBoxContainer.new()
	panel.add_child(column)
	var bond := hero.bond_skill()
	var title := UiKit.label(bond.skill_name, 28, UiKit.GOLD)
	title.add_theme_font_override("font", UiKit.title_font())
	column.add_child(title)
	var unit: UnitData = CardDB.library.units.get(bond.id)
	var text := bond.describe(hero.data.unit.skill_power_at(hero.level))
	var rules := RulesText.create(text, unit.element if unit != null else hero.data.element,
		BOX_WIDTH - PORTRAIT_SIDE - 90.0, 20, UiKit.INK)
	rules.tooltip_text = text
	column.add_child(rules)
	return panel


func close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	queue_free()


## A click beside the box.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		close()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
