class_name RecipeBookView
extends Control
## The book of this Player over the whole screen: two pages, one row per recipe. Known ones show
## the elements (in order as far as found), hinted ones three of them, the others nothing.
## The tree stands still while it is open, so it is safe over a fight. Esc or Close frees it.

const PAGE := Vector2(612, 634)
const ROWS := 13
const ROW := Vector2(592, 47)

var _was_paused := false
## Recipes a boss tore out in the fight this book was opened in.
var _eaten: Array[StringName] = []


static func open(host: Control) -> RecipeBookView:
	var view := RecipeBookView.new()
	view.name = "RecipeBook"
	host.add_child(view)
	return view


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fight := get_parent().get("sim") as BattleSim
	if fight != null:
		_eaten = fight.recipes.eaten
	_was_paused = get_tree().paused
	get_tree().paused = true
	top_level = true
	z_index = 160 # Above the team screen and the pickers.
	position = Vector2.ZERO
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.97)
	shade.size = size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var recipes := RunState.recipes()
	var book := RecipeKit.book()
	var heading := RecipeKit.big_label("Secret recipes", 40, UiKit.GOLD)
	heading.position = Vector2(24, 16)
	add_child(heading)
	var count := RecipeKit.text_label("%d of %d found" % [book.count(), recipes.size()], 20, UiKit.TRIM_LIGHT)
	count.name = "Count"
	count.position = Vector2(300, 28)
	add_child(count)
	var close := UiKit.button("Close", queue_free, 120)
	close.name = "Close"
	close.position = Vector2(1136, 16)
	add_child(close)
	var rank := func(recipe: RecipeData) -> int:
		return 0 if book.known(recipe.id) else (1 if not book.hint(recipe.id).is_empty() else 2)
	var sorted: Array[RecipeData] = []
	for group in 3:
		sorted.append_array(recipes.filter(func(r: RecipeData) -> bool: return rank.call(r) == group))
	for page in 2:
		var panel := Panel.new()
		panel.name = "Page_%d" % page
		panel.position = Vector2(22 + page * (PAGE.x + 12), 72)
		panel.size = PAGE
		panel.add_theme_stylebox_override("panel", UiKit.big_panel_style(UiKit.INSET))
		add_child(panel)
		for i in ROWS:
			var index := page * ROWS + i
			if index < sorted.size():
				var row := _entry(sorted[index], book)
				row.position = Vector2(10, 12 + i * ROW.y)
				panel.add_child(row)
	book.unseen = false


func _exit_tree() -> void:
	get_tree().paused = _was_paused


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
	if event is InputEventKey:
		get_viewport().set_input_as_handled()


func _entry(recipe: RecipeData, book: RecipeBook) -> Control:
	var row := Control.new()
	row.name = "Entry_%s" % recipe.id
	row.size = ROW
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = Color(UiKit.TRIM_DARK, 0.6)
	line.position = Vector2(0, ROW.y - 1)
	line.size = Vector2(ROW.x, 1)
	row.add_child(line)
	var known := book.known(recipe.id)
	var hint := book.hint(recipe.id)
	var icons: HBoxContainer
	if known:
		icons = RecipeKit.icon_row(recipe, book.order_known(recipe.id), 24)
	else:
		icons = HBoxContainer.new()
		icons.name = "Elements"
		icons.add_theme_constant_override("separation", 3)
		for i in RecipeRules.SIZE:
			icons.add_child(RecipeKit.icon(hint[i], 24) if i < hint.size() else RecipeKit.unknown(24), true)
	icons.position = Vector2(4, 11)
	row.add_child(icons)
	var title := recipe.display_name if known else ("Almost found" if not hint.is_empty() else "Secret recipe")
	var name_label := RecipeKit.text_label(title, 16, UiKit.INK if known else UiKit.MUTED, UiKit.heading_font())
	name_label.name = "Title"
	UiKit.fit_label(name_label, 170, 11)
	row.add_child(name_label)
	var level := int(RunState.recipe_levels.get(recipe.id, 1))
	var percent := RecipeKit.upgrade_percent(recipe) if known else 0
	var upgraded := known and (level > 1 or percent > 0)
	name_label.position = Vector2(118, 5 if upgraded else 13)
	if not known:
		return row
	if recipe.id in _eaten:
		_strike_out(row, icons, name_label)
		return row
	if upgraded:
		var words_up := PackedStringArray()
		if level > 1:
			words_up.append("Lv %d" % level)
		if percent > 0:
			words_up.append("+%d%% damage" % percent)
		var level_label := RecipeKit.text_label("  ".join(words_up), 14, UiKit.BETTER)
		level_label.name = "Level"
		level_label.position = Vector2(118, 26)
		row.add_child(level_label)
	var words := "%s %s" % [RecipeKit.hits_text(recipe), recipe.text]
	var rules := RulesText.create(words, CardData.Element.NEUTRAL, 292, 13, UiKit.INK)
	rules.name = "Text"
	rules.tooltip_text = words
	rules.mouse_filter = Control.MOUSE_FILTER_PASS
	rules.size = Vector2(292, ROW.y - 4)
	var fit := func() -> void: rules.position = Vector2(298, maxf(1.0, (ROW.y - rules.get_content_height()) / 2.0))
	rules.ready.connect(fit)
	rules.position = Vector2(298, 6)
	row.add_child(rules)
	return row


## Crossed out: the Worldeater ate the page.
func _strike_out(row: Control, icons: Control, title: Label) -> void:
	var red := Color("ff6b5a")
	icons.modulate = Color(0.4, 0.4, 0.42)
	title.add_theme_color_override("font_color", UiKit.MUTED)
	title.position.y = 13
	var line := ColorRect.new()
	line.name = "Struck"
	line.color = red
	line.position = Vector2(2, 22)
	line.size = Vector2(286, 3)
	row.add_child(line)
	var note := RecipeKit.text_label("Eaten by the Worldeater", 15, red, UiKit.heading_font())
	note.name = "Eaten"
	note.position = Vector2(298, 13)
	row.add_child(note)
