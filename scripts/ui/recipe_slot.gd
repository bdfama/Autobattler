class_name RecipeSlot
extends Control
## The recipe slot of the fight screen (338x170): four cells, the wheel at this Mult and the
## known recipes that still fit. The screen calls setup() and then refresh(open) after every
## change; `takes(point)` says whether a dropped card may go in.

signal clicked
## A filled place with a card was clicked: give it back.
signal take_requested(index: int)
## The book was opened from the slot's "Recipes" button.
signal book_opened(view: RecipeBookView)

const SIZE := Vector2(338, 170)
const CELL := Vector2(72, 54)
const CELLS_AT := Vector2(13, 60)
const CELL_GAP := 80.0

## Skill name -> CardFace info of a hero skill that went in, for the right click.
var skill_faces: Dictionary = {}
var _rules: RecipeRules
var _book: RecipeBook
var _open := false
var _dragging := false
var _content: Control
var _time := 0.0
var _flash: Tween


func setup(rules: RecipeRules, book: RecipeBook) -> RecipeSlot:
	_rules = rules
	_book = book
	name = "RecipeSlot"
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	refresh(false)
	return self


func _ready() -> void:
	(get_node("RecipesButton") as RecipeBookButton).host = get_parent() as Control


## A card from the hand is being dragged: the slot lights up.
func set_dragging(on: bool) -> void:
	_dragging = on
	queue_redraw()


func is_highlighted() -> bool:
	return _dragging and _open


## Draws the slot again; `open` = it is your turn, so cards may go in.
func refresh(open: bool) -> void:
	_open = open
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	var have := _rules.elements()
	var fitting := _fitting(have)
	var best: RecipeData = fitting[0] if not have.is_empty() and not fitting.is_empty() else null
	var right := best.right_count(have) if best != null else 0
	var heading := RecipeKit.text_label("Recipe slot, free", 22, UiKit.GOLD, UiKit.title_font())
	heading.name = "Heading"
	heading.position = Vector2(13, 7)
	_content.add_child(heading)
	var wheel := _rules.wheel_now()
	var range_label := RecipeKit.text_label("Wheel " + RecipeKit.wheel_range(wheel), 15,
			RecipeKit.wheel_colors(wheel)[2])
	range_label.name = "Wheel"
	range_label.add_theme_font_size_override("font_size", 13)
	range_label.position = Vector2(160, 13)
	_content.add_child(range_label)
	var how := RecipeKit.text_label("Drag a card here.", 14, UiKit.INK if _open else UiKit.MUTED)
	how.name = "How"
	how.position = Vector2(13, 36)
	_content.add_child(how)
	for i in RecipeRules.SIZE:
		_add_cell(i, best, right, have.size())
	_add_status(have, fitting)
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
		var mark := RecipeKit.icon(entry["element"], side)
		mark.position = CELL - Vector2(side + 2, side + 2) if art != null else (CELL - Vector2(side, side)) / 2.0
		cell.add_child(mark)
		var back: bool = entry["card"] != null
		var face: Dictionary = FightCards.card_face(entry["card"]) if back else skill_faces.get(entry["name"], {})
		cell.gui_input.connect(func(event: InputEvent) -> void:
			if not face.is_empty() and CardZoom.wants(event):
				cell.accept_event()
				CardZoom.open_face(self, face))
		cell.tooltip_text = "%s\n%s" % [entry["name"], "Click to take it back" if back else "A hero skill stays in"]
		cell.mouse_filter = Control.MOUSE_FILTER_STOP if back else Control.MOUSE_FILTER_PASS
		if back:
			cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			cell.gui_input.connect(func(event: InputEvent) -> void:
				var click := event as InputEventMouseButton
				if click != null and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
					cell.accept_event()
					take_requested.emit(index))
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
		var row := HBoxContainer.new()
		row.name = "Fit_%d" % i
		row.position = Vector2(13, 119 + i * 23)
		row.size = Vector2(SIZE.x - 26, 20)
		row.add_theme_constant_override("separation", 4)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var title := RecipeKit.text_label(recipe.display_name, 15, UiKit.INK, UiKit.heading_font())
		title.name = "Title"
		UiKit.fit_label(title, 160, 11)
		row.add_child(title)
		for element: int in recipe.missing(have):
			row.add_child(RecipeKit.icon(element, 18))
		var bonus := recipe.right_count(have)
		if bonus > 0:
			var gain := RecipeKit.text_label("+%d Mult" % bonus, 20, UiKit.GOLD, UiKit.title_font())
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
