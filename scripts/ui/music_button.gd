class_name MusicButton
extends Button
## "Music: on/off". Follows MusicPlayer, so the M key updates it too.


func _init() -> void:
	custom_minimum_size = Vector2(130, 44)
	add_theme_font_size_override("font_size", 18)
	tooltip_text = "Turn the music on or off (M)"
	pressed.connect(func() -> void: MusicPlayer.set_enabled(not SaveManager.music_on))


func _ready() -> void:
	MusicPlayer.enabled_changed.connect(_show_state)
	_show_state(SaveManager.music_on)


func _show_state(on: bool) -> void:
	text = "Music: on" if on else "Music: off"
