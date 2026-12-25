class_name RecipePagePicker
extends Control
## Full-screen overlay: take 1 of the offered recipe pages ("Page_<i>") or skip. A page learns a
## new recipe, gives a known one a level or boosts every recipe with one element for this run. Emits `finished` with a message ("" when
## skipped) and frees itself. `closable` has "Close" instead of "Skip": the offer stays.

signal finished(message: String)

const CARD := Vector2(300, 236)

var _title: String
var _recipes: Array[RecipeData] = []
## func(index: int) -> bool
var _take: Callable
var _skip_offer: Callable
var _done := false
var closable := false
var _why := "" ## Where the offer comes from, "" in a shop.


func setup(title: String, recipes: Array[RecipeData], take: Callable, skip_offer: Callable = Callable()) -> RecipePagePicker:
	_title = title
	_recipes = recipes.duplicate()
	_take = take
	_skip_offer = skip_offer
	name = "RecipePagePicker"
	return self


## The offer of the run (elites and bosses).
static func open_offer(host: Control, p_closable: bool = false) -> RecipePagePicker:
	if RunState.recipe_offer.is_empty():
		return null
	var picker := RecipePagePicker.new().setup("Choose a page", RunState.recipe_offer,
			RunState.take_recipe_offer, RunState.skip_recipe_offer)
	picker.closable = p_closable
	if RunState.current_node >= 0:
		match RunState.map[RunState.current_node].type:
			MapNode.Type.ELITE:
				picker._why = "Elite defeated"
			MapNode.Type.BOSS:
				picker._why = "Boss defeated"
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
	var upgrades := _recipes.all(func(r: RecipeData) -> bool: return r.is_boost() or RecipeKit.book().known(r.id))
	var words := "Upgrade your recipes for this run." if upgrades \
			else "Learn a recipe, or upgrade one you know for this run."
	if _why != "":
		words = "%s: %s" % [_why, words.left(1).to_lower() + words.substr(1).trim_suffix(".")]
	var hint := UiKit.label(words, 17, UiKit.MUTED)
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
	if closable:
		skip.visible = false
		var shut := UiKit.button("Close", queue_free, 140)
		shut.name = "CloseChoice"
		foot.add_child(shut)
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
	if recipe.is_boost():
		_fill_boost(page, recipe)
		return page
	var known := RecipeKit.book().known(recipe.id)
	var level := int(RunState.recipe_levels.get(recipe.id, 1))
	var percent := roundi(RunState.rules.recipe_level_bonus * 100.0)
	var what := "Lv %d: %s" % [level + 1, "double damage" if percent == 100 else "+%d%% damage" % percent] \
			if known else "New recipe"
	_add_head(page, what, UiKit.BETTER if known else UiKit.GLOW)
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


## An upgrade page of an element: its icon large.
func _fill_boost(page: Button, recipe: RecipeData) -> void:
	var percent := roundi(RunState.rules.recipe_element_bonus * 100.0)
	_add_head(page, "+%d%% damage" % percent, UiKit.BETTER)
	var mark := RecipeKit.icon(recipe.boost, 80)
	mark.name = "BigElement"
	mark.position = Vector2((CARD.x - 80) / 2.0, 56)
	page.add_child(mark)
	var title := RecipeKit.text_label(recipe.display_name, 21, UiKit.INK, UiKit.heading_font())
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(14, 140)
	title.size = Vector2(CARD.x - 28, 28)
	page.add_child(title)
	var rules := RulesText.create(recipe.text, recipe.boost, CARD.x - 36, 16, UiKit.INK, true)
	rules.name = "Text"
	rules.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rules.position = Vector2(18, 170)
	rules.size = Vector2(CARD.x - 36, 26)
	page.add_child(rules)
	var taken := int(RunState.recipe_elements.get(int(recipe.boost), 0))
	if taken > 0:
		var now := RecipeKit.text_label("Now +%d%%" % (percent * taken), 15, UiKit.TRIM_LIGHT)
		now.name = "Now"
		now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		now.position = Vector2(14, 204)
		now.size = Vector2(CARD.x - 28, 20)
		page.add_child(now)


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
	var recipe := _recipes[index]
	var level := int(RunState.recipe_levels.get(recipe.id, 1))
	_finish("Upgraded: %s." % recipe.display_name if level > 1 or recipe.is_boost() else "Learned: %s." % recipe.display_name)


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
