class_name MusicControl
extends PanelContainer
## Music and sound effects: on/off and a volume slider each, on a dark panel.


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.92)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var music := VolumeRow.new(MusicPlayer, &"music_volume", MusicButton.new(), "Music volume")
	music.name = "MusicRow"
	column.add_child(music)
	var sound := VolumeRow.new(Sfx, &"sfx_volume", _sound_button(), "Sound volume")
	sound.name = "SoundRow"
	sound.settled.connect(func() -> void: Sfx.play("coin")) # Hear the new level.
	column.add_child(sound)


## One more row under the volumes, for the screen that owns the panel.
func add_row(row: Control) -> void:
	get_child(0).add_child(row)


func _sound_button() -> Button:
	var button := UiKit.button("", func() -> void: Sfx.set_enabled(not SaveManager.sfx_on), 130)
	button.name = "SoundToggle"
	button.tooltip_text = "Turn the sound effects on or off"
	var show_state := func(on: bool) -> void: button.text = "Sound: on" if on else "Sound: off"
	show_state.call(SaveManager.sfx_on)
	button.tree_entered.connect(func() -> void: Sfx.enabled_changed.connect(show_state))
	button.tree_exiting.connect(func() -> void: Sfx.enabled_changed.disconnect(show_state))
	return button
