class_name EquipScreen
extends Control
## The first step of a preparation: one large panel per hero and one for you, the loose skills
## in a tray below and the buttons bottom right. Everything below the header.
## It only draws; moving, merging and fusing are TeamPanel's.

signal place_pressed
signal start_pressed
signal merge_pressed

const AREA := Rect2(0, 52, 1280, 668)
## All rects below are inside AREA.
const HEROES := Rect2(8, 82, 1264, 444)
const TRAY := Rect2(12, 532, 916, 130)
const ACTIONS := Rect2(940, 532, 328, 130)
## Panels per row: three up to six panels, else four.
const PER_ROW := 4
const GAP := 8.0
## Up to this many panels stand in one row, in the tall form.
const TALL_UP_TO := 4
const TRAY_SIDE := 62.0
const HINT := "Drag an item to a hero"

var team: TeamPanel
var cards: Array[EquipCard] = []
var tiles: Array[EquipSlot] = []
var tray: PieceArea
var place_button: Button
var start_button: Button
var merge_button: Button
var _foes: Label
var _rule: Label
var _notice: Label
var _scroll: ScrollContainer
var _holder: Control
var _row: HBoxContainer
var _pulse: Panel
var _pulse_tween: Tween
var _shade: ColorRect
var _carried: CardInstance
var _pointed: CardInstance ## The piece whose badge the pointer is on.
var _marked: CardInstance ## What the glows show now.


func setup(p_team: TeamPanel) -> EquipScreen:
	team = p_team
	name = "EquipScreen"
	position = AREA.position
	size = AREA.size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	team.notice.connect(say)
	return self


func _build() -> void:
	var back := ColorRect.new()
	back.color = Color(UiKit.BACKGROUND, 0.98)
	back.size = size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var title := UiKit.title("Get ready")
	_place(title, Rect2(0, 0, size.x, 40))
	_foes = UiKit.label("", 15, UiKit.INK)
	_foes.name = "Foes"
	_foes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(_foes, Rect2(16, 40, size.x - 32, 20))
	_rule = UiKit.label("", 15, BossRulePanel.DANGER)
	_rule.name = "Rule"
	_rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rule.mouse_filter = Control.MOUSE_FILTER_PASS
	_place(_rule, Rect2(16, 60, size.x - 32, 20))

	_scroll = ScrollContainer.new()
	_scroll.name = "Heroes"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_place(_scroll, HEROES)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_holder)

	_build_tray()
	_build_actions()
	_shade = ColorRect.new() # Behind the Details popup; a click on it closes that.
	_shade.name = "Shade"
	_shade.color = Color(0, 0, 0, 0.6)
	_shade.visible = false
	_shade.gui_input.connect(_gui_input)
	_place(_shade, Rect2(Vector2.ZERO, size))


func _build_tray() -> void:
	tray = PieceArea.new().setup(1, TRAY.size, UiKit.TRIM)
	tray.name = "Tray"
	var style := UiKit.panel_style(Color(UiKit.INSET, 0.98), UiKit.TRIM, 2)
	style.set_content_margin_all(0)
	tray.add_theme_stylebox_override("panel", style)
	tray.clicked.connect(team._on_bag_clicked)
	tray.can_drop_check = func(data: Dictionary) -> bool:
		return data.has("card") and RunState.holder_of(data["card"]) != null
	tray.dropped.connect(func(data: Dictionary) -> void: team._unequip(data["card"]))
	_place(tray, TRAY)
	var heading := UiKit.heading("Items to give", 17)
	_place(heading, Rect2(TRAY.position + Vector2(14, 7), Vector2(150, 22)))
	_notice = UiKit.label(HINT, 15, UiKit.MUTED)
	_notice.name = "Notice"
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(_notice, Rect2(TRAY.position + Vector2(170, 8), Vector2(TRAY.size.x - 184, 20)))
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_place(scroll, Rect2(TRAY.position + Vector2(12, 26), Vector2(TRAY.size.x - 24, 8 + TRAY_SIDE + EquipSlot.NAME_HEIGHT)))
	var inset := MarginContainer.new() # Room for the Fuse badges over the tiles.
	inset.add_theme_constant_override("margin_top", 8)
	inset.add_theme_constant_override("margin_right", 24)
	inset.mouse_filter = Control.MOUSE_FILTER_PASS
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inset)
	_row = HBoxContainer.new()
	_row.name = "Tiles"
	_row.add_theme_constant_override("separation", 8)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	inset.add_child(_row)
	_pulse = Panel.new()
	_pulse.name = "Pulse"
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = UiKit.GOLD
	line.set_border_width_all(3)
	line.set_corner_radius_all(4)
	_pulse.add_theme_stylebox_override("panel", line)
	_pulse.visible = false
	_pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE # It lies over the tray and its tiles.
	_place(_pulse, TRAY)


func _build_actions() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.alignment = BoxContainer.ALIGNMENT_END
	_place(column, ACTIONS)
	var other := HBoxContainer.new()
	other.add_theme_constant_override("separation", 8)
	column.add_child(other)
	merge_button = UiKit.button("Merge spells", merge_pressed.emit, 86)
	merge_button.name = "EquipMerge"
	merge_button.tooltip_text = "Two spells become one much stronger spell. You get one merge after each fight."
	other.add_child(merge_button)
	place_button = UiKit.button("Place heroes", place_pressed.emit, 100)
	place_button.name = "PlaceHeroes"
	start_button = UiKit.button("Start battle", start_pressed.emit, 100)
	start_button.name = "EquipStart"
	for button: Button in [place_button, start_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		other.add_child(button)
	for button: Button in [merge_button, place_button, start_button]:
		button.focus_mode = Control.FOCUS_NONE # Space and Enter press the main button.


## Who you fight, and the rule of a boss. `opening`: round 1 of a fight in two rounds.
func show_foes(encounter: EncounterData, act: int, opening: EncounterData = null) -> void:
	_foes.text = "%s: %s" % [WorldInfo.place_title(encounter), WorldInfo.enemies_text(encounter)]
	_foes.tooltip_text = ""
	if opening != null:
		_foes.text = "Round 1: %s · Round 2: %s" % [WorldInfo.place_title(opening), WorldInfo.place_title(encounter)]
		_foes.tooltip_text = RoundPeek.both(opening, encounter)
		_foes.mouse_filter = Control.MOUSE_FILTER_PASS
	UiKit.fit_label(_foes, _foes.size.x, 11)
	_rule.visible = encounter.rule != null
	if encounter.rule != null:
		_rule.text = "%s: %s" % [encounter.rule.display_name, encounter.rule.text(act)]
		_rule.tooltip_text = _rule.text
		UiKit.fit_label(_rule, _rule.size.x, 11)


## Which button is the orange main one, at the bottom; the other stands above it.
func set_actions(place_first: bool, place_text: String) -> void:
	place_button.text = place_text
	var main := place_button if place_first else start_button
	var other := start_button if place_first else place_button
	# With someone to place, starting right away is not offered.
	main.visible = true
	other.visible = not place_first
	var column := merge_button.get_parent().get_parent()
	if main.get_parent() != column:
		main.reparent(column, false)
	if other.get_parent() == column:
		other.reparent(merge_button.get_parent(), false)
	main.theme_type_variation = &"PrimaryButton"
	other.theme_type_variation = &""
	main.custom_minimum_size.y = 62
	other.custom_minimum_size.y = 44


func main_button() -> Button:
	return place_button if place_button.theme_type_variation == &"PrimaryButton" else start_button


func set_shade(on: bool) -> void:
	_shade.visible = on


## The line in the tray: why something did not work, or what happened.
func say(text: String) -> void:
	_notice.text = text if text != "" or RunState.bag().is_empty() else HINT
	UiKit.fit_label(_notice, _notice.size.x, 11)


## The heroes shown: who wears skills, those on the field first; you last.
static func shown_heroes() -> Array[CardInstance]:
	var listed: Array[CardInstance] = []
	for on_field: bool in [true, false]:
		for hero in RunState.heroes():
			if hero.item_slots() > 0 and RunState.is_on_board(hero) == on_field:
				listed.append(hero)
	if RunState.you.item_slots() > 0:
		listed.append(RunState.you)
	return listed


func rebuild() -> void:
	_rebuild_cards()
	_rebuild_tray()
	_pulse_tray()
	_pointed = null # The badge is a new one.
	_marked = null
	_mark()


func _rebuild_cards() -> void:
	for card in cards:
		card.get_parent().remove_child(card)
		card.queue_free()
	cards.clear()
	var listed := shown_heroes()
	var tall := listed.size() <= TALL_UP_TO
	var per_row := PER_ROW if listed.size() == TALL_UP_TO or listed.size() > 6 else 3
	var width := floorf((HEROES.size.x - GAP * (per_row - 1)) / per_row)
	if listed.size() <= 2:
		width = 400.0
	var height := HEROES.size.y if tall else floorf((HEROES.size.y - GAP) / 2.0)
	var rows := ceili(listed.size() / float(per_row))
	var spacing := GAP if listed.size() > 2 else 32.0
	_holder.custom_minimum_size = Vector2(HEROES.size.x, rows * height + (rows - 1) * GAP)
	for i in listed.size():
		var hero := listed[i]
		var unit: BattleUnit = RunState.preview_unit(hero)
		var card := EquipCard.new().setup_card(hero, unit, Vector2(width, height), tall)
		card.name = "Hero_%d" % hero.uid
		@warning_ignore("integer_division")
		var row := i / per_row
		var in_row := mini(listed.size() - row * per_row, per_row)
		var left := roundf((HEROES.size.x - in_row * width - (in_row - 1) * spacing) / 2.0)
		card.position = Vector2(left + (i % per_row) * (width + spacing), row * (height + GAP))
		_holder.add_child(card)
		cards.append(card)
		_wire_card(card)


func _wire_card(card: EquipCard) -> void:
	var hero := card.piece
	card.clicked.connect(team.click_equip_hero)
	card.portrait_clicked.connect(team.click_equip_portrait)
	_wire_badge(card.badge, hero)
	card.right_clicked.connect(func(_icon: PieceIcon) -> void:
		if not hero.is_you:
			CardZoom.open_piece(card, hero))
	card.can_drop_check = func(_icon: PieceIcon, data: Dictionary) -> bool:
		var carried: CardInstance = data.get("card")
		return TeamPanel._is_gear(carried) and not hero.items.has(carried) \
			or TeamPanel._is_hero(carried) and carried != hero and not hero.is_you
	card.dropped.connect(func(_icon: PieceIcon, data: Dictionary) -> void: team.drop_on_hero(data["card"], hero))
	for icon in card.slots:
		_wire_slot(icon)


func _wire_slot(icon: EquipSlot) -> void:
	var hero := icon.holder
	icon.draggable = icon.piece != null and not icon.piece.locked
	icon.clicked.connect(team.click_equip_slot)
	icon.right_clicked.connect(_zoom)
	icon.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
		var carried: CardInstance = data.get("card")
		if i.locked or carried == null or carried == i.piece:
			return false
		if TeamPanel._is_hero(carried):
			return carried != hero and not hero.is_you
		return TeamPanel._is_gear(carried) and not hero.items.has(carried)
	icon.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void: team.drop_on_hero(data["card"], hero, i.slot))


## Pointing at a badge shows the partners as if the piece were carried; a click starts it.
func _wire_badge(badge: MergeBadge, piece: CardInstance) -> void:
	if badge == null:
		return
	badge.pressed.connect(team.use_badge.bind(piece))
	badge.pointed.connect(func(on: bool) -> void:
		_pointed = piece if on else null
		_mark())


func _zoom(icon: PieceIcon) -> void:
	if icon.piece != null:
		CardZoom.open_piece(icon, icon.piece)


func _rebuild_tray() -> void:
	tiles.clear()
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	var bag := RunState.bag()
	if bag.is_empty():
		var empty := UiKit.label("Nothing to give", 17, UiKit.MUTED)
		empty.name = "Empty"
		empty.custom_minimum_size = Vector2(0, TRAY_SIDE)
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(empty)
	for gear in bag:
		var tile := EquipSlot.new().setup_slot(null, gear, -1, TRAY_SIDE, 92)
		tile.name = "Gear_%d" % gear.uid
		tile.draggable = true
		_wire_badge(tile.badge, gear)
		tile.clicked.connect(team._on_gear_clicked)
		tile.right_clicked.connect(_zoom)
		tile.can_drop_check = func(i: PieceIcon, data: Dictionary) -> bool:
			var card: CardInstance = data.get("card")
			return TeamPanel._is_gear(card) and card != i.piece \
				and (RunState.holder_of(card) != null or TeamPanel._is_fusion(card, i.piece))
		tile.dropped.connect(func(i: PieceIcon, data: Dictionary) -> void:
			if RunState.holder_of(data["card"]) != null:
				team._swap_with_bag(data["card"], i.piece)
			else:
				team.request_merge(i.piece, data["card"]))
		_row.add_child(tile)
		tiles.append(tile)


## Gear that is loose while someone has a free slot for it.
static func skills_waiting() -> bool:
	return not RunState.bag().is_empty() and shown_heroes().any(
		func(hero: CardInstance) -> bool: return hero.has_free_item_slot())


func pulsing() -> bool:
	return _pulse.visible


## A gentle reminder; nothing is blocked.
func _pulse_tray() -> void:
	_pulse.visible = skills_waiting()
	if _pulse_tween != null:
		_pulse_tween.kill()
		_pulse_tween = null
	if not _pulse.visible or not is_inside_tree():
		return
	_pulse.modulate.a = 0.15
	_pulse_tween = _pulse.create_tween().set_loops()
	_pulse_tween.tween_property(_pulse, "modulate:a", 0.8, 0.9).set_trans(Tween.TRANS_SINE)
	_pulse_tween.tween_property(_pulse, "modulate:a", 0.15, 0.9).set_trans(Tween.TRANS_SINE)


## Marks where `piece` (held or dragged; null = nothing) can go: accepting slots glow, the
## others dim.
func show_carry(piece: CardInstance) -> void:
	_carried = piece
	_mark()


## Marks for what is carried, else for the badge pointed at.
func _mark() -> void:
	var piece := _carried if _carried != null else _pointed
	if piece == _marked and piece != null:
		return
	_marked = piece
	var partners: Array[CardInstance] = []
	if TeamPanel._is_hero(piece):
		partners = MergeBadge.partners(piece)
	for card in cards:
		var hero := card.piece
		if TeamPanel._is_hero(piece):
			var fits := partners.has(hero)
			card.set_carry(1 if fits else (-1 if not partners.is_empty() and hero != piece else 0),
				piece.base_name() if fits else "", hero == _carried)
		else:
			card.set_carry(1 if TeamPanel._is_gear(piece) and TeamPanel.accepts(piece, hero) else 0)
		for icon in card.slots:
			var state := 0
			if TeamPanel._is_gear(piece) and icon.piece != piece:
				state = 1 if TeamPanel.accepts(piece, hero, icon.slot) else -1
			icon.set_carry(state)
	for tile in tiles:
		var state := 0
		if TeamPanel._is_gear(piece) and tile.piece != piece:
			state = 1 if RunState.holder_of(piece) != null or TeamPanel._is_fusion(piece, tile.piece) else -1
		tile.set_carry(state)


func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed:
		team.put_down() # A click beside everything puts back what is carried.
		team.close_details() # And closes the Details popup.


func _place(control: Control, area: Rect2) -> void:
	control.position = area.position
	control.size = area.size
	if control is Label:
		if (control as Label).mouse_filter == Control.MOUSE_FILTER_STOP:
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)
