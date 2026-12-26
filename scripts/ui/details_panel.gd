class_name DetailsPanel
extends Control
## Everything about one enemy, hero or David, right of the field (PanelDock moves it); in the
## middle of the equip screen. Long text scrolls. An enemy's content is EnemyInfo.

## The cross was clicked.
signal close_requested
## "Skills" was clicked.
signal skills_requested(hero: CardInstance)

const SIZE := Vector2(340, 356)
const AT := Vector2(934, 54)
const CONTENT := Rect2(20, 18, 300, 320)
const PICTURE := 100.0

## The gear slot icons of the shown hero (also the empty and locked ones).
var slots: Array[PieceIcon] = []
var _kind: StringName = &""
var _enemy_id: String = ""
var _hero: CardInstance
var _picked: String = "" ## The block of a hero whose text shows.
var _content: VBoxContainer
var _info: EnemyInfo
var _key: Array = []
var _forecast: Dictionary = {} ## TurnForecast.of() of this planning turn.
var _names: Dictionary = {} ## unit id -> name
var _shown_id: String = "" ## Sim id of the shown hero.
var _you_hp: int = 0 ## David's HP in sim points.


func _init() -> void:
	name = "Details"
	position = AT
	size = SIZE
	custom_minimum_size = SIZE
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_content = VBoxContainer.new()
	_content.name = "Content"
	_content.position = CONTENT.position
	_content.size = CONTENT.size
	_content.add_theme_constant_override("separation", 5)
	add_child(_content)
	var close := Button.new()
	close.name = "Close"
	close.icon = UiKit.icon_texture("close", 20)
	close.texture_filter = UiKit.picture_filter(close.icon, 20)
	close.add_theme_constant_override("icon_max_width", 20)
	close.expand_icon = true
	for state: String in ["normal", "hover", "pressed", "focus"]:
		close.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	close.focus_mode = Control.FOCUS_NONE
	close.tooltip_text = "Close"
	close.position = Vector2(SIZE.x - 40, 20)
	close.size = Vector2(20, 20)
	close.pressed.connect(close_requested.emit)
	add_child(close)


func _draw() -> void:
	draw_style_box(UiKit.big_panel_style(), Rect2(Vector2.ZERO, SIZE))


## &"enemy", &"hero" or &"" while closed.
func shown() -> StringName:
	return _kind if visible else &""


func enemy_id() -> String:
	return _enemy_id if shown() == &"enemy" else ""


func enemy_info() -> EnemyInfo:
	return _info if shown() == &"enemy" else null


func close() -> void:
	visible = false


## `sim` is only read. `picture` is the sprite for an enemy without a face.
func show_enemy(sim: BattleSim, unit: BattleUnit, picture: Texture2D, fighting: bool) -> void:
	_clear()
	_kind = &"enemy"
	_enemy_id = unit.id
	_hero = null
	_key.clear()
	_info = EnemyInfo.new().setup(sim, unit, picture, fighting)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(_info)
	visible = true


## Fills the panel with a hero or David; `unit` holds the stats to show. Does not open it.
func show_hero(hero: CardInstance, unit: BattleUnit) -> void:
	var scrolled := 0
	var old := _content.find_child("Body", true, false) as ScrollContainer
	if old != null and hero == _hero and _kind == &"hero":
		scrolled = old.scroll_vertical
	elif hero != _hero:
		_picked = ""
	_clear()
	_kind = &"hero"
	_enemy_id = ""
	_hero = hero
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_content.add_child(top)
	top.add_child(_picture(hero))
	top.add_child(_head(hero, unit))
	_content.add_child(HSeparator.new())
	var blocks := _blocks(hero, unit)
	if blocks.size() > 1:
		_content.add_child(_buttons(hero, unit, blocks))
	var scroll := ScrollContainer.new()
	scroll.name = "Body"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 4)
	scroll.add_child(body)
	_shown_id = unit.id
	_fill_this_turn(body, hero)
	for block: Dictionary in blocks:
		if blocks.size() == 1 or block["key"] == _picked:
			body.add_child(_block_view(block))
	_add_about(body, hero)
	if not hero.is_you or hero.item_slots() > 0:
		_content.add_child(_gear(hero))
	if scrolled > 0:
		scroll.set_deferred(&"scroll_vertical", scrolled)


## What the planned turn takes from your side; the shown hero lists it under "This turn".
func show_forecast(forecast: Dictionary, names: Dictionary, you_hp: int) -> void:
	if forecast == _forecast:
		return
	_forecast = forecast.duplicate(true)
	_names = names
	_you_hp = you_hp
	var body := _content.find_child("Body", true, false)
	if shown() != &"hero" or body == null or body.get_child_count() == 0:
		return
	_fill_this_turn(body.get_child(0), _hero)


func _fill_this_turn(body: Node, hero: CardInstance) -> void:
	var old := body.find_child("ThisTurn", false, false)
	if old != null:
		body.remove_child(old)
		old.queue_free()
	var entry: Dictionary = _forecast.get(_shown_id, {})
	if entry.get("total", 0) <= 0:
		return
	var list := HeroLoss.list_of(entry, _names, _you_hp if hero.is_you else -1)
	body.add_child(list)
	body.move_child(list, 0)


func _clear() -> void:
	slots.clear()
	_info = null
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


func _picture(hero: CardInstance) -> Control:
	var face := PlayerClassData.you_portrait() if hero.is_you else null
	if face != null:
		var picture := EnemyTile._picture(face, PICTURE)
		picture.custom_minimum_size = picture.size
		return picture
	if hero.is_you:
		return PieceIcon.make_you_picture(64)
	return PieceIcon.make_hero_picture(hero.data, PICTURE, 48 if hero.data.unit.hero_class != null else 64,
		UnitSprite.merged_look(hero), hero.level, 40)


func _head(hero: CardInstance, unit: BattleUnit) -> Control:
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 1)
	var title := PlayerClassData.you_name() if hero.is_you else hero.data.display_name
	var name_label := UiKit.heading(title, 22, UiKit.GOLD)
	UiKit.fit_label(name_label, CONTENT.size.x - PICTURE - 34.0, 15)
	head.add_child(name_label)
	var kind := HBoxContainer.new()
	kind.add_theme_constant_override("separation", 4)
	head.add_child(kind)
	if hero.is_you:
		kind.add_child(UiKit.label(RunState.player_class.display_name if RunState.player_class != null else "", 15, UiKit.MUTED))
	else:
		# A merged hero shows no element.
		if unit.defense_element() != CardData.Element.NEUTRAL:
			kind.add_child(HeroPanel.element_icon(unit.defense_element(), 18))
		kind.add_child(UiKit.label("Lv %d %s" % [hero.level, UnitData.class_name_of(hero.data.unit.unit_class)], 15, UiKit.MUTED))
	var grid := GridContainer.new()
	grid.name = "Stats"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 1)
	for entry: Array in HeroPanel.stat_rows(unit, hero.is_you):
		if hero.is_you and str(entry[1]) == "-":
			continue
		grid.add_child(UiKit.stat(entry[0], str(entry[1]), 15, UiKit.INK, HeroPanel.stat_tip(entry[0], unit)))
	head.add_child(grid)
	return head


## The named texts; David also has his two own skills.
func _blocks(hero: CardInstance, unit: BattleUnit) -> Array:
	var halves := HeroPanel.blocks_of(hero, unit)
	var list: Array = []
	list.append_array(halves[0])
	list.append_array(halves[1])
	if hero.is_you:
		for card: CardData in RunState.player_skills:
			var info := SkillInfo.of_player(CardInstance.new(card))
			list.append({"name": info["title"], "text": info["text"], "element": info["element"], "info": info})
	var keys: PackedStringArray = []
	for block: Dictionary in list:
		var title: String = block["name"]
		if block.has("title"):
			title += ": " + String(block["title"])
		block["key"] = title if title != "" else String(block["text"])
		block["label"] = String(block.get("title", title))
		keys.append(block["key"])
	if not list.is_empty() and not keys.has(_picked):
		_picked = keys[0]
	return list


func _buttons(hero: CardInstance, unit: BattleUnit, blocks: Array) -> Control:
	var grid := GridContainer.new()
	grid.name = "Blocks"
	grid.columns = 2 if blocks.size() <= 4 else 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	for block: Dictionary in blocks:
		var words: String = block["label"] if block["label"] != "" else "Ability"
		var button := UiKit.button(words, func() -> void:
			_picked = block["key"]
			show_hero(hero, unit), 0)
		button.name = "Block%d" % grid.get_child_count()
		button.custom_minimum_size = Vector2((CONTENT.size.x - 4.0 * (grid.columns - 1)) / grid.columns, 32)
		button.clip_text = true
		button.add_theme_font_size_override("font_size", 15)
		button.tooltip_text = words
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.button_pressed = block["key"] == _picked
		grid.add_child(button)
	return grid


func _block_view(entry: Dictionary) -> Control:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	var title: String = entry["key"] if entry["name"] != "" else ""
	if title != "":
		var color := UiKit.FUSION_TRIM if entry.get("fusion", false) else UiKit.GOLD
		if SkillInfo.is_legendary(entry.get("info", {})):
			title = "LEGENDARY · " + title
			color = SkillInfo.legendary_color()
		var name_label := UiKit.heading(title, 17, color)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.custom_minimum_size = Vector2(150, 0) # Else it wraps per letter before layout.
		block.add_child(name_label)
	if entry["text"] != "":
		var text := RulesText.create(entry["text"], entry["element"], 0.0, 17)
		text.tooltip_text = entry["text"]
		text.mouse_filter = Control.MOUSE_FILTER_PASS
		block.add_child(text)
	if entry.has("info"):
		for child: Control in block.get_children():
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		SkillInfo.attach(block, entry["info"])
	return block


## Gold traits, where a hero stands best and where it comes from, and the button to its skills.
func _add_about(body: VBoxContainer, hero: CardInstance) -> void:
	var gold := HeroPanel.gold_lines(hero)
	if not gold.is_empty():
		body.add_child(HeroPanel.gold_row(gold))
	if hero.is_you:
		return
	var about := "Best in: %s" % UnitData.zone_name(hero.data.unit.preferred_zone)
	if hero.origin != CardInstance.Origin.NONE:
		about += " · " + hero.origin_name()
	body.add_child(UiKit.label(about, 15, UiKit.MUTED))
	if hero.data.unit.hero_class != null:
		var choose := UiKit.button("Skills" if not hero.uses_kit() else "All it does", func() -> void: skills_requested.emit(hero), 120)
		choose.name = "Skills"
		choose.custom_minimum_size.y = 30
		choose.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		choose.tooltip_text = "See its CARDs, ULTIMATE, SKILLs and PASSIVEs, also those of the next levels." if hero.uses_kit() else "See all skills of this hero. From level 3 you choose which 3 it uses."
		body.add_child(choose)


func _gear(hero: CardInstance) -> Control:
	var rules := RunState.rules
	var count := maxi(RunState.max_level_of(hero.data) if hero.data != null else rules.max_level, hero.item_slots())
	var scroll := ScrollContainer.new()
	scroll.name = "Gear"
	scroll.custom_minimum_size = Vector2(0, PieceIcon.SIZE.y + 2)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	scroll.add_child(row)
	for i in count:
		var icon := PieceIcon.new()
		icon.slot = i
		icon.locked = i >= hero.item_slots()
		icon.setup(hero.items[i] if i < hero.items.size() else null, HeroPanel.slot_caption(hero, i))
		if icon.locked:
			icon.modulate = Color(1, 1, 1, 0.45)
		row.add_child(icon)
		slots.append(icon)
	return scroll
