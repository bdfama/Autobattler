class_name TurnControl
extends Control
## Bottom right of a fight: whose turn it is, the End turn button (also Space and Enter) and,
## while everyone fights, how far the turn is. It glows when nothing is left to play.

signal pressed

const SIZE := Vector2(144, 112)
const GLOW := Color("ffe08a")
const LATE := Color("ff9d3b")
const LAST := Color("ff6b6b")

var button: Button
var _label: Label
var _bar_fill: ColorRect
var _bar: ColorRect
var _warning: Label
var _hero_mult: Label
var _max_turns := 0
var _glow := false
var _time := 0.0


func _init() -> void:
	name = "Turn"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UiKit.heading("", 17, UiKit.INK)
	_label.name = "Whose"
	_label.size = Vector2(SIZE.x, 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)
	_warning = UiKit.heading("", 15, LATE) # Above "Turn n", only near a limit.
	_warning.name = "Warning"
	_warning.position = Vector2(0, -20)
	_warning.size = Vector2(SIZE.x, 20)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_warning.add_theme_constant_override("outline_size", 5)
	add_child(_warning)
	button = UiKit.primary_button("End turn", func() -> void: pressed.emit(), int(SIZE.x))
	button.name = "EndTurn"
	button.position = Vector2(0, 28)
	button.size = Vector2(SIZE.x, 62)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	button.tooltip_text = "Space or Enter. The rest of your hand is discarded and everyone fights for one turn."
	add_child(button)
	_hero_mult = UiKit.heading("", 15, UiKit.GLOW) # Below the button, where the bar runs later.
	_hero_mult.name = "HeroMult"
	_hero_mult.position = Vector2(0, 96)
	_hero_mult.size = Vector2(SIZE.x, 20)
	_hero_mult.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_mult.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_hero_mult.add_theme_constant_override("outline_size", 5)
	_hero_mult.mouse_filter = Control.MOUSE_FILTER_PASS
	_hero_mult.tooltip_text = "Attacks of your heroes are multiplied by the Mult too. A Detonate before End turn uses it up."
	add_child(_hero_mult)
	_bar = ColorRect.new()
	_bar.name = "Progress"
	_bar.color = UiKit.OUTLINE
	_bar.position = Vector2(0, 96)
	_bar.size = Vector2(SIZE.x, 12)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar)
	_bar_fill = ColorRect.new()
	_bar_fill.color = UiKit.TRIM_LIGHT
	_bar_fill.position = Vector2(2, 2)
	_bar_fill.size = Vector2(0, 8)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_bar_fill)


func show_turn(turn: int, running: bool, progress: float, nothing_left: bool) -> void:
	var text := "Turn %d / %d" % [turn, _max_turns]
	if _label.text != text:
		_label.text = text
	button.disabled = running
	_bar.visible = running
	_bar_fill.size.x = roundf((SIZE.x - 4) * clampf(progress, 0.0, 1.0))
	if _glow != nothing_left:
		_glow = nothing_left
		queue_redraw()


## The Mult your heroes will hit with after End turn; 0 = nothing to say (no heroes, or the turn runs).
func show_hero_mult(value: float) -> void:
	_hero_mult.visible = value > 0.0
	_hero_mult.text = "Heroes hit at x%.1f" % value


## The turn limit and overtime: `percent` of max HP is lost at the end of this turn (0 before
## turn `overtime_from`). Call before `show_turn`.
func show_limit(turn: int, max_turns: int, overtime_from: int, percent: int) -> void:
	_max_turns = max_turns
	var words := ""
	var color := LATE
	if turn >= max_turns - 1:
		words = "Last turn!" if turn >= max_turns else "Fight lost after turn %d!" % max_turns
		color = LAST
	elif percent > 0:
		words = "End of turn: -%d%% HP" % percent
	elif turn == overtime_from - 1:
		words = "Overtime from next turn"
	if _warning.text != words:
		_warning.text = words
		_warning.add_theme_font_size_override("font_size", 15)
		UiKit.fit_label(_warning, SIZE.x - 6, 11)
	_warning.add_theme_color_override("font_color", color)
	button.tooltip_text = "Space or Enter. The rest of your hand is discarded and everyone fights for one turn.\n" \
		+ "From turn %d you lose HP after every turn, more each time, and the fight is lost when turn %d ends." % [overtime_from, max_turns]


func is_glowing() -> bool:
	return _glow


func _process(delta: float) -> void:
	if _glow:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if not _glow:
		return
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	for i in 3:
		var grow := 3.0 + i * 3.0
		draw_rect(Rect2(button.position, button.size).grow(grow), Color(GLOW, (1.0 - i * 0.28) * (0.5 + 0.5 * pulse)), false, 4.0)
