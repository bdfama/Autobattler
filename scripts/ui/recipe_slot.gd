class_name RecipeSlot
extends Control
## The recipe slot of the fight screen (338x170): four cells, the wheel at this Mult and the
## known recipes that still fit; a full slot has the "Brew" button. Filled places can be dragged
## to reorder; only the card of this turn can be dragged out or clicked back. The screen calls setup() and then refresh(open) after every
## change; `takes(point)` says whether a dropped card may go in.

signal clicked
## The card of this turn was clicked or dragged out: give it back.
signal take_requested(index: int)
## A filled place was dragged onto another one.
signal move_requested(from: int, to: int)
signal brew_requested
## The book was opened from the slot's "Recipes" button.
signal book_opened(view: RecipeBookView)

const SIZE := Vector2(338, 170)
const CELL := Vector2(72, 54)
const CELLS_AT := Vector2(13, 60)
const CELL_GAP := 80.0
const BREW_AT := Rect2(13, 141, 312, 24)
## The pointer moves this far before a press on a place becomes a drag.
const DRAG_FROM := 8.0

## Skill name -> CardFace info of a hero skill that went in, for the right click.
var skill_faces: Dictionary = {}
## The ban that keeps the slot shut ("Closed Book"), else "".
var closed: String = ""
var _rules: RecipeRules
var _book: RecipeBook
var _open := false
var _dragging := false
var _content: Control
var _time := 0.0
var _flash: Tween
var _brew_button: Button
## The filled place under a held left button (-1 = none) and, once dragged, its picture.
var _held := -1
var _held_at := Vector2.ZERO
var _ghost: Control


func setup(rules: RecipeRules, book: RecipeBook) -> RecipeSlot:
	_rules = rules
	_book = book
	name = "RecipeSlot"
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "One card or skill per turn. It stays until you brew, also after the fight."
	_content = Control.new()
	_content.name = "Content"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	var button := RecipeBookButton.new()
	button.position = Vector2(232, 7)
	button.custom_minimum_size = Vector2(96, 26)
	button.size = button.custom_minimum_size
	button.opened.connect(func(view: RecipeBookView) -> void: book_opened.emit(view))
	add_child(button)
	_brew_button = _make_brew_button()
	add_child(_brew_button)
	refresh(false)
	return self


func _ready() -> void:
	(get_node("RecipesButton") as RecipeBookButton).host = get_parent() as Control


func _make_brew_button() -> Button:
	var button := Button.new()
	button.name = "Brew"
	button.position = BREW_AT.position
	button.size = BREW_AT.size
	button.focus_mode = Control.FOCUS_NONE # Space and Enter end the turn.
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Make your super skill. The order counts.\nRight order at Mult %s or more is PERFECT." \
			% RecipeKit.factor_text(CardDB.rules.recipe_perfect_mult)
	# The word is a label: a text of its own would make the button higher than the room there is.
	var word := RecipeKit.text_label("Brew", 20, UiKit.OUTLINE, UiKit.title_font())
	word.name = "Word"
	word.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(word)
	for look: Array in [["normal", Color("ffd23f")], ["hover", Color("ffe38a")], ["pressed", UiKit.TRIM],
			["hover_pressed", UiKit.TRIM], ["disabled", UiKit.TRIM], ["focus", Color(0, 0, 0, 0)]]:
		var style := StyleBoxFlat.new()
		style.bg_color = look[1]
		style.border_color = UiKit.OUTLINE
		style.set_border_width_all(2)
		button.add_theme_stylebox_override(look[0], style)
	button.pressed.connect(func() -> void: brew_requested.emit())
	return button


## A card from the hand is being dragged: the slot lights up.
func set_dragging(on: bool) -> void:
	_dragging = on
	queue_redraw()


func is_highlighted() -> bool:
	return _dragging and _open and _rules.can_slot()


## The filled place at `point` (global), -1 = none.
func cell_at(point: Vector2) -> int:
	for i in _rules.slot.size():
		if Rect2(get_global_rect().position + CELLS_AT + Vector2(i * CELL_GAP, 0), CELL).has_point(point):
			return i
	return -1


## Lets go of a place that is being held or dragged.
func cancel_drag() -> void:
	_held = -1
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


func is_dragging_place() -> bool:
	return _ghost != null


func _input(event: InputEvent) -> void:
	var mouse := event as InputEventMouse
	if _held < 0 or mouse == null:
		return
	if not _open or _held >= _rules.slot.size() or not is_visible_in_tree():
		cancel_drag()
		return
	var point := mouse.global_position
	if mouse is InputEventMouseMotion:
		if _ghost == null and point.distance_to(_held_at) >= DRAG_FROM:
			_start_ghost(_held)
		if _ghost != null:
			_ghost.global_position = point - _ghost.size / 2.0
		return
	var click := mouse as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or click.pressed:
		return
	var from := _held
	var dragged := _ghost != null
	cancel_drag()
	var gives_back := _rules.can_take_back(from)
	if not dragged:
		if gives_back and cell_at(point) == from:
			take_requested.emit(from)
	elif get_global_rect().has_point(point):
		var column := floori((point.x - get_global_rect().position.x - CELLS_AT.x + (CELL_GAP - CELL.x) / 2.0) / CELL_GAP)
		var to := clampi(column, 0, _rules.slot.size() - 1)
		if to != from:
			move_requested.emit(from, to)
	elif gives_back:
		take_requested.emit(from)


func _start_ghost(index: int) -> void:
	var entry := _rules.slot[index]
	var art: Texture2D = entry["art"]
	_ghost = TeamScreen.picture(art, Rect2(Vector2.ZERO, Vector2(56, 56)), true) if art != null \
			else RecipeKit.icon(entry["element"], 48)
	_ghost.name = "PlaceGhost"
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.top_level = true
	_ghost.z_index = 6
	add_child(_ghost)


## Draws the slot again; `open` = it is your turn, so cards may go in.
func refresh(open: bool) -> void:
	_open = open
	if not open:
		cancel_drag()
	_brew_button.visible = open and _rules.can_brew()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	var have := _rules.elements()
	if closed != "":
		_show_closed(have.size())
		return
	var fitting := _fitting(have)
	var best: RecipeData = fitting[0] if not have.is_empty() and not fitting.is_empty() else null
	var right := best.right_count(have) if best != null else 0
	var heading := RecipeKit.text_label("Recipe", 22, UiKit.GOLD, UiKit.title_font())
	heading.name = "Heading"
	heading.position = Vector2(13, 7)
	_content.add_child(heading)
	var wheel := _rules.wheel_now()
	var range_label := RecipeKit.text_label("Wheel " + RecipeKit.wheel_range(wheel), 15,
			RecipeKit.wheel_colors(wheel)[2])
	range_label.name = "Wheel"
	range_label.add_theme_font_size_override("font_size", 13)
	# Under the book button, right of the hint.
	range_label.position = Vector2(160, 38)
	range_label.size = Vector2(SIZE.x - 173, 18)
	range_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_content.add_child(range_label)
	var words := "1 card per turn"
	if have.size() == RecipeRules.SIZE:
		words = "Ready: brew it when you like"
	elif _rules.slot_wait():
		words = "Next card: next turn"
	var how := RecipeKit.text_label(words, 14, UiKit.INK if _open else UiKit.MUTED)
	how.name = "How"
	how.position = Vector2(13, 36)
	_content.add_child(how)
	if have.size() == RecipeRules.SIZE:
		var made := _rules.recipe_of(have)
		var shown: RecipeData = made if fitting.has(made) else null
		if shown != null:
			right = shown.right_count(have)
		for i in RecipeRules.SIZE:
			_add_cell(i, shown, right, have.size())
		_add_full_status(shown, right)
	else:
		for i in RecipeRules.SIZE:
			_add_cell(i, best, right, have.size())
		_add_status(have, fitting)
	queue_redraw()


## A boss forbids recipes: its name, dark places and a padlock.
func _show_closed(filled: int) -> void:
	var heading := RecipeKit.text_label(closed, 22, ThreatPanel.BAN_INK, UiKit.title_font())
	heading.name = "Heading"
	heading.position = Vector2(13, 7)
	_content.add_child(heading)
	var how := RecipeKit.text_label("The boss forbids recipes.", 15, UiKit.INK)
	how.name = "How"
	how.position = Vector2(13, 36)
	_content.add_child(how)
	for i in RecipeRules.SIZE:
		_add_cell(i, null, 0, filled)
		(_content.get_node("Cell_%d" % i) as Control).modulate = Color(0.5, 0.5, 0.5)
	var lock := UiKit.lock_mark()
	lock.name = "Lock"
	lock.scale = Vector2(2, 2)
	lock.position = Vector2(SIZE.x / 2.0 - 14, 72)
	_content.add_child(lock)
	queue_redraw()


## The known recipes a card of this element still fits, for the cards in the hand.
func fits(element: int) -> Array[RecipeData]:
	var have := _rules.elements()
	if have.size() >= RecipeRules.SIZE:
		return [] as Array[RecipeData]
	have.append(element)
	return _fitting(have)


## True when a card let go at `point` (global) goes into the slot.
func takes(point: Vector2) -> bool:
	return is_visible_in_tree() and _open and _rules.can_slot() and get_global_rect().has_point(point)


func flash() -> void:
	if _flash != null:
		_flash.kill()
	modulate = Color(1.8, 1.7, 1.3)
	_flash = create_tween()
	_flash.tween_property(self, "modulate", Color.WHITE, 0.35)


## Known recipes these elements are part of, the one with the most cards in order first.
func _fitting(have: Array[int]) -> Array[RecipeData]:
	var result: Array[RecipeData] = []
	for recipe in _rules.list():
		if _book.known(recipe.id) and recipe.missing(have) != null:
			result.append(recipe)
	result.sort_custom(func(a: RecipeData, b: RecipeData) -> bool:
		var first := a.right_count(have)
		var second := b.right_count(have)
		return first > second if first != second else _book.order_known(a.id) > _book.order_known(b.id))
	return result


## What a brew of the full slot does.
func _add_full_status(recipe: RecipeData, right: int) -> void:
	if recipe == null:
		var note := RecipeKit.text_label("No recipe you know. Try it!", 15, UiKit.INK if _open else UiKit.MUTED)
		note.name = "Note"
		note.position = Vector2(13, 116)
		_content.add_child(note)
		return
	_add_row(0, recipe, [], "Right order!" if right == RecipeRules.SIZE else "Wrong order: half damage", 116)


func _add_cell(index: int, best: RecipeData, right: int, filled: int) -> void:
	var cell := Panel.new()
	cell.name = "Cell_%d" % index
	cell.position = CELLS_AT + Vector2(index * CELL_GAP, 0)
	cell.size = CELL
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gold := index < right
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0c1418")
	style.border_color = UiKit.TRIM_LIGHT if gold else (UiKit.TRIM if index < filled else
			(Color("5f8f8c") if _open else Color("45504f")))
	style.set_border_width_all(4 if gold else 2)
	cell.add_theme_stylebox_override("panel", style)
	cell.set_meta(&"gold", gold)
	_content.add_child(cell)
	if index < filled:
		var entry := _rules.slot[index]
		var art: Texture2D = entry["art"]
		if art != null:
			var picture := TeamScreen.picture(art, Rect2(Vector2(4, 4), CELL - Vector2(8, 8)), true)
			picture.clip_contents = true
			cell.add_child(picture)
		var side := 24 if art != null else 34
		var mark: Control = RecipeKit.any_element(side) if _rules.elements()[index] == RecipeData.ANY else RecipeKit.icon(entry["element"], side)
		mark.position = CELL - Vector2(side + 2, side + 2) if art != null else (CELL - Vector2(side, side)) / 2.0
		cell.add_child(mark)
		var face: Dictionary = FightCards.card_face(entry["card"]) if entry["card"] != null \
				else skill_faces.get(entry["name"], {})
		cell.gui_input.connect(func(event: InputEvent) -> void:
			if not face.is_empty() and CardZoom.wants(event):
				cell.accept_event()
				CardZoom.open_face(self, face))
		cell.tooltip_text = "%s\n%s" % [entry["name"], "Put in this turn: click to take it back.\nDrag to reorder."
				if _rules.can_take_back(index) else "Stays until you brew, also after the fight.\nDrag to reorder."]
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed and _open:
				cell.accept_event()
				_held = index
				_held_at = click.global_position)
	elif best != null and index == filled and right == filled and index < _book.order_known(best.id):
		var ghost := RecipeKit.icon(best.order[index], 32, 0.38)
		ghost.name = "Ghost"
		ghost.position = (CELL - Vector2(32, 32)) / 2.0
		cell.add_child(ghost)


func _add_status(have: Array[int], fitting: Array[RecipeData]) -> void:
	if have.is_empty() or fitting.is_empty():
		var words := "No recipe you know. Try something new?"
		if have.is_empty():
			words = "4 elements make a super skill." if _open else "Wait for your turn."
		var note := RecipeKit.text_label(words, 15, UiKit.INK if _open else UiKit.MUTED)
		note.name = "Note"
		note.position = Vector2(13, 123)
		_content.add_child(note)
		return
	for i in mini(2, fitting.size()):
		var recipe := fitting[i]
		var bonus := recipe.right_count(have)
		_add_row(i, recipe, recipe.missing(have), "%d in order" % bonus if bonus > 0 else "", 119 + i * 23)


func _add_row(index: int, recipe: RecipeData, missing: Array, gain_words: String, top: float) -> void:
	var row := HBoxContainer.new()
	row.name = "Fit_%d" % index
	row.position = Vector2(13, top)
	row.size = Vector2(SIZE.x - 26, 20)
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := RecipeKit.text_label(recipe.display_name, 15, UiKit.INK, UiKit.heading_font())
	title.name = "Title"
	UiKit.fit_label(title, 160, 11)
	row.add_child(title)
	for element: int in missing:
		row.add_child(RecipeKit.icon(element, 18))
	if gain_words != "":
		var gain := RecipeKit.text_label(gain_words, 16, UiKit.GOLD, UiKit.title_font())
		gain.name = "Gain"
		gain.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		row.add_child(gain)
	_content.add_child(row)


func _process(delta: float) -> void:
	if _dragging:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var full := _rules.slot.size() >= RecipeRules.SIZE
	var lit := is_highlighted()
	var border := UiKit.TRIM_LIGHT if full or lit else (UiKit.GLOW if _open else Color("55605f"))
	draw_style_box(UiKit.panel_style(UiKit.INSET, border), Rect2(Vector2.ZERO, SIZE))
	if lit:
		var pulse := 0.5 + 0.5 * sin(_time * 7.0)
		draw_rect(Rect2(Vector2(-4, -4), SIZE + Vector2(8, 8)), Color(UiKit.GLOW, 0.5 + 0.5 * pulse), false, 5.0)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		accept_event()
		clicked.emit()
