extends Node
## Global signals, so screens and systems don't need direct references to each other.

## Ask Main to switch to another screen ("main_menu", "map", "combat", ...).
signal screen_requested(screen_name: String)
## Main emits this after a screen is shown.
signal screen_changed(screen_name: String)

var current_screen: String = ""


func go_to(screen_name: String) -> void:
	screen_requested.emit(screen_name)
