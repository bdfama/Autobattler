extends Control
## The world screen: the fights of this world side by side, your team and the run below.
## Only the next fight can be fought.


const ICONS := "res://art/icons/"
## Team portraits, all the same size, with the HP below each.
const TEAM_AT := Vector2(18, 576)
const TEAM_SIDE := 50.0
const TEAM_STEP := 66.0
const TEAM_SLOTS := 6
const CARD_TOP := 100.0
const CARD_GAP := 28.0
const BAR_AT := Vector2(424, 578)

var _cards: Array[DestinationCard] = []
var _team: Control
var _base_children := 0 ## More children than this: a popup is open.
var _leaving := false


func _ready() -> void:
	_add_background()
	_add_header()
	_add_heading()
	_add_world_element()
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
	_add_countdown(countdown_y)
	_add_eternal_notice(bar)
	_add_unlocks()
	_base_children = get_child_count()
	RunState.changed.connect(_update_team)
	if PickScreen.open_pick(self) == null: # On top: nothing else until the picks are made.
		LevelUpPicker.open_if_pending(self) # The hero of the deck may still have its choice.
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
	heading.position = Vector2(340, 47)
	heading.size = Vector2(600, 34)
	heading.add_theme_font_size_override("font_size", 30)
	add_child(heading)
	if RunState.is_eternal():
		return
	var which := UiKit.label("World %d of %d" % [RunState.act, RunState.rules.worlds_per_run], 17, UiKit.INK)
	which.name = "WorldNumber"
	which.position = Vector2(20, 60)
	which.add_theme_color_override("font_outline_color", Color.BLACK)
	which.add_theme_constant_override("outline_size", 4)
	add_child(which)


## Which element most enemies of this world have, over all its fights, and what beats it.
func _add_world_element() -> void:
	var encounters: Array = RunState.map.filter(func(n: MapNode) -> bool: return n.encounter != null).map(
		func(n: MapNode) -> EncounterData: return n.encounter)
	encounters.append_array(RunState.map.filter(func(n: MapNode) -> bool: return n.opening != null).map(
		func(n: MapNode) -> EncounterData: return n.opening))
	var found := Matchup.world_elements(encounters)
	var elements: Array = found["elements"]
	if elements.is_empty():
		return
	var rules := RunState.rules
	var look := BattleSim.new(rules, 1, 1, [], EncounterData.new(), 1, RunState.bonuses(), 0)
	var counters: Array = []
	for element: int in elements:
		for attack in range(1, CardData.Element.size()):
			if Matchup.factor(look, attack, element) > 1.0 and not counters.has(attack):
				counters.append(attack)
	var row := HBoxContainer.new()
	row.name = "WorldElement"
	row.position = Vector2(240, 76)
	row.size = Vector2(800, 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	row.tooltip_text = "%d of %d enemies in this world, over all its fights." % [found["count"], found["total"]]
	add_child(row)
	var say := func(words: String, icons: Array) -> void:
		var label := UiKit.label(words, 15, UiKit.INK)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		for element: int in icons:
			row.add_child(MultView.element_icon(element, 18))
	var names := func(list: Array) -> String:
		return " and ".join(list.map(func(e: int) -> String: return CardData.element_name(e as CardData.Element)))
	say.call("Most enemies here: %s" % names.call(elements), elements)
	say.call("   Strong against them: %s" % names.call(counters), counters)


## The fights side by side, centred.
func _add_cards() -> void:
	var count := RunState.map.size()
	var left := roundf((1280.0 - count * DestinationCard.WIDTH - (count - 1) * CARD_GAP) / 2.0)
	for node in RunState.map:
		var card := DestinationCard.new().setup(node)
		card.position = Vector2(left + node.floor_index * (DestinationCard.WIDTH + CARD_GAP),
			CARD_TOP - (DestinationCard.RAISE if card.state == &"next" else 0.0))
		card.fight_chosen.connect(_fight)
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


## What the boss of this world brings, at the right over the cards; hidden when nothing comes.
func _add_countdown(y: float) -> void:
	var row := HBoxContainer.new()
	row.name = "HeroCountdown"
	var eternal := RunState.is_eternal()
	row.visible = eternal or RunState.places_to_hero_pick() > 0
	row.alignment = BoxContainer.ALIGNMENT_END
	row.position = Vector2(744 if eternal else 944, y)
	row.size = Vector2(520 if eternal else 320, 30)
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	if eternal:
		var number := PanelContainer.new()
		number.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 2))
		row.add_child(number)
		var said := UiKit.label("Eternal fight %d" % EternalFade.next_fight(RunState), 15, UiKit.INK)
		said.name = "EternalFight"
		number.add_child(said)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.TRIM, 2))
	row.add_child(plate)
	var line: Control
	if eternal:
		plate.tooltip_text = "In Eternal a win only pays gold. The shop opens after the boss."
		line = UiKit.stat("coin", "Shop after the boss", 15, UiKit.GOLD)
	else:
		plate.tooltip_text = ChoiceKit.sentence({"id": &"slot" if RunState.places_heroes() else &"spells"})
		var what := ChoiceKit.slot_words() if RunState.places_heroes() else "Extra spell + merge room"
		line = UiKit.stat("hero" if RunState.places_heroes() else "skill", what + " after the boss", 15, UiKit.GOLD)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(line)


## Eternal: what the last win switched off for good, or a warning just before the first relic
## goes. It takes the room left of the world bar, which only has this world.
func _add_eternal_notice(bar: WorldBar) -> void:
	if not RunState.is_eternal():
		return
	var fight := EternalFade.next_fight(RunState)
	var text := ""
	if not RunState.last_off.is_empty():
		text = "%s: %s" % [RelicBar.OFF_WORDS, ", ".join(RunState.last_off)]
	elif RunState.relics_off.is_empty() and (fight == EternalFade.RELICS_AFTER - 1 or fight == EternalFade.RELICS_AFTER):
		text = "From fight %d relics switch off" % (EternalFade.RELICS_AFTER + 1)
	if text == "":
		return
	var block := bar.get_child(0) as Control
	bar.position.x = 1280.0 - 16.0 - block.position.x - block.size.x
	var plate := PanelContainer.new()
	plate.name = "EternalOff"
	plate.add_theme_stylebox_override("panel", PixelFrame.create(UiKit.INSET, UiKit.GOLD, 2))
	plate.position = BAR_AT
	plate.size = Vector2(408, WorldBar.HEIGHT)
	plate.tooltip_text = text
	add_child(plate)
	var line := UiKit.label(text, 17, UiKit.GOLD)
	line.name = "Text"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 384
	line.max_lines_visible = 5
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(line)


## Eternal has no rewards screen: what a fight unlocked is said here, left of the world's name.
func _add_unlocks() -> void:
	if not RunState.is_eternal():
		return
	var won := UnlockNews.take_deeds()
	if won.is_empty():
		return
	var line := UnlockNews.line(won)
	line.add_theme_font_size_override("font_size", 16)
	line.add_theme_color_override("font_outline_color", Color.BLACK)
	line.add_theme_constant_override("outline_size", 4)
	line.custom_minimum_size.x = 316 # Before the wrapping: at width 0 it would grow far down.
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.tooltip_text = ", ".join(won.map(func(c: CardData) -> String: return c.display_name))
	add_child(line)
	line.position = Vector2(20, 48)
	line.size = Vector2(316, 46)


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


## The heroes you have played, then the wounded ones on the bench.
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
