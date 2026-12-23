class_name RecipePagePicker
extends Control
## Full-screen overlay: take 1 of the offered recipe pages ("Page_<i>") or skip. A page learns a
## new recipe or gives a known one a level for this run. Emits `finished` with a message ("" when
## skipped) and frees itself.

signal finished(message: String)

const CARD := Vector2(300, 236)

var _title: String
var _recipes: Array[RecipeData] = []
## func(index: int) -> bool
var _take: Callable
var _skip_offer: Callable
var _done := false


func setup(title: String, recipes: Array[RecipeData], take: Callable, skip_offer: Callable = Callable()) -> RecipePagePicker:
	_title = title
	_recipes = recipes.duplicate()
	_take = take
	_skip_offer = skip_offer
	name = "RecipePagePicker"
	return self


## The offer of the run (elites and bosses).
static func open_offer(host: Control) -> RecipePagePicker:
	if RunState.recipe_offer.is_empty():
		return null
	var picker := RecipePagePicker.new().setup("Choose a page", RunState.recipe_offer,
			RunState.take_recipe_offer, RunState.skip_recipe_offer)
	host.add_child(picker)
	return picker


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
	var hint := UiKit.label("Learn a recipe, or upgrade one you know for this run.", 17, UiKit.MUTED)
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
	var known := RecipeKit.book().known(recipe.id)
	var level := int(RunState.recipe_levels.get(recipe.id, 1))
	var what := "Lv %d to Lv %d: +%d%% damage" % [level, level + 1, roundi(RunState.rules.recipe_level_bonus * 100.0)] \
			if known else "New recipe"
	var head := RecipeKit.big_label(what, 28, UiKit.BETTER if known else UiKit.GLOW)
	head.name = "What"
	head.position = Vector2(10, 18)
	head.size = Vector2(CARD.x - 20, 32)
	page.add_child(head)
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
	var words := "%s %s" % [RecipeKit.hits_text(recipe), recipe.text]
	var rules := RulesText.create(words, CardData.Element.NEUTRAL, CARD.x - 36, 16, UiKit.INK, true)
	rules.name = "Text"
	rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rules.position = Vector2(18, 154)
	rules.size = Vector2(CARD.x - 36, 70)
	page.add_child(rules)
	return page


func _pick(index: int) -> void:
	if _done or not _take.call(index):
		return
	Sfx.play("relic")
	var recipe := _recipes[index]
	var level := int(RunState.recipe_levels.get(recipe.id, 1))
	_finish("Upgraded: %s." % recipe.display_name if level > 1 else "Learned: %s." % recipe.display_name)


func _skip() -> void:
	if _done:
		return
	if _skip_offer.is_valid():
		_skip_offer.call()
	_finish("")


func _finish(message: String) -> void:
	_done = true
	finished.emit(message)
	queue_free()
