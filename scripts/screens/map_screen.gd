extends Control
## The world screen: the four fights of this world side by side, your team and the run below.
## Only the next fight can be fought (or fight 2 skipped, for the bonus on its card).


const ICONS := "res://art/icons/"
## Team portraits, all the same size, with the HP below each.
const TEAM_AT := Vector2(18, 576)
const TEAM_SIDE := 50.0
const TEAM_STEP := 66.0
const TEAM_SLOTS := 6
const CARD_AT := Vector2(16, 100)
const CARD_GAP := 16.0
const BAR_AT := Vector2(424, 578)

var _cards: Array[DestinationCard] = []
var _team: Control
var _base_children := 0 ## More children than this: a popup is open.
var _leaving := false


func _ready() -> void:
	_add_background()
	_add_header()
	_add_heading()
	_add_cards()
	_team = Control.new()
	_team.name = "Team"
	_team.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_team)
	_add_buttons()
	var bar := WorldBar.new().build(1280.0 - 16.0 - BAR_AT.x)
	bar.position = BAR_AT
	add_child(bar)
	_update_team()
	var countdown_y := 56.0
	if RunState.rules.charms_enabled:
		_add_charms()
	_add_countdown(countdown_y)
	_base_children = get_child_count()
	RunState.changed.connect(_update_team)
	CharmPicker.open_offer(self)
	RecipePagePicker.open_offer(self)
	_open_skip_offer()
	PickScreen.open_pick(self) # On top: nothing else until the picks are made.
	AwakeningPopup.open_if_new(self) # Over all of them, with the keys: first the news of the boss.


func _unhandled_input(event: InputEvent) -> void:
	if get_child_count() > _base_children or not event.is_action_pressed("ui_accept"):
		return
	get_viewport().set_input_as_handled()
	_fight()


## The world's sky, darkened so the cards and the bar stand out.
func _add_background() -> void:
	var sky := TextureRect.new()
	sky.texture = load(WorldInfo.ART + "sky_%s.png" % WorldInfo.world_of(RunState.act))
	sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.size = Vector2(1280, 720)
	sky.modulate = Color(0.72, 0.76, 0.8)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)


## The name of the world over the cards.
func _add_heading() -> void:
	var heading := UiKit.title(RunState.act_name())
	heading.name = "WorldName"
	heading.position = Vector2(340, 52)
	heading.size = Vector2(600, 40)
	heading.add_theme_font_size_override("font_size", 34)
	add_child(heading)
	if RunState.is_eternal() or RunState.rules.charms_enabled:
		return
	var which := UiKit.label("World %d of %d" % [RunState.act, RunState.rules.worlds_per_run], 17, UiKit.INK)
	which.name = "WorldNumber"
	which.position = Vector2(20, 60)
	which.add_theme_color_override("font_outline_color", Color.BLACK)
	which.add_theme_constant_override("outline_size", 4)
	add_child(which)


func _add_cards() -> void:
	for node in RunState.map:
		var card := DestinationCard.new().setup(node)
		card.position = CARD_AT + Vector2(node.floor_index * (DestinationCard.WIDTH + CARD_GAP),
			-DestinationCard.RAISE if card.state == &"next" else 0.0)
		card.fight_chosen.connect(_fight)
		card.skip_chosen.connect(_skip)
		add_child(card)
		_cards.append(card)


func _add_header() -> void:
	for child in UiKit.run_header(self, 186, false).get_children():
		if child is RelicBar:
			(child as RelicBar).on_open = _open_team.bind(TeamScreen.Tab.RELICS)
		elif child.name == &"Place":
			child.visible = false # The title and the run bar say it, and it counts the fights done.
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	tools.add_child(MusicButton.new())
	var give_up := _icon_button("flag", "Give up run", _confirm_give_up, Vector2(48, 44), 1.0)
	give_up.name = "GiveUp"
	tools.add_child(give_up)
	tools.position = Vector2(1280 - 16 - 186, 1)
	add_child(tools)


## The charm seats left of the world name; charms can be reordered here.
func _add_charms() -> void:
	var bar := CharmBar.new().setup(true)
	bar.position = Vector2(16, 54)
	add_child(bar)


## What the boss of this world brings, at the right over the cards; hidden when nothing comes.
func _add_countdown(y: float) -> void:
	var row := HBoxContainer.new()
	row.name = "HeroCountdown"
	row.visible = RunState.places_to_hero_pick() > 0
	row.alignment = BoxContainer.ALIGNMENT_END
	row.position = Vector2(944, y)
	row.size = Vector2(320, 30)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 2))
	plate.tooltip_text = ChoiceKit.sentence({"id": &"hero" if RunState.places_heroes() else &"spells"})
	row.add_child(plate)
	var what := "New slot + hero" if RunState.places_heroes() else "Extra spell + merge room"
	var line := UiKit.stat("hero" if RunState.places_heroes() else "skill", what + " after the boss", 15, UiKit.GOLD)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(line)


func _add_buttons() -> void:
	var buttons: Array = [
		["team", "Team and skills", _open_team],
		["deck", "View deck", _open_team.bind(TeamScreen.Tab.DECK)],
		["elements", "Elements", _open_team.bind(TeamScreen.Tab.ELEMENTS)],
	]
	for i in buttons.size():
		var b := _icon_button(buttons[i][0], buttons[i][1], buttons[i][2], Vector2(48, 44), 1.0)
		b.name = "%sButton" % String(buttons[i][0]).capitalize()
		b.position = Vector2(16 + i * 56, 670)
		add_child(b)
	var recipes := RecipeBookButton.new()
	recipes.host = self
	recipes.position = Vector2(16 + buttons.size() * 56, 670)
	recipes.custom_minimum_size = Vector2(96, 44)
	add_child(recipes)


func _fight() -> void:
	var options := RunState.available_nodes()
	if _leaving or options.is_empty():
		return
	_leaving = true
	RunState.changed.disconnect(_update_team)
	EventBus.go_to(RunState.enter_node(options[0]))


## Passes fight 2; the map opens again (and saves), with the choice of its bonus if it has one.
func _skip() -> void:
	if _leaving or not RunState.can_skip():
		return
	_leaving = true
	RunState.changed.disconnect(_update_team)
	RunState.skip_fight()
	Sfx.play("coin")
	EventBus.go_to("map")


## The bonus of a skipped fight that waits for a choice, also in a loaded save.
func _open_skip_offer() -> void:
	if RunState.skip_offer.is_empty():
		return
	var kind: StringName = RunState.skip_offer["kind"]
	var options: Array = RunState.skip_offer["options"]
	match kind:
		&"relic":
			var choice := FreeChoice.new().setup({"kind": &"relic", "options": options, "picks": 1}, 1,
				func(option: Resource) -> void: _take_offer(options.find(option)))
			choice.leave = _drop_offer
			add_child(choice)
		&"recipes":
			var recipes: Array[RecipeData] = []
			recipes.assign(options)
			var pages := RecipePagePicker.new().setup("Choose a page", recipes,
				func(index: int) -> bool: return _take_offer(index), RunState.drop_skip_offer)
			pages.finished.connect(func(_message: String) -> void: _reload())
			add_child(pages)
		&"charms":
			var charms: Array[CharmData] = []
			charms.assign(options)
			var picker := CharmPicker.new().setup(PackPicker.TITLES[&"charms"], charms,
				func(index: int, replace: int) -> bool: return _take_offer(index, replace))
			picker.skip_action = RunState.drop_skip_offer
			picker.finished.connect(func(_message: String) -> void: _reload())
			add_child(picker)
		_:
			var cards: Array[CardData] = []
			cards.assign(options)
			var pack := PackPicker.new().setup(kind, cards)
			pack.take = func(index: int) -> String: return RunState.take_skip_offer(index)
			pack.finished.connect(func(message: String) -> void:
				if message == "":
					RunState.drop_skip_offer()
				if LevelUpPicker.open_if_pending(self, _reload) == null:
					_reload())
			add_child(pack)


func _take_offer(index: int, replace := -1) -> bool:
	if RunState.take_skip_offer(index, replace) == "":
		return false
	if RunState.skip_offer.is_empty() and get_node_or_null("FreeChoice") != null:
		_reload()
	return true


func _drop_offer() -> void:
	RunState.drop_skip_offer()
	_reload()


## The same screen again, with what was gained.
func _reload() -> void:
	if not is_inside_tree():
		return
	EventBus.go_to("map")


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


## Your heroes with their HP, nothing without them; a click opens the team screen.
func _update_team() -> void:
	for child in _team.get_children():
		_team.remove_child(child)
		child.queue_free()
	var heroes := _shown_heroes()
	for i in mini(heroes.size(), TEAM_SLOTS):
		var frame := _hero_frame(heroes[i])
		frame.position = TEAM_AT + Vector2(TEAM_STEP * i, 0)
		_team.add_child(frame)
	if heroes.size() > TEAM_SLOTS:
		var more := UiKit.label("+%d" % (heroes.size() - TEAM_SLOTS), 17)
		more.name = "More"
		more.add_theme_color_override("font_outline_color", Color.BLACK)
		more.add_theme_constant_override("outline_size", 4)
		more.position = TEAM_AT + Vector2(TEAM_STEP * TEAM_SLOTS - 6, 16)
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
	meter.position = Vector2(-3, TEAM_SIDE + 3)
	# Only the numbers: with the heart, neighbours would run into each other.
	var value := meter.find_child("Hp", true, false) as Control
	value.get_child(0).free()
	(value.get_child(0) as Label).add_theme_font_size_override("font_size", 14)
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
