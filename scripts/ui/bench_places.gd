class_name BenchPlaces
extends BoxContainer
## The bench as `rules.bench_places` places, each with its hero and the passive it gives the
## team (BenchRules). Heroes beyond those places (old saves) are named as giving nothing.
## For classes that place their heroes (David).

const HINT := "The bench is locked now."
const TIP := "Benched heroes give the whole team a passive. Swap field and bench before Start battle."
const PICTURE := 40

var _width: float
## Stacked with a picture, else side by side and narrow.
var _pictures: bool


func setup(width: float, stacked: bool = true) -> BenchPlaces:
	name = "BenchPlaces"
	vertical = stacked
	_width = width
	_pictures = stacked
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6 if stacked else 8)
	return self


## The benched heroes in the order BattleSim.set_bench reads them.
static func benched() -> Array[CardInstance]:
	return RunState.bench().filter(func(c: CardInstance) -> bool:
		return c.data.kind == CardData.Kind.HERO and not c.data.is_totem())


func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var heroes := benched()
	var places: int = RunState.rules.bench_places
	for i in places:
		add_child(_place(i, heroes[i] if i < heroes.size() else null))
	if heroes.size() > places:
		var names := ", ".join(heroes.slice(places).map(func(c: CardInstance) -> String: return c.base_name()))
		var extra := UiKit.label("No passive: %s (only %d bench places count)" % [names, places], 15, UiKit.WORSE)
		extra.name = "Extra"
		extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		extra.custom_minimum_size.x = _width
		if vertical:
			add_child(extra)
		else:
			tooltip_text = extra.text
			extra.free()


func _place(index: int, hero: CardInstance) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Place%d" % index
	var style := UiKit.panel_style(Color(UiKit.PANEL, 0.94), UiKit.TRIM if hero != null else UiKit.TRIM_DARK, 2)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(_width, 0)
	panel.tooltip_text = TIP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var text_width := _width - 22.0
	if _pictures and hero != null:
		var picture := PieceIcon.make_picture(hero.data, PICTURE, UnitSprite.merged_look(hero), hero.level)
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(picture)
		text_width -= PICTURE + 6
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var title := UiKit.heading("Bench %d: empty" % (index + 1) if hero == null else "%s Lv %d" % [hero.base_name(), hero.level],
		16, UiKit.MUTED if hero == null else UiKit.GOLD)
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fit_label(title, text_width, 15)
	column.add_child(title)
	var passive := "No passive" if hero == null else BenchRules.describe(hero)
	if hero != null:
		for perk in hero.perks:
			if perk.description.begins_with(MoneyRules.BENCH_TEXT):
				passive += ". " + perk.description
	var text := RulesText.create(passive, CardData.Element.NEUTRAL, text_width, 15,
		UiKit.MUTED if hero == null else UiKit.INK)
	text.name = "Passive"
	column.add_child(text)
	return panel
