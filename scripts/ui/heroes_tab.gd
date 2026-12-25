class_name HeroesTab
extends TeamPanel
## The Heroes tab of TeamScreen: hero tiles, a big portrait, the skills as diamonds with the
## text of the selected one, the gear slots, the bag and the stats. Moving, merging and fusing
## are TeamPanel's.

const TILES := Rect2(48, 94, 290, 544)
const PORTRAIT := Rect2(356, 92, 350, 470)
const DIAMONDS := Rect2(744, 92, 480, 164)
const TEXT_BOX := Rect2(744, 262, 480, 164)
const SLOTS_AT := Vector2(744, 434)
## The gold trait lies over the foot of the portrait picture (in the portrait's space).
const GOLD_AREA := Rect2(28, 0, 294, 356)
const SLOT_SIDE := 108.0
const BAG := Rect2(744, 550, 480, 88)
const STATS := Rect2(40, 648, 1056, 60)
const NOTICE := Rect2(348, 570, 372, 66)
## The two bench places, under the portrait; the notice moves under the tabs then.
const BENCH_AT := Vector2(338, 556)
const BENCH_PLACE_WIDTH := 196.0
const NOTICE_TOP := Rect2(356, 68, 868, 22)
const HELP := "Nature + Mech hero = merge (one per fight)"

## The gear slot icons of the shown hero.
var slots: Array[PieceIcon] = []
## Which of the shown hero's skills is explained.
var skill_index: int = 0
var _blocks: Array = []
var _detail: Control
var _scroll: ScrollContainer
var _text: RichTextLabel
var _title: Label
var _mana: Label
var _notice: Label
var _bench_places: BenchPlaces ## Null for a class that places no heroes.


func _build_view() -> void:
	_bench = PieceArea.new().setup(2, TILES.size, UiKit.TRIM)
	_bench.name = "Heroes"
	_bench.position = TILES.position
	_bench.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_bench.grid.add_theme_constant_override("h_separation", 16)
	_bench.grid.add_theme_constant_override("v_separation", 14)
	_bench.clicked.connect(_on_bench_clicked)
	add_child(_bench)
	_bag = PieceArea.new().setup(6, BAG.size, UiKit.TRIM)
	_bag.name = "Bag"
	_bag.position = BAG.position
	_bag.tooltip_text = "Bag"
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.9), UiKit.TRIM_DARK, 2)
	style.set_content_margin_all(7)
	_bag.add_theme_stylebox_override("panel", style)
	_bag.clicked.connect(_on_bag_clicked)
	_bag.can_drop_check = func(data: Dictionary) -> bool:
		return data.has("card") and RunState.holder_of(data["card"]) != null
	_bag.dropped.connect(func(data: Dictionary) -> void: _unequip(data["card"]))
	add_child(_bag)
	_detail = Control.new()
	_detail.name = "Detail"
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_detail)
	_notice = UiKit.label(HELP, 15, UiKit.MUTED)
	_notice.name = "Notice"
	_notice.position = NOTICE.position
	_notice.size = NOTICE.size
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.mouse_filter = Control.MOUSE_FILTER_PASS
	_notice.tooltip_text = "Click a skill, then a hero, You or a slot. Right click a slot to empty it.\nDrag a hero onto a hero, or a bag skill onto a bag skill."
	add_child(_notice)
	notice.connect(func(text: String) -> void: _notice.text = text)
	if RunState.places_heroes():
		_notice.position = NOTICE_TOP.position
		_notice.size = NOTICE_TOP.size
		_bench_places = BenchPlaces.new().setup(BENCH_PLACE_WIDTH, false)
		_bench_places.position = BENCH_AT
		add_child(_bench_places)


func _add_icon(area: PieceArea, piece: CardInstance, _cost: int) -> PieceIcon:
	var icon: PieceIcon
	if area == _bench:
		icon = HeroTile.new().setup_tile(piece)
		icon.name = "Hero_%d" % piece.uid
	else:
		icon = PieceIcon.new().setup(piece)
		icon.name = "Gear_%d" % piece.uid
	area.grid.add_child(icon)
	return icon


func refresh() -> void:
	super()
	if _bench_places != null:
		_bench_places.rebuild()
	if RunState.bag().is_empty():
		var empty := UiKit.label("Bag empty", 15, UiKit.MUTED)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bag.grid.add_child(empty)
	if selected == null and not RunState.heroes().is_empty():
		select(RunState.heroes()[0])


func _show_hero(hero: CardInstance, unit: BattleUnit) -> void:
	for tile in _bench.grid.get_children():
		if tile is HeroTile and not tile.is_queued_for_deletion():
			tile.set_selected(tile.piece == hero)
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	slots.clear()
	_blocks.clear()
	_scroll = null
	if hero == null:
		return
	if _detail.get_meta(&"uid", -1) != hero.uid:
		skill_index = 0
	_detail.set_meta(&"uid", hero.uid)
	_add_portrait(hero)
	_add_skills(hero, unit)
	_add_slots(hero)
	_add_stats(unit, hero.is_you)


func _add_portrait(hero: CardInstance) -> void:
	var box := Control.new()
	box.name = "Portrait"
	box.position = PORTRAIT.position
	box.size = PORTRAIT.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(box)
	box.add_child(TeamScreen.frame("frame_large_hot", PORTRAIT.size, 30, 2))
	var inside := Rect2(22, 22, 306, 336)
	var portrait := PortraitView.create_player(inside.size) if hero.is_you \
		else PortraitView.create(hero.data.unit, inside.size, hero.origin, UnitSprite.merged_look(hero))
	var player := TeamScreen.player_picture(inside, false) if hero.is_you and portrait == null else null
	if player != null:
		box.add_child(player)
	elif portrait != null:
		portrait.position = inside.position
		box.add_child(portrait)
	else:
		var disc := PieceIcon.make_you_picture(200) if hero.is_you \
			else PieceIcon.make_picture(hero.data, 200, UnitSprite.merged_look(hero), hero.level)
		disc.position = (inside.get_center() - disc.size / 2.0).round()
		box.add_child(disc)
	var gold := HeroPanel.gold_lines(hero)
	if not gold.is_empty():
		_add_gold(box, gold)
	var name_text := PlayerClassData.you_name() if hero.is_you else hero.data.display_name
	var name_label := UiKit.title(name_text)
	name_label.add_theme_font_override("font", UiKit.title_font())
	UiKit.fit_label(name_label, 300, 24)
	_place(box, name_label, Rect2(20, 362, 310, 44))
	var about: PackedStringArray = []
	var zone := ""
	if hero.is_you:
		if RunState.player_class != null:
			about.append(RunState.player_class.display_name)
	else:
		about.append(UnitData.class_name_of(hero.data.unit.unit_class))
		zone = UnitData.zone_name(hero.data.unit.preferred_zone)
		about.append(zone)
	var kind := UiKit.label(" · ".join(about), 17, UiKit.INK)
	kind.tooltip_text = "Best in: %s" % zone if zone != "" else ""
	kind.mouse_filter = Control.MOUSE_FILTER_PASS
	_place(box, kind, Rect2(20, 404, 310, 24))
	if hero.is_you:
		return
	if hero.origin != CardInstance.Origin.NONE:
		var origin := UiKit.label(hero.origin_name(), 15, UiKit.origin_color(hero.origin).lightened(0.35))
		origin.tooltip_text = "Merge one Nature and one Mech hero into a Hybrid."
		origin.mouse_filter = Control.MOUSE_FILTER_PASS
		_place(box, origin, Rect2(100, 426, 150, 20))
	if hero.defense_element() != CardData.Element.NEUTRAL:
		var element := HeroPanel.element_icon(hero.data.element, 44)
		element.tooltip_text = CardData.element_name(hero.data.element)
		element.mouse_filter = Control.MOUSE_FILTER_PASS
		element.position = Vector2(288, 24)
		element.size = Vector2(44, 44)
		box.add_child(element)
	if hero.offstage and not _read_only:
		var along := RunState.companions().has(hero)
		var toggle := UiKit.button("Joins you" if along else "Rests", func() -> void:
			if not RunState.set_companion(hero, not along):
				notice.emit("Only %d heroes can join a fight. Let another one rest first." % RunState.companion_limit())
			refresh()
			select(hero), 110)
		toggle.name = "Companion"
		toggle.tooltip_text = "Heroes that join you give their skill cards in every fight (%d of %d)." % [
			RunState.companions().size(), RunState.companion_limit()]
		toggle.position = Vector2(24, 64)
		box.add_child(toggle)
	if hero.data.unit.hero_class != null:
		var choose := UiKit.button("Skills", func() -> void: _open_skills(hero), 80)
		choose.name = "Skills"
		choose.tooltip_text = "See all skills of this hero. From level 3 you choose which 3 it uses."
		choose.position = Vector2(24, 24)
		choose.custom_minimum_size.y = 34
		box.add_child(choose)


## A dark plate that grows upwards from the foot of the picture with the text.
func _add_gold(box: Control, lines: PackedStringArray) -> void:
	var plate := PanelContainer.new()
	plate.name = "Gold"
	var style := UiKit.panel_style(Color(UiKit.PANEL, 0.94))
	style.set_content_margin_all(6)
	plate.add_theme_stylebox_override("panel", style)
	plate.add_child(HeroPanel.gold_row(lines))
	plate.position = Vector2(GOLD_AREA.position.x, GOLD_AREA.end.y)
	plate.size = Vector2(GOLD_AREA.size.x, 0)
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.add_child(plate)
	# Weak: a rebuild in the same frame frees the plate before the deferred call.
	var ref: WeakRef = weakref(plate)
	var settle := func() -> void:
		var target: PanelContainer = ref.get_ref()
		if target != null:
			target.size.y = target.get_combined_minimum_size().y
			target.position.y = GOLD_AREA.end.y - target.size.y
	plate.minimum_size_changed.connect(settle)
	settle.call_deferred()


func _place(parent: Control, label: Label, rect: Rect2) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = rect.position
	label.size = rect.size
	parent.add_child(label)


## The skills as diamonds; the selected one is explained below them.
func _add_skills(hero: CardInstance, unit: BattleUnit) -> void:
	var halves := HeroPanel.blocks_of(hero, unit)
	_blocks = halves[0] + halves[1]
	var count := _blocks.size()
	var few := count <= 3
	var side := 144.0 if few else (86.0 if count <= 10 else 68.0)
	var per_row := 3 if few else (5 if count <= 10 else 6)
	var pitch := Vector2(164, 0) if few else Vector2(side + 6, side * 0.82)
	var rows := ceili(count / float(per_row))
	for i in count:
		var row := i / per_row
		var in_row := mini(count - row * per_row, per_row)
		var at := DIAMONDS.get_center() + Vector2((i % per_row - (in_row - 1) / 2.0) * pitch.x,
			(row - (rows - 1) / 2.0) * pitch.y)
		if rows > 1: # The rows fit into each other.
			at.x += pitch.x * (0.25 if row % 2 == 1 else -0.25)
		var diamond := _skill_diamond(hero, _blocks[i], side)
		diamond.name = "Skill_%d" % i
		diamond.position = (at - diamond.size / 2.0).round()
		diamond.pressed.connect(show_skill.bind(i))
		_detail.add_child(diamond)
	var box := Control.new()
	box.name = "SkillBox"
	box.position = TEXT_BOX.position
	box.size = TEXT_BOX.size
	_detail.add_child(box)
	box.add_child(TeamScreen.frame("frame_small_brass", TEXT_BOX.size, 20, 2))
	_title = UiKit.heading("", 22)
	_title.position = Vector2(20, 14)
	_title.size = Vector2(350, 30)
	box.add_child(_title)
	_mana = UiKit.label("", 15, UiKit.MUTED)
	_mana.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mana.position = Vector2(TEXT_BOX.size.x - 180, 18)
	_mana.size = Vector2(150, 24) # "SKILL · 2 turns" stays inside the frame.
	box.add_child(_mana)
	_scroll = ScrollContainer.new()
	_scroll.name = "Text"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.position = Vector2(20, 46)
	_scroll.size = TEXT_BOX.size - Vector2(36, 60)
	box.add_child(_scroll)
	_text = RulesText.create("", CardData.Element.NEUTRAL, _scroll.size.x - 8, 20)
	_scroll.add_child(_text)
	show_skill(clampi(skill_index, 0, maxi(count - 1, 0)))


func _skill_diamond(hero: CardInstance, block: Dictionary, side: float) -> Diamond:
	var element: CardData.Element = block["element"]
	if element == CardData.Element.NEUTRAL and block.has("info"):
		element = block["info"]["element"]
	var art := _gear_art(hero, block.get("title", block["name"]))
	var picture := art
	var zoom := side * 0.68
	if picture == null:
		picture = UiKit.icon_texture(_glyph(hero, block["name"]))
		zoom = side * 0.46
	var fill := UiKit.FUSION_BG if block.get("fusion", false) else \
		(UiKit.INSET if element == CardData.Element.NEUTRAL else UiKit.element_color(element).darkened(0.55))
	var diamond := Diamond.new().setup(side, picture, zoom, fill)
	diamond.cover = art != null
	if SkillInfo.is_legendary(block.get("info", {})):
		diamond.fill = Color("5a3f0d")
		diamond.rim = SkillInfo.legendary_color()
	diamond.tooltip_text = String(block.get("title", block["name"]))
	return diamond


## The picture of the worn gear that gives this skill or passive, or null.
func _gear_art(hero: CardInstance, title: String) -> Texture2D:
	for gear in hero.items:
		var names: Array[String] = [gear.data.display_name, gear.base_name()]
		if gear.part != null:
			names.append(gear.part.display_name)
		if names.has(title):
			return PieceIcon.picture_texture(gear.data)
	return null


## Skills without a picture show what they do.
func _glyph(hero: CardInstance, skill_name: String) -> String:
	if hero.uses_kit():
		for row in hero.kit_rows():
			if row["title"] == skill_name:
				return row["glyph"]
	for card: CardData in [null if hero.is_you else hero.data, hero.part]:
		if card == null or card.unit == null:
			continue
		var index := card.unit.skill_names.find(skill_name)
		if index < 0 or index >= HeroSkill.TEMPLATES.size():
			continue
		var template: Dictionary = HeroSkill.TEMPLATES[index]
		for pair: Array in [["damage", "magic"], ["heal", "heal"], ["shield", "block"], ["buff", "up"]]:
			if template.has(pair[0]):
				return pair[1]
	return "skill"


## "CARD", "ULTIMATE", "SKILL · 2 turns", "PASSIVE".
static func _short_word(info: Dictionary) -> String:
	var word := String(info["word"]).get_slice(" ·", 0)
	return word if info["turns"] == 0 else "%s · %d turn%s" % [word, info["turns"], "" if info["turns"] == 1 else "s"]


func show_skill(index: int) -> void:
	if index >= _blocks.size():
		return
	skill_index = index
	for i in _blocks.size():
		(_detail.get_node("Skill_%d" % i) as Diamond).selected = i == index
	var block: Dictionary = _blocks[index]
	var title := String(block["name"])
	if block.has("title"):
		title = String(block["title"])
	if title == "":
		title = PlayerClassData.you_name() if selected != null and selected.is_you else "Ability"
	var text := String(block["text"])
	var element: CardData.Element = block["element"]
	var mana := ""
	if block.has("info"):
		var info: Dictionary = block["info"]
		text = info["text"] if text == "" else text
		element = info["element"]
		mana = _short_word(info) if info.has("word") else "%d turn%s" % [info["turns"], "" if info["turns"] == 1 else "s"] if info["turns"] > 0 else "Passive"
	_mana.text = mana
	_title.text = title
	var legendary := SkillInfo.is_legendary(block.get("info", {}))
	if legendary:
		mana = SkillInfo.LEGENDARY_WORD
	_mana.add_theme_color_override("font_color", SkillInfo.legendary_color() if legendary else UiKit.MUTED)
	_mana.position.x = TEXT_BOX.size.x - (190 if legendary else 110)
	_mana.size.x = 170 if legendary else 90
	_title.add_theme_color_override("font_color", UiKit.FUSION_TRIM if block.get("fusion", false) \
			else SkillInfo.legendary_color() if legendary else UiKit.GOLD)
	_title.add_theme_font_size_override("font_size", 22)
	UiKit.fit_label(_title, 240 if legendary else 340, 16)
	set_skill_text(text, element)


## The biggest size at which the text fits its box; the smallest one scrolls if it must.
func set_skill_text(text: String, element: CardData.Element) -> void:
	_text.tooltip_text = TermList.explained(text)
	for text_size in range(20, 14, -1):
		RulesText.set_size(_text, text_size)
		RulesText.set_text(_text, text, element)
		if _text.get_content_height() <= _scroll.size.y:
			return


## True when the skill text shows without scrolling.
func text_fits() -> bool:
	return _text.get_content_height() <= _scroll.size.y


func _add_slots(hero: CardInstance) -> void:
	if hero.offstage or hero.is_you and hero.item_slots() <= 0:
		return # Holds no gear.
	# Four slots fill the row; more (relics, later acts) get smaller.
	var count := maxi(RunState.max_level_of(hero.data) if hero.data != null else RunState.rules.max_level, hero.item_slots())
	var pitch := SLOT_SIDE + 16.0
	var side := SLOT_SIDE
	if count > 4:
		pitch = TEXT_BOX.size.x / count
		side = pitch - 6.0
	for i in count:
		var icon := GearSlot.new()
		icon.name = "Slot_%d" % i
		icon.slot = i
		icon.locked = i >= hero.item_slots()
		icon.setup_slot(hero.items[i] if i < hero.items.size() else null, HeroPanel.slot_caption(hero, i), side)
		icon.position = SLOTS_AT + Vector2(i * pitch, (SLOT_SIDE - side) / 2.0)
		_detail.add_child(icon)
		slots.append(icon)
	if not _read_only:
		_wire_slots(slots)


func _add_stats(unit: BattleUnit, you: bool) -> void:
	var box := Control.new()
	box.name = "Stats"
	box.position = STATS.position
	box.size = STATS.size
	_detail.add_child(box)
	box.add_child(TeamScreen.frame("frame_small_brass", STATS.size, 20, 1))
	var row := HBoxContainer.new()
	row.position = Vector2(16, 0)
	row.size = STATS.size - Vector2(32, 0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var rows := HeroPanel.stat_rows(unit, you)
	if not you:
		var block := HeroStatBlock.grid(HeroStatBlock.of_unit(unit), 6, 17, true, {&"hp": HeroPanel.hp_text(unit)})
		block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(block)
		rows = rows.slice(HeroStatBlock.KEYS.size())
	for entry: Array in rows:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		var key := UiKit.icon(entry[0])
		item.tooltip_text = HeroPanel.stat_tip(entry[0], unit)
		item.add_child(key)
		var value: String = entry[1]
		var color := UiKit.INK
		if value == "-" or value == "0%" or value == "0":
			color = UiKit.MUTED
		elif value.begins_with("-"):
			color = UiKit.WORSE
		var number := UiKit.heading(value, 17, color)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(number)
		row.add_child(item)
