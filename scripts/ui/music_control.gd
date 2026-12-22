class_name MusicControl
extends PanelContainer
## Music on/off and a volume slider on a dark panel.

## Quiet time after a key, wheel or click change before it is saved.
const SAVE_DELAY := 0.5

var _slider := HSlider.new()
var _percent: Label
var _save_timer := Timer.new()
var _dragging := false


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.92)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	row.add_child(MusicButton.new())

	_slider.max_value = 1.0
	_slider.step = 0.05
	_slider.custom_minimum_size = Vector2(180, 24)
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.tooltip_text = "Music volume"
	var track := UiKit.panel_style(UiKit.INSET, UiKit.TRIM_DARK, 1)
	track.set_content_margin_all(5)
	_slider.add_theme_stylebox_override("slider", track)
	var fill := TealTheme.bar_fill(UiKit.GLOW)
	fill.set_expand_margin_all(0)
	fill.set_content_margin_all(5)
	for state: String in ["grabber_area", "grabber_area_highlight"]:
		_slider.add_theme_stylebox_override(state, fill)
	row.add_child(_slider)

	_percent = UiKit.label("")
	_percent.custom_minimum_size.x = 48
	_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_percent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_percent)

	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY
	add_child(_save_timer)
	_save_timer.timeout.connect(_save_if_released)
	_slider.value_changed.connect(_on_slider_changed)
	_slider.drag_started.connect(func() -> void: _dragging = true)
	_slider.drag_ended.connect(_on_drag_ended)


func _ready() -> void:
	MusicPlayer.volume_changed.connect(_show_volume)
	_show_volume(SaveManager.music_volume)


## Leaving the menu or quitting before the delay is over.
func _exit_tree() -> void:
	if not _save_timer.is_stopped():
		SaveManager.save_game()


func _on_slider_changed(value: float) -> void:
	MusicPlayer.set_volume(value)
	if value > 0.0:
		MusicPlayer.set_enabled(true)
	_save_timer.start()


func _on_drag_ended(changed: bool) -> void:
	_dragging = false
	if changed:
		_save_timer.stop()
		SaveManager.save_game()


func _save_if_released() -> void:
	if not _dragging:
		SaveManager.save_game()


func _show_volume(value: float) -> void:
	_slider.set_value_no_signal(value)
	_percent.text = "%d%%" % roundi(value * 100.0)
