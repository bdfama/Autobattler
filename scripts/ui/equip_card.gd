class_name EquipCard
extends PieceIcon
## The large panel of one hero (or you) on the equip screen: portrait, name, level, HP, attack,
## hits per turn and its skill slots. A click, drop or drag on it counts for the hero (a click
## on the portrait asks for its details). Few heroes get the `tall` form (portrait on top),
## else it stands left of the numbers. A MergeBadge marks one that has a match.

## A click on the portrait, instead of `clicked`.
signal portrait_clicked(card: EquipCard)

const HP_GREEN := Color("2f8a57")
const HP_RED := Color("b0403c")

var slots: Array[EquipSlot] = []
var badge: MergeBadge
var _back: Panel
var _glow: PartnerFrame


## `unit` holds the stats to show (RunState.preview_unit or the preview of you).
func setup_card(hero: CardInstance, unit: BattleUnit, area: Vector2, tall: bool) -> EquipCard:
	piece = hero
	custom_minimum_size = area
	size = area
	_back = Panel.new()
	_back.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.98),
		UiKit.SAND if hero.is_you else UiKit.TRIM, 2))
	_back.size = area
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	if tall:
		_build_tall(unit)
	else:
		_build_compact(unit)
	_add_badge(tall)
	_glow = PartnerFrame.new(area, Rect2(8, area.y - 34, area.x - 16, 28))
	add_child(_glow)
	draggable = not hero.is_you
	mouse_entered.connect(_hover_on)
	mouse_exited.connect(_hover_off)
	return self


## 1 = what is carried can go on this hero (`partner` = the hero it would merge with), -1 =
## the others have a match and this one is not it, 0 = nothing to show. `source`: this one is
## what is carried.
func set_carry(state: int, partner: String = "", source: bool = false) -> void:
	_glow.show_partner(state > 0, partner)
	var dim := 0.4 if source else (0.45 if state < 0 else 1.0)
	modulate = Color(1, 1, 1, dim)


## Where a click means "show me this hero".
func portrait_rect() -> Rect2:
	return Rect2(_picture.position, _picture.size)


func _add_badge(tall: bool) -> void:
	badge = MergeBadge.for_hero(piece)
	if badge == null:
		return
	badge.position = Vector2(8, 8) if tall else Vector2(size.x - badge.size.x - 8, 78)
	add_child(badge)


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.button_index == MOUSE_BUTTON_LEFT and not press.pressed and _pressing \
			and not piece.is_you and portrait_rect().has_point(press.position):
		accept_event()
		_pressing = false
		portrait_clicked.emit(self)
		return
	super(event)


func _build_tall(unit: BattleUnit) -> void:
	var portrait := minf(size.y - 232.0, size.x - 40.0)
	_add_portrait(Vector2(roundf((size.x - portrait) / 2.0), 10), portrait)
	var y := portrait + 14.0
	_add_line(_display_name(), Rect2(10, y, size.x - 20, 24), 20, UiKit.GOLD, true).name = "Name"
	_add_line(_level_text(), Rect2(10, y + 24, size.x - 20, 20), 15, UiKit.INK, true)
	_add_tag(Vector2(size.x - 10, 8))
	_add_hp(unit, Rect2(24, y + 48, size.x - 48, 20))
	var stats := _stats(unit)
	stats.position = Vector2(10, y + 72)
	stats.size = Vector2(size.x - 20, 24)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(stats)
	_add_slots(size.y - 10.0 - minf(_cell_width() - 6.0, 72.0) - EquipSlot.NAME_HEIGHT, 72.0)


func _build_compact(unit: BattleUnit) -> void:
	_add_portrait(Vector2(10, 10), 90)
	var x := 108.0
	var width := size.x - x - 10.0
	_add_line(_display_name(), Rect2(x, 7, width, 22), 18, UiKit.GOLD, false).name = "Name"
	_add_line(_level_text(), Rect2(x, 31, width - 70, 20), 15, UiKit.INK, false)
	_add_tag(Vector2(size.x - 10, 32))
	_add_hp(unit, Rect2(x, 55, width, 20))
	var stats := _stats(unit)
	stats.position = Vector2(x, 79)
	stats.size = Vector2(width, 22)
	add_child(stats)
	_add_slots(size.y - 8.0 - minf(_cell_width() - 6.0, 64.0) - EquipSlot.NAME_HEIGHT, 64.0)


func _display_name() -> String:
	return PlayerClassData.you_name() if piece.is_you else piece.data.display_name


func _level_text() -> String:
	if not piece.is_you:
		return "Level %d" % piece.level
	return RunState.player_class.display_name if RunState.player_class != null else ""


func _add_portrait(at: Vector2, side: float) -> void:
	_picture = make_you_picture(side) if piece.is_you else make_hero_picture(piece.data, side, side * 0.8,
		UnitSprite.merged_look(piece), piece.level)
	_picture.position = at + (Vector2(side, side) - _picture.size) / 2.0
	add_child(_picture)
	if not piece.is_you and piece.origin != CardInstance.Origin.NONE:
		var badge := UiKit.origin_badge(piece.origin)
		badge.position = at + Vector2(side - badge.size.x, side - badge.size.y)
		add_child(badge)
		tooltip_text = piece.origin_name()


## "On field" or "Bench", its right edge at `corner`. Nothing for you.
func _add_tag(corner: Vector2) -> void:
	if piece.is_you:
		return
	var on_field := RunState.is_on_board(piece)
	var tag := UiKit.label("On field" if on_field else "Bench", 15, UiKit.BETTER if on_field else UiKit.MUTED)
	tag.name = "Tag"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tag)
	tag.position = corner - Vector2(tag.get_combined_minimum_size().x, 0)


func _add_hp(unit: BattleUnit, area: Rect2) -> void:
	var max_hp := RunState.max_hp if piece.is_you else unit.max_hp
	var hp := RunState.hp if piece.is_you else roundi(unit.max_hp * (1.0 - piece.wound))
	var wounded := hp < max_hp
	_rect(Color(0, 0, 0, 0.7), area)
	var fill := _rect(HP_RED if wounded else HP_GREEN,
		Rect2(area.position + Vector2(1, 1), Vector2((area.size.x - 2) * clampf(hp / maxf(max_hp, 1), 0.0, 1.0), area.size.y - 2)))
	fill.name = "HpFill"
	var icon := UiKit.icon("heart", 16)
	icon.position = area.position + Vector2(4, 2)
	add_child(icon)
	var text := "%s/%s" % [UiKit.number(hp), UiKit.number(max_hp)] if wounded else UiKit.number(max_hp)
	var label := _add_line(text, area, 15, UiKit.INK, true)
	label.name = "Hp"
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)


func _stats(unit: BattleUnit) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if piece.is_you and unit.attack <= 0:
		return row # You don't attack yourself.
	for entry: Array in [["sword", UiKit.number(unit.attack), "Attack"],
			["speed", HeroPanel.hits_text(unit.hits_per_turn()), "APT: attacks per turn. " + HeroPanel.STEP_TIP]]:
		var stat := UiKit.stat(entry[0], entry[1], 17, UiKit.INK, entry[2])
		stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(stat)
	return row


## Four fit; more (relics) get narrower.
func _slot_count() -> int:
	return maxi(RunState.max_level_of(piece.data) if piece.data != null else RunState.rules.max_level, piece.item_slots())


func _cell_width() -> float:
	return minf(floorf((size.x - 16.0) / _slot_count()), 84.0)


func _add_slots(y: float, largest: float) -> void:
	var cell := _cell_width()
	var side := minf(cell - 6.0, largest)
	var left := roundf((size.x - cell * _slot_count()) / 2.0)
	for i in _slot_count():
		var icon := EquipSlot.new().setup_slot(piece, piece.items[i] if i < piece.items.size() else null, i, side, cell,
			HeroPanel.slot_caption(piece, i))
		icon.name = "Slot_%d" % i
		icon.position = Vector2(left + cell * i, y)
		add_child(icon)
		slots.append(icon)


func _rect(color: Color, area: Rect2) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.position = area.position
	rect.size = area.size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _add_line(text: String, area: Rect2, font_size: int, color: Color, centered: bool) -> Label:
	var label := UiKit.heading(text, font_size, color) if font_size >= 18 else UiKit.label(text, font_size, color)
	UiKit.fit_label(label, area.size.x, 11)
	label.position = area.position
	label.size = area.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
