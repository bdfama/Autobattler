extends Control
## After a won fight: gold and a reward of your choice, mostly from your own deck.
## Elites let you take two and also offer a relic, like relic nodes.

const TILE_CARD_WIDTH := 290

var _card_done: bool = false
var _picks_left: int = 1
var _relic_done: bool = false
var _root: Control
var _cards: Array[CardData] = []
var _relics: Array[RelicData] = []
var _message: String = ""
var _is_battle: bool = false
var _stats_panel: FightStatsPanel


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


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	var column := UiKit.centered_column(_root, 8)
	UiKit.below_header(column)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 24)
	column.add_child(top)
	top.add_child(UiKit.title(("Elite defeated!" if RunState.is_elite_node() else "Victory!") if _is_battle else "Treasure"))
	if _is_battle:
		top.add_child(UiKit.stat("coin", "+%d" % RunState.last_gold_reward, 24, UiKit.COIN_COLOR, "Gold"))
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
		return
	if not _relic_done:
		var relics := UiKit.group(column, 8, 12)
		relics.add_child(_heading("Choose a relic"))
		var relic_row := HBoxContainer.new()
		relic_row.alignment = BoxContainer.ALIGNMENT_CENTER
		relic_row.add_theme_constant_override("separation", 14)
		relics.add_child(relic_row)
		for relic in _relics:
			relic_row.add_child(UiKit.relic_card(relic, _pick_relic.bind(relic), "", 340))
	if not _card_done:
		var heading := "Choose a reward"
		if RunState.is_elite_node():
			heading = "Choose %d rewards" % _picks_left if _picks_left > 1 else "Choose 1 more"
		var rewards := UiKit.group(column, 8, 12)
		rewards.add_child(_heading(heading))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 16)
		rewards.add_child(row)
		for card in _cards:
			var slot := VBoxContainer.new()
			var view := CardView.new().setup(card, RunState.level_after_acquire(card), true, not _relic_done) # Compact next to a relic choice.
			view.pressed.connect(_pick_card.bind(card))
			slot.add_child(view)
			var level := RunState.level_after_acquire(card)
			var note: String = ("Your deck" if RunState.reserve.has(card) else "New") if level == 1 else "→ Lv%d" % level
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 8)
			var note_label := UiKit.label(note, 14, UiKit.SAND if level == 1 else UiKit.BETTER)
			if level > 1 and card.is_castable():
				note_label.mouse_filter = Control.MOUSE_FILTER_PASS
				note_label.tooltip_text = "Upgrades all copies"
			line.add_child(note_label)
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			var origin := RunState.offered_origin(card)
			if origin != CardInstance.Origin.NONE:
				line.add_child(UiKit.label(String(CardInstance.Origin.keys()[origin]).capitalize(), 14, UiKit.origin_color(origin).lightened(0.35)))
			slot.add_child(line)
			row.add_child(slot)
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
	foot.add_child(done)
	column.add_child(foot)
	if _is_battle and not RunState.last_fight_stats.is_empty():
		_add_stats_button()


## The buff tile of a boss: on your side of every battlefield for the rest of the run.
func _add_tile_choice(column: Control) -> void:
	var step := UiKit.group(column, 10, 16)
	step.add_child(_heading("Choose a buff tile"))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	step.add_child(row)
	for tile in RunState.tile_offer:
		row.add_child(_tile_card(tile))
	var note := UiKit.label("The hero that starts there gets it, every fight.", 15, UiKit.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_child(note)


## Icon in a frame of its rarity with the gem, name, zone and what it does; all one button.
func _tile_card(tile: BuffTileData) -> Button:
	var color := UiKit.rarity_color(tile.rarity())
	var button := UiKit.button("", _pick_tile.bind(tile), TILE_CARD_WIDTH)
	button.name = "Tile_%s" % tile.id
	button.add_theme_stylebox_override("normal", UiKit.panel_style(UiKit.BLUE_DARK, color, 3))
	button.add_theme_stylebox_override("hover", UiKit.panel_style(UiKit.BLUE, color, 4))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.panel_style(color.darkened(0.6), color, 4))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(frame)
	var icon := TextureRect.new()
	icon.name = "TileIcon"
	icon.texture = tile.icon
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(192, 192) # The 96 px picture at 2x.
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(icon)
	var corner := Control.new() # Keeps the gem at its own size in the frame's corner.
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(corner)
	var gem := UiKit.rarity_gem(tile.rarity(), 22)
	gem.position = Vector2(-4, -4)
	corner.add_child(gem)

	var title := UiKit.heading(tile.display_name, 20, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.fit_label(title, TILE_CARD_WIDTH - 28, 15)
	box.add_child(title)

	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.GOLD.darkened(0.7), UiKit.GOLD, 2))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(chip)
	var zone := UiKit.heading(UnitData.zone_name(tile.zone), 18, UiKit.INK)
	zone.name = "TileZone"
	zone.custom_minimum_size.x = 90
	zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(zone)

	var text := RulesText.create(tile.describe(), CardData.Element.NEUTRAL, TILE_CARD_WIDTH - 36, 16, UiKit.INK, true)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(text)
	button.tooltip_text = tile.describe()
	# Buttons don't grow with their children, so follow the content's height.
	var fit := func() -> void: button.custom_minimum_size.y = box.get_combined_minimum_size().y + 28
	box.minimum_size_changed.connect(fit)
	fit.call()
	return button


func _pick_tile(tile: BuffTileData) -> void:
	RunState.add_buff_tile(tile)
	_build()


func _heading(text: String) -> Label:
	var label := UiKit.heading(text, 18)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## The fight stats open over the screen, so the rewards keep their room.
func _add_stats_button() -> void:
	var button := UiKit.button("Fight stats", func() -> void: _stats_panel.visible = not _stats_panel.visible, 130)
	button.position = Vector2(20, 54)
	_root.add_child(button)
	_stats_panel = FightStatsPanel.new().setup(430, 0)
	_stats_panel.position = Vector2(20, 112)
	_stats_panel.z_index = 10
	_stats_panel.visible = false
	_stats_panel.show_rows(RunState.last_fight_stats)
	_root.add_child(_stats_panel)


func _pick_card(card: CardData) -> void:
	_message = RunState.acquire(card)
	_cards.erase(card)
	_picks_left -= 1
	_card_done = _picks_left <= 0 or _cards.is_empty()
	_build()
	LevelUpPicker.open_if_pending(self, _build)


func _pick_relic(relic: RelicData) -> void:
	RunState.add_relic(relic)
	_message = "+ %s" % relic.display_name
	_relic_done = true
	RunState.pending_relic_choice = false
	_build()


func _finish() -> void:
	RunState.pending_relic_choice = false
	if RunState.pending_next_act:
		RunState.start_next_act()
	EventBus.go_to("map")
