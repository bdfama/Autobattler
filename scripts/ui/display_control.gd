class_name DisplayControl
extends PanelContainer
## Fullscreen on/off and the card size, on the same dark panel as MusicControl.

var _fullscreen: Button
var _sizes: Array[Button] = []


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.92)))
	add_to_group(DisplaySettings.GROUP)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	_fullscreen = UiKit.button("", func() -> void: DisplaySettings.set_fullscreen(not SaveManager.fullscreen), 130)
	_fullscreen.name = "Fullscreen"
	_fullscreen.tooltip_text = "F11"
	column.add_child(_fullscreen)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	row.add_child(UiKit.label("Cards", 16, UiKit.INK))
	for i in DisplaySettings.CARD_NAMES.size():
		var button := UiKit.button(DisplaySettings.CARD_NAMES[i], DisplaySettings.set_card_size.bind(i), 86)
		button.name = "Cards_%s" % DisplaySettings.CARD_NAMES[i]
		button.toggle_mode = true
		button.tooltip_text = "Size of the cards in your hand"
		row.add_child(button)
		_sizes.append(button)
	on_display_changed()


func on_display_changed() -> void:
	_fullscreen.text = "Fullscreen: on" if SaveManager.fullscreen else "Fullscreen: off"
	for i in _sizes.size():
		_sizes[i].set_pressed_no_signal(i == SaveManager.card_size)
