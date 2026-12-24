extends Control
## The Destination screen: your team on the left, the stops you can go to in a carousel and
## the route that is still open in the minimap below.


const ICONS := "res://art/icons/"
const FALLBACK_PORTRAIT := "res://art/units/warrior/south.png"
## Team portraits, all the same size, in rows with the HP below each.
const TEAM_AT := Vector2(30, 122)
const TEAM_SIDE := 84.0
const TEAM_STEP := Vector2(102, 138)
const TEAM_COLUMNS := 3
const TEAM_SLOTS := 6
## Carousel places by distance from the selected card; the outer ones are hidden.
const SLOTS := {-2: Vector2(220, 138), -1: Vector2(388, 138), 0: Vector2(640, 104), 1: Vector2(984, 138),
	2: Vector2(1150, 138)}
const CAROUSEL := Rect2(340, 100, 920, 356)
const SLIDE_TIME := 0.2
const BAND_X := 370.0
const BAND_WIDTH := 720.0

var _options: Array[int] = [] ## Reachable stops, top of the minimap first.
var _selected := 0 ## Position in _options.
var _cards: Array[DestinationCard] = []
var _minimap: RouteMinimap
var _team: Control
var _prev: Button
var _next: Button
var _title: Label
var _note: Label
var _travel_button: Button
var _slide: Tween
var _base_children := 0 ## More children than this: a popup is open.
var _leaving := false


func _ready() -> void:
	_add_background()
	_add_header()
	var heading := UiKit.title("Destination")
	heading.position = Vector2(500, 52)
	heading.size = Vector2(600, 44)
	add_child(heading)
	_team = Control.new()
	_team.name = "Team"
	_team.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_team)
	_add_buttons()
	_add_carousel()
	_add_band()
	_minimap = RouteMinimap.new()
	_minimap.name = "Minimap"
	_minimap.position = Vector2(0, 536)
	add_child(_minimap)
	_minimap.build(_portrait_texture())
	_minimap.node_picked.connect(_pick)
	_update_team()
	if not _options.is_empty():
		_select((_options.size() - 1) / 2, false)
	var countdown_y := 56.0
	if RunState.rules.charms_enabled:
		countdown_y += _add_charms().size.y + 6.0
	_add_countdown(countdown_y)
	var boss := BossRulePanel.create(RunState.boss_encounter(), RunState.act, 622.0)
	if boss != null:
		boss.position = Vector2(14, 46)
		add_child(boss)
	_base_children = get_child_count()
	RunState.changed.connect(_update_team)
	CharmPicker.open_offer(self)
	RecipePagePicker.open_offer(self)
	PickScreen.open_pick(self) # On top: nothing else until the picks are made.


func _unhandled_input(event: InputEvent) -> void:
	if get_child_count() > _base_children:
		return
	if event.is_action_pressed("ui_left"):
		_select(_selected - 1)
	elif event.is_action_pressed("ui_right"):
		_select(_selected + 1)
	elif event.is_action_pressed("ui_accept"):
		_travel()
	else:
		return
	get_viewport().set_input_as_handled()


## The world's sky and, below, the dark ground of the minimap with the colored band.
func _add_background() -> void:
	var sky := TextureRect.new()
	sky.texture = load(RouteMinimap.ART + "sky_%s.png" % RouteMinimap.world_of(RunState.act))
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.size = Vector2(1280, 720)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	_polygon([Vector2(0, 470), Vector2(300, 470), Vector2(352, 522), Vector2(1280, 522), Vector2(1280, 720), Vector2(0, 720)],
		Color("0b181b"))
	for band: Array in [[466.0, 6.0, UiKit.TRIM_LIGHT], [478.0, 56.0, UiKit.BUTTON]]:
		var y: float = band[0]
		var h: float = band[1]
		_polygon([Vector2(0, y - 52), Vector2(296, y - 52), Vector2(348, y), Vector2(1280, y), Vector2(1280, y + h),
			Vector2(348 - h * 0.35, y + h), Vector2(296 - h * 0.35, y - 52 + h), Vector2(0, y - 52 + h)], band[2])


func _polygon(points: Array, color: Color) -> void:
	var shape := Polygon2D.new()
	shape.polygon = PackedVector2Array(points)
	shape.color = color
	add_child(shape)


func _add_header() -> void:
	for child in UiKit.run_header(self, 186, false).get_children():
		if child is RelicBar:
			(child as RelicBar).on_open = _open_team.bind(TeamScreen.Tab.RELICS)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	tools.add_child(MusicButton.new())
	var give_up := _icon_button("flag", "Give up run", _confirm_give_up, Vector2(48, 44), 1.0)
	give_up.name = "GiveUp"
	tools.add_child(give_up)
	tools.position = Vector2(1280 - 16 - 186, 1)
	add_child(tools)


## The charm seats above the carousel; charms can be reordered here.
func _add_charms() -> CharmBar:
	var bar := CharmBar.new().setup(true)
	bar.position = Vector2(1280 - 16 - CharmBar.width(), 56)
	add_child(bar)
	return bar


## How many places until the next slot and hero (or spells), at the right under the header; hidden when none is coming.
func _add_countdown(y: float) -> void:
	var places := RunState.places_to_hero_pick()
	var row := HBoxContainer.new()
	row.name = "HeroCountdown"
	row.visible = places > 0
	row.alignment = BoxContainer.ALIGNMENT_END
	row.position = Vector2(980, y)
	row.size = Vector2(284, 34)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 2))
	plate.tooltip_text = ChoiceKit.sentence({"id": &"hero" if RunState.places_heroes() else &"spells"})
	row.add_child(plate)
	var what := "New slot + hero" if RunState.places_heroes() else "Extra spells"
	var line := UiKit.stat("hero" if RunState.places_heroes() else "skill",
		what + (" after the next place" if places == 1 else " in %d places" % places),
		15, UiKit.GOLD)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(line)


func _add_buttons() -> void:
	var buttons: Array = [
		["team", "Team and skills", _open_team],
		["deck", "View deck", _open_team.bind(TeamScreen.Tab.DECK)],
		["elements", "Elements", _open_team.bind(TeamScreen.Tab.ELEMENTS)],
	]
	for i in buttons.size():
		var b := _icon_button(buttons[i][0], buttons[i][1], buttons[i][2], Vector2(48, 48), 1.0)
		b.name = "%sButton" % String(buttons[i][0]).capitalize()
		b.position = Vector2(90 + i * 56, 430)
		add_child(b)
	var recipes := RecipeBookButton.new()
	recipes.host = self
	recipes.position = Vector2(90 + buttons.size() * 56, 430)
	recipes.custom_minimum_size = Vector2(96, 48)
	add_child(recipes)


func _add_carousel() -> void:
	_options = RunState.available_nodes()
	_options.sort_custom(func(a: int, b: int) -> bool: return RunState.map[a].x < RunState.map[b].x)
	var area := Control.new()
	area.name = "Carousel"
	area.position = CAROUSEL.position
	area.size = CAROUSEL.size
	area.gui_input.connect(_on_wheel)
	add_child(area)
	for i in _options.size():
		var card := DestinationCard.new().setup(RunState.map[_options[i]])
		card.pressed.connect(func() -> void:
			if i == _selected:
				_travel()
			else:
				_select(i))
		area.add_child(card)
		_cards.append(card)
	_prev = _arrow("PrevOption", -1, Vector2(344, 252))
	_next = _arrow("NextOption", 1, Vector2(1222, 252))


func _arrow(arrow_name: String, way: int, at: Vector2) -> Button:
	var b := Button.new()
	b.name = arrow_name
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.position = at
	b.size = Vector2(40, 60)
	b.tooltip_text = "Previous destination" if way < 0 else "Next destination"
	b.pressed.connect(func() -> void: _select(_selected + way))
	b.draw.connect(func() -> void:
		var x := 20.0 - 10.0 * way
		var points := PackedVector2Array([Vector2(x, 10), Vector2(x + 20.0 * way, 30), Vector2(x, 50)])
		b.draw_colored_polygon(points, Color.WHITE if b.is_hovered() else UiKit.GOLD)
		b.draw_polyline(points + PackedVector2Array([points[0]]), UiKit.OUTLINE, 2.0))
	add_child(b)
	return b


func _add_band() -> void:
	_title = UiKit.title("")
	_title.name = "PlaceName"
	_title.add_theme_color_override("font_color", DestinationCard.LIGHT_FILL)
	_title.position = Vector2(BAND_X, 471)
	_title.size = Vector2(BAND_WIDTH, 38)
	add_child(_title)
	_note = UiKit.label("", 15, UiKit.INK)
	_note.name = "PlaceNote"
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.position = Vector2(BAND_X, 512)
	_note.size = Vector2(BAND_WIDTH, 22)
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_note.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_note)
	_travel_button = UiKit.primary_button("Travel", _travel, 150)
	_travel_button.name = "Travel"
	_travel_button.focus_mode = Control.FOCUS_NONE
	_travel_button.position = Vector2(1110, 484)
	_travel_button.disabled = _options.is_empty()
	add_child(_travel_button)


func _on_wheel(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
		_select(_selected - 1)
	elif button.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
		_select(_selected + 1)


## A click on a stop in the minimap; only the next stops can be chosen.
func _pick(index: int) -> void:
	var at := _options.find(index)
	if at >= 0:
		_select(at)


func _select(position_in_options: int, smooth: bool = true) -> void:
	if _options.is_empty():
		return
	var old := _selected
	_selected = clampi(position_in_options, 0, _options.size() - 1)
	if _slide != null:
		_slide.kill()
		_slide = null
	if smooth and old != _selected:
		_slide = create_tween().set_parallel()
	for i in _cards.size():
		var card := _cards[i]
		var offset := i - _selected
		var shown := absi(offset) <= 1
		var target: Vector2 = SLOTS[clampi(offset, -2, 2)] - CAROUSEL.position
		card.set_big(offset == 0)
		if _slide == null:
			card.position = target
			card.modulate.a = 1.0
			card.visible = shown
			continue
		if shown and not card.visible:
			card.position = SLOTS[clampi(offset * 2, -2, 2)] - CAROUSEL.position
			card.modulate.a = 0.0
		card.visible = card.visible or shown
		_slide.tween_property(card, "position", target, SLIDE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_slide.tween_property(card, "modulate:a", 1.0 if shown else 0.0, SLIDE_TIME)
		if not shown:
			_slide.tween_callback(card.hide).set_delay(SLIDE_TIME)
	_prev.visible = _selected > 0
	_next.visible = _selected < _options.size() - 1
	_minimap.select(_options[_selected])
	_show_info(RunState.map[_options[_selected]])


func _show_info(node: MapNode) -> void:
	if node.encounter != null:
		_title.text = node.encounter.display_name
		_note.text = node.encounter.describe()
		if node.type == MapNode.Type.ELITE:
			_note.text = "Elite, it curses you: " + _note.text
		elif node.type == MapNode.Type.BOSS:
			_note.text = "Boss: " + _note.text
	else:
		_title.text = node.label()
		_note.text = RouteMinimap.place_text(node.type)
	_note.tooltip_text = RouteMinimap.tooltip(node)
	_title.add_theme_font_size_override("font_size", UiKit.TITLE_SIZE)
	UiKit.fit_label(_title, BAND_WIDTH, 24)


func _travel() -> void:
	if _leaving or _options.is_empty():
		return
	_leaving = true
	RunState.changed.disconnect(_update_team)
	EventBus.go_to(RunState.enter_node(_options[_selected]))


## The heroes you have played, then the wounded ones on the bench,
## because they count when you decide to go to the well.
func _shown_heroes() -> Array[CardInstance]:
	var shown := _team_order()
	for hero in RunState.heroes():
		if hero.wound > 0.0 and not RunState.is_on_board(hero):
			shown.append(hero)
	return shown


## The heroes you have played (they stay on the board), those with a portrait first.
func _team_order() -> Array[CardInstance]:
	var with: Array[CardInstance] = []
	var without: Array[CardInstance] = []
	for hero: CardInstance in RunState.heroes().filter(RunState.is_on_board):
		if hero.data.unit != null and UnitSprite.portrait_of(hero.data.unit.art) != null:
			with.append(hero)
		else:
			without.append(hero)
	with.append_array(without)
	return with


## The picture that marks you in the minimap.
func _portrait_texture() -> Texture2D:
	var heroes := _team_order()
	if not heroes.is_empty() and heroes[0].data.unit != null:
		var portrait := UnitSprite.portrait_of(heroes[0].data.unit.art, UnitSprite.merged_look(heroes[0]))
		if portrait != null:
			return portrait
		var art := PieceIcon.picture_texture(heroes[0].data)
		if art != null:
			return art
	return load(FALLBACK_PORTRAIT)


## Your heroes with their HP, nothing without them; a click opens the team screen.
func _update_team() -> void:
	for child in _team.get_children():
		_team.remove_child(child)
		child.queue_free()
	if _minimap != null:
		_minimap.set_portrait(_portrait_texture())
	var heroes := _shown_heroes()
	for i in mini(heroes.size(), TEAM_SLOTS):
		var frame := _hero_frame(heroes[i])
		frame.position = TEAM_AT + TEAM_STEP * Vector2(i % TEAM_COLUMNS, i / TEAM_COLUMNS)
		_team.add_child(frame)
	if heroes.size() > TEAM_SLOTS:
		var more := UiKit.label("+%d" % (heroes.size() - TEAM_SLOTS), 17)
		more.name = "More"
		more.add_theme_color_override("font_outline_color", Color.BLACK)
		more.add_theme_constant_override("outline_size", 4)
		more.position = TEAM_AT + Vector2(TEAM_STEP.x * TEAM_COLUMNS - 14, TEAM_STEP.y + 28)
		_team.add_child(more)


func _hero_frame(hero: CardInstance) -> Button:
	var hp := PlaceChoice.health(hero)
	var b := UiKit.button("", _open_team, int(TEAM_SIDE))
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2.ONE * TEAM_SIDE
	b.size = b.custom_minimum_size
	b.add_theme_stylebox_override("normal", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 2))
	b.add_theme_stylebox_override("hover", PixelFrame.create(UiKit.PANEL, UiKit.GOLD, 2))
	b.tooltip_text = "%s, level %d\n%d/%d HP" % [hero.base_name(), hero.level, hp.x, hp.y]
	if not RunState.is_on_board(hero):
		b.tooltip_text += "\nOn the bench"
	var picture := PlaceChoice.framed_portrait(hero, TEAM_SIDE)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(picture)
	var meter := PlaceChoice.hp_meter(hp, TEAM_SIDE + 6)
	meter.name = "Health"
	meter.position = Vector2(-3, TEAM_SIDE + 6)
	b.add_child(meter)
	return b


func _open_team(tab: TeamScreen.Tab = TeamScreen.Tab.HEROES) -> void:
	TeamScreen.open(self, tab)


func _icon_button(icon: String, tip: String, on_pressed: Callable, side: Vector2, scale_by: float) -> Button:
	var b := UiKit.button("", on_pressed, int(side.x))
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = side
	b.tooltip_text = tip
	b.size = side
	var texture: Texture2D = load(ICONS + icon + ".png")
	var rect := TextureRect.new()
	rect.texture = texture
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.size = texture.get_size() * scale_by
	rect.position = ((side - rect.size) / 2.0).snappedf(2.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rect)
	return b


func _confirm_give_up() -> void:
	var overlay := Control.new()
	overlay.name = "ConfirmGiveUp"
	add_child(overlay)
	var column := UiKit.popup_column(overlay, 16)
	var heading := UiKit.heading("Give up this run?", 28)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	var yes := UiKit.button("Give up", func() -> void:
		RunState.end_run(false)
		EventBus.go_to("result"))
	yes.name = "Confirm"
	row.add_child(yes)
	var no := UiKit.primary_button("Keep playing", overlay.queue_free)
	no.name = "Cancel"
	row.add_child(no)
	no.grab_focus()
	overlay.gui_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			overlay.accept_event()
			overlay.queue_free())
	no.gui_input.connect(overlay.gui_input.emit)
	yes.gui_input.connect(overlay.gui_input.emit)
