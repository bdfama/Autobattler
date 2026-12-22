extends Control
## After a won fight: gold and a reward of your choice, mostly from your own deck.
## Elites let you take two and also offer a relic, like relic nodes.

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
	if RunState.pending_spot_choice: # A step of its own, before the relic and the cards.
		_add_spot_choice(column)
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


## The buff spot of a boss: on your side of every battlefield for the rest of the run.
func _add_spot_choice(column: Control) -> void:
	var group := UiKit.group(column, 12, 16)
	group.add_child(_heading("Choose a buff spot"))
	var info := UiKit.label("It lies on your side of every battlefield for the rest of the run and helps the hero who stands on it.", 16, UiKit.SAND)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	group.add_child(info)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	group.add_child(row)
	for spot in BoardLayout.BUFFS:
		var color: Color = BoardCell.PAD_COLORS[spot]
		var button := UiKit.button("", _pick_spot.bind(spot), 260)
		button.name = "Spot_%s" % BoardLayout.spot_name(spot)
		button.custom_minimum_size = Vector2(260, 190)
		button.add_theme_stylebox_override("normal", UiKit.panel_style(color.darkened(0.8), color, 3))
		button.add_theme_stylebox_override("hover", UiKit.panel_style(color.darkened(0.65), color.lightened(0.2), 4))
		row.add_child(button)
		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 10)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)
		var pad := Control.new()
		pad.custom_minimum_size = BoardView.CELL_SIZE
		pad.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.draw.connect(func() -> void: BoardCell.draw_pad(pad, BoardView.CELL_SIZE / 2.0, spot))
		content.add_child(pad)
		var title := UiKit.heading(BoardLayout.spot_name(spot), 20, color.lightened(0.3))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(title)
		var text := UiKit.label(BoardLayout.spot_text(spot, RunState.rules), 16, UiKit.INK)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(text)


func _pick_spot(spot: BoardLayout.Spot) -> void:
	RunState.add_buff_spot(spot)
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
