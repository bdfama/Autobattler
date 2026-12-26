class_name TurnControl
extends Control
## Bottom right of a fight: whose turn it is, the End turn button (also Space and Enter) and,
## while everyone fights, how far the turn is. It glows when nothing is left to play.

signal pressed

const SIZE := Vector2(144, 112)
const GLOW := Color("ffe08a")
const LATE := Color("ff9d3b")
const LAST := Color("ff6b6b")
## Where "Turn n" and the WISPHALO lines stand: between the recipe slot above and the button,
## right of the hand. Three lines at most.
const WORDS := Rect2(-4, -14, 152, 52)
## This many turns ahead the countdown shows.
const COUNTDOWN := 3

var button: Button
var _label: Label
var _bar_fill: ColorRect
var _bar: ColorRect
## The WISPHALO words that replace "Turn n"; "" = none.
var _words := ""
var _hero_mult: Label
## "Round 1/2", only in a fight of two rounds; who comes next is its tooltip.
var _round: Label
## Cards played this turn, for a deck that counts them.
var _cards: Label
var _glow := false
var _time := 0.0


func _init() -> void:
	name = "Turn"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UiKit.heading("", 17, UiKit.INK)
	_label.name = "Whose"
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.position = WORDS.position
	_label.size = WORDS.size
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_constant_override("line_spacing", -2)
	_label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)
	_round = UiKit.label("", 15, UiKit.GOLD)
	_round.name = "Round"
	_round.size = Vector2(SIZE.x, 16)
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_round.add_theme_constant_override("outline_size", 5)
	_round.mouse_filter = Control.MOUSE_FILTER_PASS
	_round.visible = false
	add_child(_round)
	_cards = UiKit.heading("", 15, GLOW)
	_cards.name = "CardsPlayed"
	_cards.position = Vector2(0, -4) # Between "Round" and "Turn n".
	_cards.size = Vector2(SIZE.x, 18)
	_cards.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cards.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_cards.add_theme_constant_override("outline_size", 5)
	_cards.mouse_filter = Control.MOUSE_FILTER_PASS
	_cards.tooltip_text = "Everything you play this turn counts: free cards, hero SKILLs and your own skills too."
	add_child(_cards)
	button = UiKit.primary_button("End turn", func() -> void: pressed.emit(), int(SIZE.x))
	button.name = "EndTurn"
	button.position = Vector2(0, 40)
	button.size = Vector2(SIZE.x, 52)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	button.tooltip_text = "Space or Enter. Your hand stays and everyone fights for one turn."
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
	var text := _words if _words != "" else "Turn %d" % turn
	if _label.text != text:
		_label.text = text
	button.disabled = running
	_bar.visible = running
	_bar_fill.size.x = roundf((SIZE.x - 4) * clampf(progress, 0.0, 1.0))
	if _glow != nothing_left:
		_glow = nothing_left
		queue_redraw()


func show_round(current: int, rounds: int, tip: String) -> void:
	_round.visible = rounds > 1
	_round.text = "Round %d/%d" % [current, rounds]
	_round.tooltip_text = tip
	# Above "Turn n"; higher when the WISPHALO lines take that room.
	_round.position = Vector2(0, -19 if _words == "" else WORDS.position.y - 18)


## Cards played this turn, for a Lightning deck; below 0 = hidden. `power` 0..1 lights it up (ElementGlow).
func show_cards(count: int, power: float) -> void:
	_cards.visible = count >= 0 and not _words.begins_with("WISPHALO:") # Those lines need the room.
	_cards.text = "Cards this turn: %d" % count
	_cards.modulate = Color.WHITE * (1.0 + power)


## The Mult your heroes will hit with after End turn; 0 = nothing to say (no heroes, or the turn runs).
func show_hero_mult(value: float) -> void:
	_hero_mult.visible = value > 0.0
	_hero_mult.text = "Heroes hit at x%.1f" % value


## WISPHALO: `percent` of max HP is lost at the end of this turn (0 before turn `end_from`);
## `spared`: not by your side;
## `blessed`: your side heals it. Call before `show_turn`.
func show_limit(turn: int, end_from: int, percent: int, spared: bool,
		blessed: bool = false) -> void:
	_words = ""
	var color := UiKit.INK
	var font_size := 17
	var until := end_from - turn
	if percent > 0:
		_words = "WISPHALO: everyone loses %d%% when this turn ends" % percent
		if blessed:
			_words = "WISPHALO: enemies lose %d%%. Your side heals" % percent
		elif spared:
			_words = "WISPHALO: enemies lose %d%%. Your side is spared" % percent
		color = LAST
		font_size = 13
	elif until <= COUNTDOWN:
		_words = "WISPHALO in %d turn%s" % [until, "" if until == 1 else "s"]
		color = LATE
		font_size = 14
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_font_size_override("font_size", font_size)
	button.tooltip_text = "Space or Enter. Your hand stays and everyone fights for one turn.\n" \
		+ "This is turn %d. " % turn + "WISPHALO: from the end of turn %d everyone loses 25%%, then 50%%, 75%% and 100%% of max HP. Bosses lose half." % end_from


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
