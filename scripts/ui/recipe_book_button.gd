class_name RecipeBookButton
extends Button
## "Recipes": only there once the book is open (something found or hinted), glows while it holds
## something new, and opens the RecipeBookView over `host` (else its parent's screen).

signal opened(view: RecipeBookView)

var host: Control
var _time := 0.0


func _init() -> void:
	TealTheme.install()
	name = "RecipesButton"
	text = "Recipes"
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(96, 34)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_theme_font_size_override("font_size", 15)
	add_theme_color_override("font_color", UiKit.GOLD)
	tooltip_text = "Your secret recipes"
	visible = false
	pressed.connect(open)


func _ready() -> void:
	refresh()


func refresh() -> void:
	visible = RunState.rules != null and RunState.rules.recipes_enabled and RunState.player_class != null \
			and RecipeKit.book().is_open()
	queue_redraw()


func open() -> RecipeBookView:
	var over := host if host != null else get_parent() as Control
	var view := RecipeBookView.open(over)
	view.tree_exited.connect(queue_redraw)
	opened.emit(view)
	return view


func _process(delta: float) -> void:
	_time += delta
	refresh()


func _draw() -> void:
	if visible and RunState.player_class != null and RecipeKit.book().unseen:
		var pulse := 0.5 + 0.5 * sin(_time * 5.0)
		for i in 3:
			draw_rect(Rect2(Vector2.ZERO, size).grow(1.0 + i * 2.0),
					Color(1.0, 0.82, 0.24, (0.35 + 0.55 * pulse) / (i + 1)), false, 2.0)
