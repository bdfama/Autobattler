class_name DisplaySettings
extends Node
## Window mode and card size (saved in SaveManager). main.gd adds one: it applies the window
## mode at start and handles F11. Who shows a setting joins GROUP and has `on_display_changed()`.

const GROUP := &"display_listeners"
## Size of the cards in the fight hand, per SaveManager.card_size.
const CARD_FACTORS: Array[float] = [1.0, 1.2, 1.4]
const CARD_NAMES: Array[String] = ["Normal", "Large", "Extra"]


func _init() -> void:
	name = "DisplaySettings"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	apply()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F11:
		set_fullscreen(not SaveManager.fullscreen)
		get_viewport().set_input_as_handled()


static func card_factor() -> float:
	return CARD_FACTORS[clampi(SaveManager.card_size, 0, CARD_FACTORS.size() - 1)]


static func apply() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if full != SaveManager.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if SaveManager.fullscreen
			else DisplayServer.WINDOW_MODE_WINDOWED)


static func set_fullscreen(on: bool) -> void:
	SaveManager.set_fullscreen(on)
	apply()
	_changed()


static func set_card_size(size: int) -> void:
	SaveManager.set_card_size(size)
	_changed()


static func _changed() -> void:
	(Engine.get_main_loop() as SceneTree).call_group(GROUP, &"on_display_changed")
