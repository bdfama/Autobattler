extends Control
## Root of the game. Swaps screens when EventBus.go_to() is called.

const SCREENS := {
	"main_menu": "res://scenes/screens/main_menu.tscn",
	"class_select": "res://scenes/screens/class_select.tscn",
	"player_setup": "res://scenes/screens/player_setup.tscn",
	"leaderboard": "res://scenes/screens/leaderboard.tscn",
	"unlocks": "res://scenes/screens/unlocks.tscn",
	"map": "res://scenes/screens/map.tscn",
	"battle": "res://scenes/screens/battle.tscn",
	"deck_builder": "res://scenes/screens/deck_builder.tscn",
	"reward": "res://scenes/screens/reward.tscn",
	"rewards": "res://scenes/screens/rewards.tscn",
	"shop": "res://scenes/screens/shop.tscn",
	"result": "res://scenes/screens/result.tscn",
	"adventure": "res://scenes/screens/adventure.tscn",
}

var _current: Node
var _guide: TutorialGuide


func _ready() -> void:
	theme = TealTheme.install()
	var background := ColorRect.new()
	background.color = UiKit.BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	EventBus.screen_requested.connect(_show_screen)
	add_child(PauseMenu.new())
	_guide = TutorialGuide.new()
	add_child(_guide)
	add_child(AchievementToast.new())
	_show_screen("main_menu")


func _show_screen(screen_name: String) -> void:
	if not SCREENS.has(screen_name):
		push_error("Unknown screen: %s" % screen_name)
		return
	if _current != null:
		_current.queue_free()
	# Before the screen exists, so it rolls its offers again after a resume.
	RunSave.checkpoint(screen_name)
	_current = load(SCREENS[screen_name]).instantiate()
	add_child(_current)
	EventBus.current_screen = screen_name
	_guide.show_screen(screen_name, _current)
	EventBus.screen_changed.emit(screen_name)
