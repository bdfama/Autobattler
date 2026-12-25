extends Control
## After a won fight, before the shop: what the fight gave away, one thing after another. After
## a boss the chest, then each free offer and the free level (classes that place no heroes: the
## level first), then the hero, spell and skill picks; a level-up comes before the next one. Each is taken or passed for good. When all is
## handed out "To the shop" shows. Without anything to give or tell, straight to the shop.

## Width of the after-fight line and the list below it.
const LINE_WIDTH := 1100.0

## The free offers still to take (RunState.open_rewards()).
var _free: Array[Dictionary] = []
## Card picks of the fight, for "Choose 1 more".
var _card_picks: int = 1
## What the boss chest held, for ChestView.
var _chest_contents: Dictionary = {}
## The rewards of the fight are still being handed out.
var _giving: bool = false
## The boss chest has yet to open by itself.
var _chest_waits: bool = false
## Everything is handed out.
var _done: bool = false
## Cards unlocked by a deed, announced with the world's unlocks.
var _deeds: Array[CardData] = []
## One line per thing you got.
var _lines: Array[String] = []
## Names of locked finds: kept only once you survive the world.
var _finds: Array[String] = []
## What you had at the last look: instance uid -> level, relics, charms and gold.
var _levels: Dictionary = {}
var _relics: Array[RelicData] = []
var _charms: Array[CharmData] = []
var _gold: int = 0
var _root: Control
var _choice: FreeChoice


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_free.assign(RunState.open_rewards())
	_note_free()
	_take_deeds()
	var fought := RunState.current_node >= 0 and RunState.map[RunState.current_node].is_battle()
	_chest_waits = fought and RunState.map[RunState.current_node].type == MapNode.Type.BOSS \
			and not RunState.boss_chest.is_empty()
	_giving = fought
	_remember()
	if not _has_gifts() and not _has_news():
		RunState.leave_rewards()
		EventBus.go_to.call_deferred("shop")
		return
	_build()
	# Whatever closes over the screen makes room for the next reward.
	child_exiting_tree.connect(func(_child: Node) -> void: _advance.call_deferred())
	_advance()


func _has_gifts() -> bool:
	return not _free.is_empty() or not RunState.next_pick().is_empty() or RunState.has_pending_level_up() \
			or RunState.has_card_raise()


func _has_news() -> bool:
	return _chest_waits or RunState.pending_next_act or not _unlocked().is_empty() \
			or (RunState.rules.hearts_enabled and not RunState.last_bond_gains.is_empty())


## Opens the next reward of the fight, unless one is up.
func _advance() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or get_children().any(_is_reward):
		return
	if _note_gains():
		_build()
	# The boss's free level waits until used or skipped, also after a reload. Classes that place
	# heroes take their chest relic first.
	_sync_free()
	if not _chest_waits and RunState.has_card_raise() and (not RunState.places_heroes() or _free.is_empty()):
		_open_card_raise()
		return
	if _chest_waits:
		_chest_waits = false
		_open_chest(false)
		return
	if LevelUpPicker.open_if_pending(self, _build) != null:
		return
	if _giving:
		_sync_free()
		if not _free.is_empty():
			_open_free(_free[0]["kind"])
			return
		if PickScreen.open_pick(self) != null: # It goes through all picks itself.
			Sfx.play("card")
			return
		_giving = false
	if not _done:
		_done = true
		_build()


func _remember() -> void:
	_levels.clear()
	for card in RunState.deck:
		_levels[card.uid] = card.level
	_relics.assign(RunState.relics)
	_charms.assign(RunState.charms)
	_gold = RunState.gold


## Adds a line for everything gained since the last look. True if there is a new one.
func _note_gains() -> bool:
	var found: Array[String] = []
	for relic in RunState.relics:
		if not _relics.has(relic):
			found.append("+ %s" % relic.display_name)
	for charm in RunState.charms:
		if not _charms.has(charm):
			found.append("+ %s" % charm.display_name)
	for card in RunState.deck:
		var text := ""
		var called: String = card.data.display_name
		if not _levels.has(card.uid):
			text = "+ %s" % called if card.level <= 1 else "+ %s, level %d" % [called, card.level]
		elif card.level > int(_levels[card.uid]):
			text = "%s: level %d" % [called, card.level]
		if text == "":
			continue
		if _finds.has(called):
			text += " (survive this world to keep it)"
		if not found.has(text): # A spell levels in all its copies.
			found.append(text)
	if RunState.gold > _gold:
		found.append("+%d gold" % (RunState.gold - _gold))
	_remember()
	_lines.append_array(found)
	return not found.is_empty()


func _build() -> void:
	_sync_free()
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	UiKit.run_header(_root)
	var column := UiKit.centered_column(_root, 20)
	UiKit.below_header(column)
	var title := UiKit.title("Rewards")
	title.name = "Title"
	column.add_child(title)
	_add_after_fight(column)
	if not _lines.is_empty():
		_add_gains(column)
	if _done:
		var button := UiKit.primary_button("To the shop", _to_shop, 220)
		button.name = "ToShop"
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(button)


func _add_gains(column: VBoxContainer) -> void:
	var box := UiKit.group(column, 8, 20)
	(box.get_parent() as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var grid := GridContainer.new()
	grid.name = "Gains"
	grid.columns = 1 if _lines.size() <= 6 else 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	for text in _lines:
		var line := UiKit.label(text, 20, UiKit.BETTER)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(line)


func _to_shop() -> void:
	RunState.leave_rewards()
	EventBus.go_to("shop")


static func _is_reward(node: Node) -> bool:
	return node is FreeChoice or node is CharmPicker or node is RecipePagePicker or node is PickScreen \
			or node is LevelUpPicker or node.name == &"ChestShade" or node.name == &"CardRaise"


func _note_free() -> void:
	_chest_contents = {"relics": 0, "cards": 0, "picks": 0, "epic": 0, "legendary": 0, "extra": ""}
	for offer in _free:
		var count: int = (offer["options"] as Array).size()
		match offer["kind"]:
			&"relic":
				_chest_contents["relics"] = count
				for relic: RelicData in offer["options"]:
					if relic.rarity == CardData.Rarity.EPIC:
						_chest_contents["epic"] += 1
					elif relic.rarity == CardData.Rarity.LEGENDARY:
						_chest_contents["legendary"] += 1
			&"card":
				_card_picks = offer["picks"]
				_chest_contents["cards"] = count
				_chest_contents["picks"] = offer["picks"]
			&"totem":
				_chest_contents["extra"] = "A totem to choose"


## Drops what was taken, or can't be taken any more.
func _sync_free() -> void:
	for i in range(_free.size() - 1, -1, -1):
		var offer := _free[i]
		var options: Array = offer["options"]
		var gone := false
		match offer["kind"]:
			&"relic":
				options.assign(options.filter(func(r: RelicData) -> bool: return not RunState.relics.has(r)))
				gone = not RunState.pending_relic_choice
			&"card":
				options.assign(options.filter(func(c: CardData) -> bool:
					return RunState.level_after_acquire(c) <= RunState.rules.max_level))
				gone = int(offer["picks"]) <= 0
			&"totem":
				gone = RunState.totem_offer.is_empty()
			&"charm":
				gone = RunState.charm_offer.is_empty()
		if gone or options.is_empty():
			_free.remove_at(i)


# ---------------------------------------------------------------- free offers

func _free_offer(kind: StringName) -> Dictionary:
	for offer in _free:
		if offer["kind"] == kind:
			return offer
	return {}


func _choice_open() -> bool:
	return get_children().any(func(c: Node) -> bool: return _is_reward(c) and not c.is_queued_for_deletion())


func _open_free(kind: StringName) -> void:
	var offer := _free_offer(kind)
	if offer.is_empty() or _choice_open():
		return
	Sfx.play("card")
	if kind == &"charm":
		var picker := CharmPicker.open_offer(self)
		picker.connect("finished", func(_message: String) -> void: _claimed())
		return
	_choice = FreeChoice.new().setup(offer, _card_picks, _take_free.bind(kind))
	_choice.leave = _pass.bind(kind)
	add_child(_choice)


## "Take nothing": the offer is gone for good.
func _pass(kind: StringName) -> void:
	_free.erase(_free_offer(kind))
	match kind:
		&"relic":
			RunState.pending_relic_choice = false
		&"totem":
			RunState.totem_offer.clear()
	_claimed()


func _take_free(option: Resource, kind: StringName) -> void:
	var offer := _free_offer(kind)
	if offer.is_empty():
		return
	match kind:
		&"card":
			var card := option as CardData
			if FreeChoice.is_find(card) and not RunState.pending_next_act: # Else it unlocks at once.
				_finds.append(card.display_name)
			RunState.acquire(card)
			(offer["options"] as Array).erase(card)
			offer["picks"] = int(offer["picks"]) - 1
			Sfx.play("card")
		&"relic":
			RunState.add_relic(option as RelicData)
			RunState.pending_relic_choice = false
			Sfx.play("relic")
		&"totem":
			RunState.take_totem_offer(RunState.totem_offer.find(option as CardData))
			Sfx.play("card")
	_claimed()


## Something free was taken (or passed): the list says what.
func _claimed() -> void:
	_note_gains()
	_build()
	if is_instance_valid(_choice) and not _choice.is_queued_for_deletion():
		if _free.any(func(o: Dictionary) -> bool: return is_same(o, _choice.offer)):
			_choice.refresh()
		else:
			_choice.close()
	LevelUpPicker.open_if_pending(self, _build)


## Moves the cards unlocked by a deed from the run's news to this screen; other ids stay.
func _take_deeds() -> void:
	for id: StringName in RunState.new_unlocks.duplicate():
		var card: CardData = CardDB.library.cards.get(id)
		if card != null:
			_deeds.append(card)
			RunState.new_unlocks.erase(id)


# ---------------------------------------------------------------- after the fight

## The fight's class (a boss: the chest, click to open it), the world that is cleared, what it
## unlocked and who grew closer.
func _add_after_fight(column: VBoxContainer) -> void:
	if RunState.current_node < 0 or not RunState.map[RunState.current_node].is_battle():
		return
	var line := HFlowContainer.new()
	line.name = "AfterFight"
	line.custom_minimum_size.x = LINE_WIDTH
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.alignment = FlowContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("h_separation", 28)
	line.add_theme_constant_override("v_separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boss: bool = RunState.map[RunState.current_node].type == MapNode.Type.BOSS
	if boss and not RunState.boss_chest.is_empty():
		line.add_child(_chest_button())
	elif not RunState.fight_rating.is_empty():
		line.add_child(_rating_line())
	if RunState.pending_next_act:
		var text := "%s cleared! You and your heroes are fully healed." % RunState.act_name()
		if RunState.act == RunState.rules.worlds_per_run:
			text = "Every world conquered! The Eternal: endless floors."
		var banner := _line_label(text, UiKit.ORANGE)
		banner.name = "Cleared"
		line.add_child(banner)
	if _new_slot():
		var slot := _line_label("New hero slot: you can now place %d heroes." % RunState.board_limit(), UiKit.GOLD)
		slot.name = "NewSlot"
		line.add_child(slot)
	var won := _unlocked()
	if not won.is_empty():
		var names := PackedStringArray(won.slice(0, 3).map(func(c: CardData) -> String: return c.display_name))
		var more := won.size() - names.size()
		var unlocks := _line_label("Unlocked for your deck: %s%s" % [", ".join(names), " and %d more" % more if more > 0 else ""],
				UiKit.COIN_COLOR)
		unlocks.name = "Unlocks"
		line.add_child(unlocks)
	if RunState.rules.hearts_enabled and not RunState.last_bond_gains.is_empty():
		line.add_child(_bond_gains())
	if line.get_child_count() == 0:
		line.free()
		return
	column.add_child(line)


## The boss just beaten gave a slot.
func _new_slot() -> bool:
	var rules := RunState.rules
	return RunState.places_heroes() and RunState.pending_next_act \
			and RunState.board_limit() > mini(mini(rules.start_slots + RunState.act - 1, rules.max_slots), rules.roster_size)


## The cards this fight unlocked: the world's (a boss) and deed cards.
func _unlocked() -> Array[CardData]:
	var won: Array[CardData] = []
	if RunState.current_node >= 0 and RunState.map[RunState.current_node].type == MapNode.Type.BOSS:
		won.assign(RunState.world_unlocks)
	won.append_array(_deeds.filter(func(c: CardData) -> bool: return not won.has(c)))
	return won


func _line_label(text: String, color: Color) -> Label:
	var label := UiKit.label(text, 18, color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = 30
	return label


func _chest_button() -> Button:
	var grade: int = RunState.boss_chest["grade"]
	var gold := int(RunState.boss_chest.get("gold", 0))
	var button := UiKit.button("%s class chest%s" % [ChestRating.letter(grade as ChestRating.Grade),
			"  +%d gold" % gold if gold > 0 else ""], _open_chest.bind(true), 0)
	button.name = "ChestClass"
	button.custom_minimum_size.y = 30
	button.add_theme_color_override("font_color", ChestView.color_of(grade))
	button.tooltip_text = "Open the chest: why this class and what was in it"
	return button


## Why the boss gave what it gave: by itself after the fight, and `again` when asked.
func _open_chest(again: bool) -> void:
	var shade := ColorRect.new()
	shade.name = "ChestShade"
	shade.color = Color(0.02, 0.05, 0.06, 0.97)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.z_index = UiKit.POPUP_Z
	add_child(shade)
	var view := ChestView.new().setup(RunState.boss_chest, _chest_contents)
	view.finished.connect(shade.queue_free)
	shade.add_child(view)
	if again:
		(view.find_child("TakeRewards", true, false) as Button).text = "Back"


## After the boss chest: a spell or hero gains a level for free, or skipping pays gold.
func _open_card_raise() -> void:
	var picker := DeckPicker.new()
	picker.name = "CardRaise"
	picker.close_text = "Skip: +%d gold" % RunState.rules.card_raise_skip_gold
	picker.note = "Free: the hero or spell you pick gains one level, a spell in all its copies."
	picker.esc_closes = false
	picker.setup(DeckPicker.Mode.RAISE, "Boss reward: one free level")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.raise_card(card) != "":
			Sfx.play("relic")
		_build()
		LevelUpPicker.open_if_pending(self, _build))
	picker.cancelled.connect(func() -> void:
		RunState.skip_card_raise()
		Sfx.play("coin")
		_build())
	add_child(picker)


## How fast this fight was: the better the class, the better its cards.
func _rating_line() -> HBoxContainer:
	var rating := RunState.fight_rating
	var grade: int = rating["grade"]
	var line := HBoxContainer.new()
	line.name = "RatingLine"
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_STOP
	line.tooltip_text = _rating_tip(grade, int(rating["par_turns"]))
	var letter := UiKit.title(ChestRating.letter(grade as ChestRating.Grade))
	letter.name = "Letter"
	letter.add_theme_font_size_override("font_size", 34)
	letter.add_theme_color_override("font_color", ChestView.color_of(grade))
	letter.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	letter.add_theme_constant_override("outline_size", 6)
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.custom_minimum_size = Vector2(22, 30)
	line.add_child(letter)
	var turns := int(rating["turns"])
	var pace := _line_label("%d turn%s, %s" % [turns, "" if turns == 1 else "s",
			ChestView.clock(ceili(float(rating["seconds"])))], UiKit.INK)
	pace.name = "Pace"
	line.add_child(pace)
	var why := _line_label("Better class, better cards", UiKit.MUTED)
	why.name = "Why"
	line.add_child(why)
	return line


## What the class above takes. The class is the average of turns and time, rounded down.
func _rating_tip(grade: int, par: int) -> String:
	if grade >= ChestRating.Grade.S:
		return "Class S: the best odds for rare cards and cards to unlock."
	var up := (grade + 1) as ChestRating.Grade
	var turns := ChestRating.max_turns(RunState.rules, up, par)
	var seconds := floori(ChestRating.max_seconds(RunState.rules, up, par))
	var rest := "Both count." if up == ChestRating.Grade.S else "A faster one can make up for the other."
	return "Class %s: win in %d turns or less and %s or less.\n%s S has the best odds." % [
			ChestRating.letter(up), turns, ChestView.clock(seconds), rest]


## The heroes who grew closer in this fight: a portrait and half a heart.
func _bond_gains() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "BondGains"
	row.add_theme_constant_override("separation", 10)
	for hero in RunState.last_bond_gains:
		var entry := HBoxContainer.new()
		entry.name = "Gain_%d" % hero.uid
		entry.add_theme_constant_override("separation", 3)
		var portrait := PlaceChoice.framed_portrait(hero, 30)
		portrait.tooltip_text = "%s grew closer to you: +½ heart" % hero.data.display_name
		entry.add_child(portrait)
		var heart := BondHearts.create(1, 2, 1)
		heart.tooltip_text = portrait.tooltip_text
		heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		entry.add_child(heart)
		row.add_child(entry)
	return row
