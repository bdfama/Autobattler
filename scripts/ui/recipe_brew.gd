class_name RecipeBrew
extends Control
## The full-screen show of a full slot: the cards, NICE or PERFECT, the order bonus card by
## card, the sum, the wheel. A partial recipe (first 2 or 3 right) is GOOD or GREAT, without wheel. Runs on its own clock in _process, so it plays while the fight
## stands still. A click jumps to the wheel's result, the next one ends it.
## play(RecipeRules.pending(), RecipeBook.note_brew(), slot): pass a copy of `recipes.slot`,
## taken before brew(), for the card pictures.

signal finished

## Seconds: the word, the order bonus, the wheel starts, it stops, done.
const WORD := 0.55
const ORDER := 0.85
const ORDER_GAP := 0.22
const SPIN := 2.05
const STOP := 3.95
const END := 5.0
const MISS_END := 1.9
const NEAR_END := 3.0
const PARTIAL_TOTAL := 2.4
const PARTIAL_END := 4.2
const CARD := Vector2(102, 134)
## Edge of a card that is in the near recipe but not placed right.
const NEAR_COLOR := Color("8fe3dc")

## Battle speed of the fight; above 1 it all goes faster.
var speed := 1.0
var time := 0.0
var _plan: Dictionary = {}
var _note: Dictionary = {}
var _recipe: RecipeData
var _partial: RecipeData
var _column: Control
var _wheel: RecipeWheel
var _word: Label
var _cards: Array[Panel] = []
## The slot entries of the curses this brew burns.
var _burned: Array[Dictionary] = []
var _sums: HBoxContainer
var _result: HBoxContainer
var _done_steps: Dictionary = {}
var _tick := 0
var _over := false


func play(plan: Dictionary, note: Dictionary, cards: Array[Dictionary] = []) -> void:
	_plan = plan
	_note = note
	_recipe = plan["recipe"]
	_partial = plan.get("partial")
	name = "RecipeBrew"
	z_index = 140
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(1280, 720)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.035, 0.047, 0.86)
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_column = Control.new()
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.position.x = 0.0 if _recipe != null else 320.0 # Without a wheel it takes the middle.
	add_child(_column)
	_word = _centered("Word", 104, UiKit.GLOW, Rect2(0, 40, 1280, 110), self)
	var elements: Array = plan["elements"]
	for i in elements.size():
		_add_card(i, elements[i], cards[i] if i < cards.size() else {})
	_burned = cards.filter(func(entry: Dictionary) -> bool:
		return entry.get("card") != null and entry["card"].data.kind == CardData.Kind.CURSE)
	_sums = _row("Sums", Rect2(40, 474, 560, 70), 26)
	_result = _row("Result", Rect2(40, 570, 560, 74), 10)
	if _recipe != null:
		_wheel = RecipeWheel.new()
		_wheel.name = "Wheel"
		_wheel.values = plan["wheel"]
		_wheel.position = Vector2(716, 198)
		_wheel.size = Vector2(430, 430)
		_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_wheel)
	advance(0.0)


## One step of the clock; _process calls it.
func advance(delta: float) -> void:
	if _over or _plan.is_empty():
		return
	time += delta * maxf(1.0, speed * 0.75)
	if _reached(&"word", WORD):
		_show_word()
	if _recipe == null and _partial == null:
		if time >= (NEAR_END if _note.get("near") != null else MISS_END):
			_finish()
		return
	for i in _cards.size():
		if _reached(StringName("card_%d" % i), ORDER + i * ORDER_GAP):
			_mark_card(i)
	if _reached(&"order", ORDER + 0.95):
		_show_order()
	if _partial != null:
		if _reached(&"total", PARTIAL_TOTAL):
			_show_total()
		if time >= PARTIAL_END:
			_finish()
		return
	if time >= SPIN:
		_spin()
	if _reached(&"stop", STOP):
		_show_total()
	if time >= END:
		_finish()


## A click: first to the wheel's result, then done.
func skip() -> void:
	if _over:
		return
	var last: StringName = &"stop" if _recipe != null else (&"total" if _partial != null else &"word")
	if _done_steps.has(last):
		_finish()
		return
	time = STOP if _recipe != null else (PARTIAL_TOTAL if _partial != null else WORD)
	advance(0.0)


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		skip()


func _finish() -> void:
	if _over:
		return
	_over = true
	finished.emit()
	queue_free()


func _reached(step: StringName, at: float) -> bool:
	if time < at or _done_steps.has(step):
		return false
	_done_steps[step] = true
	return true


func _centered(node_name: String, font_size: int, color: Color, area: Rect2, parent: Control) -> Label:
	var label := RecipeKit.big_label("", font_size, color)
	label.name = node_name
	label.position = area.position
	label.size = area.size
	parent.add_child(label)
	return label


func _row(node_name: String, area: Rect2, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = node_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", gap)
	row.position = area.position
	row.size = area.size
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(row)
	return row


func _add_card(index: int, element: int, entry: Dictionary) -> void:
	var card := Panel.new()
	card.name = "Card_%d" % index
	card.position = Vector2(92 + index * (CARD.x + 16), 206)
	card.size = CARD
	card.pivot_offset = CARD / 2.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _card_style(UiKit.TRIM))
	_column.add_child(card)
	var art: Texture2D = entry.get("art")
	if art != null:
		var picture := TeamScreen.picture(art, Rect2(Vector2(5, 5), CARD - Vector2(10, 10)), true)
		picture.clip_contents = true
		card.add_child(picture)
	var mark := RecipeKit.icon(element, 54)
	mark.position = Vector2((CARD.x - 54) / 2.0, CARD.y - 30 if art != null else (CARD.y - 54) / 2.0)
	card.add_child(mark)
	var plus := _centered("Plus", 46, UiKit.GOLD, Rect2(0, -52, CARD.x, 46), card)
	plus.text = ""
	_cards.append(card)


func _card_style(border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = UiKit.INSET
	style.border_color = border
	style.set_border_width_all(4)
	style.shadow_color = UiKit.OUTLINE
	style.shadow_size = 3
	return style


func _pop(control: Control, from: float = 1.7) -> void:
	control.pivot_offset = control.size / 2.0
	var tween := control.create_tween()
	tween.set_parallel()
	tween.tween_property(control, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * from).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate", Color.WHITE, 0.26).from(Color(2, 2, 2))


func _show_word() -> void:
	var title := _centered("Recipe", 46, UiKit.INK, Rect2(40, 366, 560, 50), _column)
	if _recipe != null:
		_word.text = "NICE!"
		Sfx.play("recipe_nice")
		title.text = _recipe.display_name
		if _note.get("is_new", false):
			var fresh := _centered("New", 30, UiKit.GLOW, Rect2(40, 420, 560, 32), _column)
			fresh.text = "New recipe!"
		_add_sum(RecipeKit.factor_text(2.0), "Detonate", true)
	elif _partial != null:
		_word.text = "GREAT!" if _plan["right"] >= 3 else "GOOD!"
		Sfx.play("recipe_nice")
		var known := RecipeKit.book().known(_partial.id)
		title.text = "%s. Your Mult stays." % (_partial.display_name if known else "An unknown recipe")
		title.add_theme_font_size_override("font_size", 34)
		_add_sum(UiKit.number(_plan["worth"]), "4 cards")
	else:
		_word.text = "No recipe"
		_word.add_theme_color_override("font_color", Color("a9b8b6"))
		_word.add_theme_font_size_override("font_size", 76)
		Sfx.play("recipe_miss")
		title.text = "Half damage, no effect. Your Mult stays."
		title.add_theme_font_size_override("font_size", 34)
		if _note.get("near") != null:
			_show_near()
	if not _burned.is_empty():
		var words := "%s burned!" % _burned[0]["name"] if _burned.size() == 1 else "%d curses burned!" % _burned.size()
		var burn := _centered("Burned", 34, UiKit.element_color(CardData.Element.FIRE), Rect2(0, 6, 1280, 40), self)
		burn.text = words
	_pop(_word, 2.0)


## One recipe only. A miss: the three cards of the near one are marked. A partial: only when
## the near recipe is the partial itself, else just that the book has a new hint.
func _show_near() -> void:
	var near: RecipeData = _note["near"]
	var same: bool = _partial != null and _note.get("same", false)
	# A partial has its total in the result row; the line goes below.
	var row := _result if _partial == null else _row("NearRow", Rect2(40, 652, 560, 50), 10)
	if _partial != null and not same:
		if _note.get("new_hint", false):
			var hint := RecipeKit.big_label("New hint in your recipe book.", 26, UiKit.MUTED)
			hint.name = "Hint"
			row.add_child(hint)
		return
	var words := RecipeKit.big_label("3 of 4 elements are right:" if same else "Almost! 3 of 4 are right:",
			36, UiKit.TRIM_LIGHT)
	words.name = "Near"
	row.add_child(words)
	for element: int in _note.get("near_elements", []):
		row.add_child(RecipeKit.icon(element, 38))
	var mark := RecipeKit.unknown(38)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var matches := near.matches(_plan["elements"])
	for i in _cards.size():
		if same and matches[i] == 1:
			_mark_near(i, true)
		elif not same:
			if matches[i] > 0:
				_mark_near(i, false)
			else:
				_cards[i].modulate = Color(0.6, 0.6, 0.6)


## A silver edge; `misplaced` also says why it gives no "+1".
func _mark_near(index: int, misplaced: bool) -> void:
	var card := _cards[index]
	card.add_theme_stylebox_override("panel", _card_style(NEAR_COLOR))
	card.set_meta(&"near", true)
	card.modulate = Color.WHITE
	if misplaced:
		var note := card.get_node("Plus") as Label
		note.add_theme_font_size_override("font_size", 18)
		note.add_theme_color_override("font_color", NEAR_COLOR)
		note.text = "Wrong place"


## The sum so far: the four cards, then one factor per step.
func _add_sum(value: String, caption: String, with_cards: bool = false) -> void:
	if with_cards:
		_add_sum(UiKit.number(_plan["worth"]), "4 cards")
	var column := VBoxContainer.new()
	column.name = "Sum_%s" % caption.replace(" ", "_")
	column.add_theme_constant_override("separation", -4)
	var number := RecipeKit.big_label(value, 44, UiKit.INK)
	number.name = "Value"
	column.add_child(number)
	var under := RecipeKit.text_label(caption, 15, UiKit.MUTED)
	under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(under)
	_sums.add_child(column)


func _mark_card(index: int) -> void:
	var right: int = _plan["right"]
	var good := index < right
	var card := _cards[index]
	card.add_theme_stylebox_override("panel", _card_style(UiKit.TRIM_LIGHT if good else UiKit.DISABLED_TRIM))
	card.set_meta(&"right", good)
	if good:
		(card.get_node("Plus") as Label).text = "+1"
		_pop(card, 1.3)
		Sfx.play("recipe_right_%d" % (index + 1))
	else:
		card.modulate = Color(0.6, 0.6, 0.6)
		if index == right:
			Sfx.play("recipe_wrong")


func _show_order() -> void:
	var right: int = _plan["right"]
	if right == RecipeRules.SIZE:
		_word.text = "PERFECT!"
		_word.add_theme_color_override("font_color", UiKit.GOLD)
		_word.add_theme_font_size_override("font_size", 120)
		Sfx.play("recipe_perfect")
		_pop(_word, 2.0)
	# The Mult with the order bonus; the caption says how much of it the order gave.
	var caption := "Mult" if right == 0 else "Mult (order +%d)" % right
	_add_sum("x%.1f" % _plan["mult"], caption)


func _spin() -> void:
	var share := clampf((time - SPIN) / (STOP - SPIN), 0.0, 1.0)
	var part: int = _plan["part"]
	var eased := 1.0 - pow(1.0 - share, 3.0)
	_wheel.turn_to(_wheel.end_angle(part) * eased, part if share >= 1.0 else -1)
	var top := _wheel.part_at_top()
	if share > 0.0 and share < 1.0 and top != _tick:
		_tick = top
		Sfx.play("recipe_tick")


func _show_total() -> void:
	Sfx.play("recipe_stop")
	if _recipe != null:
		_add_sum(RecipeKit.factor_text(snappedf(_plan["factor"], 0.01)), "Wheel")
	var total := RecipeKit.big_label(UiKit.number(_plan["damage"]), 68, UiKit.GOLD)
	total.name = "Total"
	_result.add_child(total)
	var to := RecipeKit.big_label("to every enemy" if (_recipe if _recipe != null else _partial).hits_all else "to one enemy", 32, UiKit.TRIM_LIGHT)
	to.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_result.add_child(to)
	_pop(_result, 1.4)
	if _partial != null and _note.get("near") != null:
		_show_near()
