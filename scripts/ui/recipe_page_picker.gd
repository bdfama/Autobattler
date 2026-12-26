class_name RecipePagePicker
extends Control
## Full-screen overlay of the recipe pack: learn 1 of its recipes ("Page_<i>") or skip. Emits
## `finished` with a message ("" when skipped) and frees itself.

signal finished(message: String)

const CARD := Vector2(300, 236)

var _title: String
var _recipes: Array[RecipeData] = []
## func(index: int) -> bool
var _take: Callable
var _done := false


func setup(title: String, recipes: Array[RecipeData], take: Callable) -> RecipePagePicker:
	_title = title
	_recipes = recipes.duplicate()
	_take = take
	name = "RecipePagePicker"
	return self


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var column := UiKit.centered_column(self, 20)
	column.add_child(UiKit.title(_title))
	var hint := UiKit.label("Learn a recipe.", 17, UiKit.MUTED)
	hint.name = "Why"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	column.add_child(row)
	for i in _recipes.size():
		row.add_child(_page(i))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	foot.add_child(TeamScreen.deck_button(self))
	var skip := UiKit.button("Skip", _skip, 140)
	skip.name = "Skip"
	skip.tooltip_text = "Take no page"
	foot.add_child(skip)
	column.add_child(foot)


func _page(index: int) -> Button:
	var recipe := _recipes[index]
	var page := Button.new()
	page.name = "Page_%d" % index
	page.custom_minimum_size = CARD
	page.add_theme_stylebox_override("normal", UiKit.big_panel_style(UiKit.PANEL))
	page.add_theme_stylebox_override("hover", UiKit.big_panel_style(UiKit.DEEP_TEAL, UiKit.GOLD))
	page.add_theme_stylebox_override("pressed", UiKit.big_panel_style(UiKit.INSET, UiKit.GOLD))
	page.pressed.connect(_pick.bind(index))
	_add_head(page, "New recipe", UiKit.GLOW)
	var icons := RecipeKit.icon_row(recipe, 4, 44, 8)
	icons.position = Vector2((CARD.x - 200) / 2.0, 62)
	page.add_child(icons)
	var title := RecipeKit.text_label(recipe.display_name, 21, UiKit.INK, UiKit.heading_font())
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiKit.fit_label(title, CARD.x - 28, 13)
	title.position = Vector2(14, 118)
	title.size = Vector2(CARD.x - 28, 28)
	page.add_child(title)
	var words := PlayerClassData.fill_you("%s %s %s" % [RecipeKit.hits_text(recipe), recipe.text,
		RecipeRules.heal_line(recipe, RunState.max_hp)])
	var rules := RulesText.create(words, CardData.Element.NEUTRAL, CARD.x - 36, 16, UiKit.INK, true)
	rules.name = "Text"
	rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rules.position = Vector2(18, 154)
	rules.size = Vector2(CARD.x - 36, 70)
	page.add_child(rules)
	return page


func _add_head(page: Button, text: String, color: Color) -> void:
	var head := RecipeKit.big_label(text, 28, color)
	head.name = "What"
	head.position = Vector2(10, 18)
	head.size = Vector2(CARD.x - 20, 32)
	page.add_child(head)


func _pick(index: int) -> void:
	if _done or not _take.call(index):
		return
	Sfx.play("relic")
	_finish("Learned: %s." % _recipes[index].display_name)


func _skip() -> void:
	if not _done:
		_finish("")


func _finish(message: String) -> void:
	_done = true
	finished.emit(message)
	queue_free()
