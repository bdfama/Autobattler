class_name PrepChooser
extends PanelContainer
## The centered panel of a preparation step: title with 1-2-3, the bench or the loose skills
## (`body`), and Back / the main button. The battle screen decides when it shows.

signal hide_pressed
signal back_pressed
signal main_pressed

const CENTER := Vector2(640, 366)
const STEP_TIPS: Array[String] = ["Heroes", "Skills", "Fight"]

var body: VBoxContainer
var back_button: Button
var main_button: Button
var _title: Label
var _steps: Array[Label] = []


func _init() -> void:
	var style := UiKit.big_panel_style(Color(UiKit.PANEL, 0.96))
	style.set_content_margin_all(14)
	style.content_margin_left = 22
	style.content_margin_right = 22
	add_theme_stylebox_override("panel", style)
	custom_minimum_size.x = 440
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	column.add_child(top)
	_title = UiKit.heading("", 24)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	for i in STEP_TIPS.size():
		var step := UiKit.label(str(i + 1), 15, UiKit.MUTED)
		step.custom_minimum_size = Vector2(26, 26)
		step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		step.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		step.mouse_filter = Control.MOUSE_FILTER_PASS
		step.tooltip_text = STEP_TIPS[i]
		top.add_child(step)
		_steps.append(step)
	var hide_button := UiKit.button("Hide", hide_pressed.emit, 64)
	hide_button.name = "HidePanel"
	hide_button.custom_minimum_size.y = 30
	hide_button.tooltip_text = "Look at the field"
	top.add_child(hide_button)

	body = VBoxContainer.new()
	column.add_child(body)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	back_button = UiKit.button("Back", back_pressed.emit, 100)
	back_button.name = "Back"
	buttons.add_child(back_button)
	main_button = UiKit.primary_button("Start battle", main_pressed.emit, 220)
	main_button.name = "PrepMain"
	buttons.add_child(main_button)
	resized.connect(_center)
	minimum_size_changed.connect(reset_size, CONNECT_DEFERRED)


## `step` is 0 (heroes) or 1 (skills).
func set_step(step: int) -> void:
	_title.text = STEP_TIPS[step]
	back_button.visible = step > 0
	for i in _steps.size():
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(13)
		box.bg_color = UiKit.TRIM_DARK if i == step else UiKit.INSET
		box.border_color = UiKit.GOLD if i == step else UiKit.TRIM_DARK
		box.set_border_width_all(2)
		_steps[i].add_theme_stylebox_override("normal", box)
		_steps[i].add_theme_color_override("font_color", UiKit.GOLD if i == step else UiKit.MUTED)


## The title of the step, with its count.
func set_title(text: String) -> void:
	_title.text = text


func _center() -> void:
	position = (CENTER - size / 2.0).round()
