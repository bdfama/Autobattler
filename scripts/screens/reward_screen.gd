extends Control
## After a won fight (the gold is paid on the victory screen): a reward of your choice, mostly from your own deck.
## Elites let you take two and also offer a relic, like relic nodes.

const BUFF_TILE_WIDTH := 220.0
const FRAME: Texture2D = preload("res://art/ui/reward_frame.png")
const RIBBON: Texture2D = preload("res://art/ui/reward_ribbon.png")
## Corner and edge sizes of FRAME; the rest repeats.
const FRAME_SIDE := 54
const FRAME_TOP := 54
const RIBBON_RISE := 34.0 ## How far the ribbon sticks out above the frame.

var _card_done: bool = false
var _picks_left: int = 1
var _relic_done: bool = false
var _root: Control
var _cards: Array[CardData] = []
var _relics: Array[RelicData] = []
var _message: String = ""
var _is_battle: bool = false


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_is_battle = RunState.map[RunState.current_node].is_battle()
	_card_done = not _is_battle
	_relic_done = not RunState.pending_relic_choice
	if _is_battle:
		var rules := RunState.rules
		var elite := RunState.is_elite_node()
		_picks_left = rules.elite_reward_picks if elite else 1
		_cards = RunState.reward_cards(rules.elite_reward_options if elite else rules.reward_options)
	if not _relic_done:
		_relics = RunState.random_relics(3)
		_relic_done = _relics.is_empty()
	_build()
	CharmPicker.open_offer(self)
	RecipePagePicker.open_offer(self)


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	_add_bond_gains(_root)
	var outer := UiKit.centered_column(_root, 8)
	UiKit.below_header(outer)
	var column := _add_frame(outer, ("Elite defeated!" if RunState.is_elite_node() else "Victory!") if _is_battle else "Treasure")
	if RunState.last_curse_text != "":
		var curse := UiKit.stat("curse", RunState.last_curse_text.trim_prefix("The elite cursed you: ").trim_prefix("The elite cursed your deck: "),
			18, UiKit.CURSE_TEXT, "The elite cursed you. Remove it at a shop or campfire.")
		curse.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(curse)
	if _message != "":
		var msg := UiKit.label(_message, 18, Color("7fd69c"))
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(msg)
	if not RunState.tile_offer.is_empty(): # A step of its own, before the relic and the cards.
		_add_tile_choice(column)
		outer.add_child(TeamScreen.deck_button(self))
		return
	if not RunState.totem_offer.is_empty():
		_add_totem_choice(column)
		outer.add_child(TeamScreen.deck_button(self))
		return
	if not _relic_done:
		var relics := _section(column)
		relics.add_child(_heading("Choose a relic"))
		var relic_row := HBoxContainer.new()
		relic_row.alignment = BoxContainer.ALIGNMENT_CENTER
		relic_row.add_theme_constant_override("separation", 14)
		relics.add_child(relic_row)
		for relic in _relics:
			relic_row.add_child(_offer(OfferTile.for_relic(relic), "Relic_%s" % relic.id, relic.display_name, "",
				OfferPopup.relic_info(relic), _pick_relic.bind(relic)))
	if not _card_done:
		var heading := "Choose a reward"
		if RunState.is_elite_node():
			heading = "Choose %d rewards" % _picks_left if _picks_left > 1 else "Choose 1 more"
		var rewards := _section(column)
		rewards.add_child(_heading(heading))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		rewards.add_child(row)
		for card in _cards:
			var level := RunState.level_after_acquire(card)
			var origin := RunState.offered_origin(card)
			var note := "" if level > 1 else ("Your deck" if RunState.reserve.has(card) else "New")
			row.add_child(_offer(OfferTile.for_card(card, level, origin), "Reward_%s" % card.id, card.display_name, note,
				OfferPopup.card_info(card, level, origin), _pick_card.bind(card)))
	var done_text := "Continue" if _card_done and _relic_done else "Skip"
	var foot := HBoxContainer.new() # The banner stands beside the button to save height.
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	if RunState.pending_next_act:
		var next_name := "Eternal" if RunState.act >= RunState.rules.bosses_per_act.size() else RunState.rules.act_names[RunState.act]
		var banner := UiKit.label("%s cleared! You heal to full." % RunState.act_name(), 18, UiKit.ORANGE)
		if RunState.act == RunState.rules.bosses_per_act.size():
			banner.text = "Every world conquered! The Eternal: endless floors."
		banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		foot.add_child(banner)
		done_text = "Onward to %s" % next_name
	var done := UiKit.button(done_text, _finish) if done_text == "Skip" else UiKit.primary_button(done_text, _finish)
	done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if done_text == "Skip":
		foot.add_child(TeamScreen.deck_button(self))
	foot.add_child(done)
	outer.add_child(foot)


## A reward as in the shop: a click shows it up close with everything it does, and "Take".
func _offer(tile: OfferTile, node_name: String, title: String, note: String, info: Dictionary, take: Callable) -> Control:
	tile.pressed.connect(func() -> void: OfferPopup.open_reward(self, info, take))
	return OfferTile.slot(tile, node_name, title, note)


## The heroes who grew closer in this fight: a portrait and half a heart, left of the window.
func _add_bond_gains(parent: Control) -> void:
	if RunState.last_bond_gains.is_empty():
		return
	var column := VBoxContainer.new()
	column.name = "BondGains"
	column.position = Vector2(10, 96)
	column.add_theme_constant_override("separation", 8)
	parent.add_child(column)
	for hero in RunState.last_bond_gains:
		var entry := VBoxContainer.new()
		entry.add_theme_constant_override("separation", 2)
		entry.name = "Gain_%d" % hero.uid
		var portrait := PlaceChoice.framed_portrait(hero, 56)
		portrait.tooltip_text = "%s grew closer to you: +½ heart" % hero.data.display_name
		entry.add_child(portrait)
		var heart := BondHearts.create(1, 2, 1)
		heart.tooltip_text = portrait.tooltip_text
		entry.add_child(heart)
		column.add_child(entry)


## The carved window with the ribbon over its top edge; returns the column inside.
func _add_frame(parent: Control, title: String) -> VBoxContainer:
	var space := MarginContainer.new() # Room for the part of the ribbon above the frame.
	space.add_theme_constant_override("margin_top", int(RIBBON_RISE))
	space.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(space)
	var panel := PanelContainer.new()
	panel.name = "RewardFrame"
	panel.custom_minimum_size.x = 560
	var style := StyleBoxTexture.new()
	style.texture = FRAME
	style.texture_margin_left = FRAME_SIDE
	style.texture_margin_right = FRAME_SIDE
	style.texture_margin_top = FRAME_TOP
	style.texture_margin_bottom = FRAME_TOP
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.content_margin_left = FRAME_SIDE
	style.content_margin_right = FRAME_SIDE
	style.content_margin_top = RIBBON.get_height() - RIBBON_RISE + 6
	style.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	space.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(column)

	var over := Control.new() # Takes no room itself, so the ribbon can hang over the edge.
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.add_child(over)
	var ribbon := TextureRect.new()
	ribbon.name = "Ribbon"
	ribbon.texture = RIBBON
	ribbon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.set_anchors_preset(Control.PRESET_CENTER_TOP)
	ribbon.position = Vector2(-RIBBON.get_width() / 2.0, -RIBBON_RISE)
	over.add_child(ribbon)
	var words := UiKit.title(title)
	words.add_theme_color_override("font_color", Color("fff0cc"))
	words.position = Vector2(0, -4)
	words.size = Vector2(RIBBON.get_width(), 40)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_child(words)
	UiKit.fit_label(words, 196, 24)
	return column


func _section(parent: Control) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 8)
	parent.add_child(section)
	return section


## The buff tile of a boss: on your side of every battlefield for the rest of the run.
func _add_tile_choice(column: Control) -> void:
	var step := _section(column)
	step.add_child(_heading("Choose a buff tile"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	step.add_child(row)
	for tile in RunState.tile_offer:
		var icon := OfferTile.for_icon(tile.icon, tile.display_name, tile.rarity())
		icon.pressed.connect(func() -> void:
			OfferPopup.open_reward(self, OfferPopup.buff_tile_info(tile), _pick_tile.bind(tile)))
		row.add_child(OfferTile.slot(icon, "BuffTile_%s" % tile.id, tile.display_name, UnitData.zone_name(tile.zone),
			tile.describe(), BUFF_TILE_WIDTH))
	var note := UiKit.label("The hero that starts there gets it, every fight.", 15, UiKit.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_child(note)


## A Player that places no heroes gets a totem from a boss instead of a buff tile.
func _add_totem_choice(column: Control) -> void:
	var step := _section(column)
	step.add_child(_heading("Choose a totem"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	step.add_child(row)
	for i in RunState.totem_offer.size():
		var totem := RunState.totem_offer[i]
		var level := RunState.level_after_acquire(totem)
		row.add_child(_offer(OfferTile.for_card(totem, level), "Totem_%s" % totem.id, totem.display_name,
			"Level %d" % level if level > 1 else "New", OfferPopup.card_info(totem, level), func() -> void:
				RunState.take_totem_offer(i)
				Sfx.play("card")
				_build()))


func _pick_tile(tile: BuffTileData) -> void:
	Sfx.play("card")
	RunState.add_buff_tile(tile)
	_build()


func _heading(text: String) -> Label:
	var label := UiKit.heading(text, 18)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _pick_card(card: CardData) -> void:
	_message = RunState.acquire(card)
	Sfx.play("card")
	_cards.erase(card)
	_picks_left -= 1
	_card_done = _picks_left <= 0 or _cards.is_empty()
	_build()
	LevelUpPicker.open_if_pending(self, _build)


func _pick_relic(relic: RelicData) -> void:
	RunState.add_relic(relic)
	Sfx.play("relic")
	_message = "+ %s" % relic.display_name
	_relic_done = true
	RunState.pending_relic_choice = false
	_build()


func _finish() -> void:
	RunState.pending_relic_choice = false
	if RunState.pending_next_act:
		RunState.start_next_act()
	EventBus.go_to("map")
