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
var _picks_total: int = 1
var _relic_done: bool = false
var _root: Control
var _cards: Array[CardData] = []
var _relics: Array[RelicData] = []
var _message: String = ""
var _is_battle: bool = false
## RunState.boss_chest after a boss, else empty.
var _chest: Dictionary = {}


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_is_battle = RunState.map[RunState.current_node].is_battle()
	_card_done = not _is_battle
	_relic_done = not RunState.pending_relic_choice
	if RunState.map[RunState.current_node].type == MapNode.Type.BOSS:
		_chest = RunState.boss_chest
	if _is_battle:
		var rules := RunState.rules
		var elite := RunState.is_elite_node()
		_picks_left = rules.elite_reward_picks if elite else 1
		var options := rules.elite_reward_options if elite else rules.reward_options
		if not _chest.is_empty():
			_picks_left = int(_chest["card_picks"])
			options = int(_chest["card_options"])
		_cards = RunState.reward_cards(options)
		_picks_left = mini(_picks_left, maxi(_cards.size(), 1))
		_picks_total = _picks_left
	if not _relic_done:
		_relics = RunState.random_relics(3) if _chest.is_empty() else RunState.chest_relics()
		_relic_done = _relics.is_empty()
	if _chest.is_empty():
		_show_choices()
	else:
		_show_chest()


## The choices, with the popups of a charm or recipe page on top.
func _show_choices() -> void:
	_build()
	CharmPicker.open_offer(self)
	RecipePagePicker.open_offer(self)


## After a boss the chest comes first: why this class and what is in it.
func _show_chest() -> void:
	var sure := 0
	for relic in _relics:
		if UiKit.RARITY_GRADE[relic.rarity] >= UiKit.RARITY_GRADE[CardData.Rarity.RARE]:
			sure += 1
	var extra := ""
	if not RunState.tile_offer.is_empty():
		extra = "A buff tile to choose"
	elif not RunState.totem_offer.is_empty():
		extra = "A totem to choose"
	var view := ChestView.new().setup(_chest, {"relics": _relics.size(), "cards": _cards.size(), "picks": _picks_total,
		"sure_relics": mini(sure, int(_chest["sure_relics"])), "extra": extra})
	view.finished.connect(func() -> void:
		remove_child(view)
		view.queue_free()
		_show_choices())
	add_child(view)


func _build() -> void:
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	_add_bond_gains(_root)
	var outer := UiKit.centered_column(_root, 4)
	UiKit.below_header(outer)
	var title := ("Elite defeated!" if RunState.is_elite_node() else "Victory!") if _is_battle else "Treasure"
	if not _chest.is_empty():
		title = "%s class chest" % ChestRating.letter(_chest["grade"] as ChestRating.Grade)
	var column := _add_frame(outer, title)
	_add_status(column)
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
		relics.add_child(_heading("%s: choose a relic" % _source()))
		var relic_row := HBoxContainer.new()
		relic_row.alignment = BoxContainer.ALIGNMENT_CENTER
		relic_row.add_theme_constant_override("separation", 14)
		relics.add_child(relic_row)
		for relic in _relics:
			relic_row.add_child(_offer(OfferTile.for_relic(relic), "Relic_%s" % relic.id, relic.display_name, "",
				OfferPopup.relic_info(relic), _pick_relic.bind(relic)))
	if not _card_done:
		var rewards := _section(column)
		var heading := _heading(_reward_heading())
		heading.name = "RewardHeading"
		rewards.add_child(heading)
		_add_groups(rewards)
	var done_text := "Continue" if _card_done and _relic_done else "Skip"
	var foot := HBoxContainer.new() # The banner stands beside the button to save height.
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 20)
	if RunState.pending_next_act:
		var next_name := "Eternal" if RunState.act >= RunState.rules.worlds_per_run else RunState.rules.act_names[RunState.act]
		var banner := UiKit.label("%s cleared! You heal to full." % RunState.act_name(), 18, UiKit.ORANGE)
		if RunState.act == RunState.rules.worlds_per_run:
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


## How fast this fight was: the better the class, the better its cards. Bosses have their chest.
func _add_rating(row: Control) -> void:
	var rating := RunState.fight_rating
	var grade: int = rating["grade"]
	var line := HBoxContainer.new()
	line.name = "RatingLine"
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_STOP
	line.tooltip_text = _rating_tip(grade, int(rating["par_turns"]))
	row.add_child(line)
	var letter := UiKit.title(ChestRating.letter(grade as ChestRating.Grade))
	letter.name = "Letter"
	letter.add_theme_font_size_override("font_size", 38)
	letter.add_theme_color_override("font_color", ChestView.color_of(grade))
	letter.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	letter.add_theme_constant_override("outline_size", 6)
	var holder := Control.new() # Lets the big letter overlap the margins, so the line stays low.
	holder.custom_minimum_size = Vector2(22, 26)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(holder)
	holder.add_child(letter)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	letter.grow_horizontal = Control.GROW_DIRECTION_BOTH
	letter.grow_vertical = Control.GROW_DIRECTION_BOTH
	var turns := int(rating["turns"])
	var pace := UiKit.heading("%d turn%s, %s" % [turns, "" if turns == 1 else "s",
			ChestView.clock(ceili(float(rating["seconds"])))], 18, UiKit.INK)
	pace.name = "Pace"
	line.add_child(pace)
	var why := UiKit.label("Better class, better cards", 16, UiKit.MUTED)
	why.name = "Why"
	line.add_child(why)
	for label: Label in [pace, why]:
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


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


## The locked finds that surviving this world made yours.
func _add_unlocks(row: Control) -> void:
	var names := PackedStringArray(RunState.world_unlocks.slice(0, 3).map(func(c: CardData) -> String: return c.display_name))
	var more := RunState.world_unlocks.size() - names.size()
	var line := UiKit.label("Unlocked for your deck: %s%s" % [", ".join(names), " and %d more" % more if more > 0 else ""],
			18, UiKit.COIN_COLOR)
	line.name = "Unlocks"
	row.add_child(line)


## A card that taking it would add to your locked finds (the same test as RunState.acquire).
func _is_find(card: CardData) -> bool:
	return card.is_castable() and RunState.is_locked_find(card) and RunState.find_instance(card) == null \
			and not RunState.reserve.has(card)


## The fight's rating or the world's unlocks, the elite's curse and what you just took share one
## line, to save height.
func _add_status(column: Control) -> void:
	var rated := _is_battle and _chest.is_empty() and not RunState.fight_rating.is_empty()
	var unlocked := RunState.map[RunState.current_node].type == MapNode.Type.BOSS and not RunState.world_unlocks.is_empty()
	if not rated and not unlocked and RunState.last_curse_text == "" and _message == "":
		return
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 24)
	column.add_child(line)
	if rated:
		_add_rating(line)
	if unlocked:
		_add_unlocks(line)
	if RunState.last_curse_text != "":
		line.add_child(UiKit.stat("curse", RunState.last_curse_text.trim_prefix("The elite cursed you: ").trim_prefix("The elite cursed your deck: "),
			18, UiKit.CURSE_TEXT, "The elite cursed you. Remove it at a shop or campfire."))
	if _message != "":
		line.add_child(UiKit.label(_message, 18, Color("7fd69c")))


## Where a boss, elite or treasure gift comes from.
func _source() -> String:
	match RunState.map[RunState.current_node].type:
		MapNode.Type.ELITE:
			return "Elite reward"
		MapNode.Type.BOSS:
			return "Boss reward" if _chest.is_empty() else "From your chest"
		MapNode.Type.TREASURE:
			return "Treasure"
	return "Reward"


func _reward_heading() -> String:
	if not _chest.is_empty():
		return "From your chest: choose %d%s" % [_picks_left, " more" if _picks_left < _picks_total else ""]
	if _picks_left < _picks_total:
		return "Choose %d more" % _picks_left
	return "%s: choose %d" % ["Elite reward" if RunState.is_elite_node() else "You won", _picks_left]


## The offered cards by what they are, side by side: hero skills (and items), deck cards, totems.
func _add_groups(parent: Control) -> void:
	var gear := _cards.filter(func(c: CardData) -> bool: return c.is_gear())
	var totems := _cards.filter(func(c: CardData) -> bool: return c.is_totem())
	var deck := _cards.filter(func(c: CardData) -> bool: return not c.is_gear() and not c.is_totem())
	var items := gear.any(func(c: CardData) -> bool: return c.kind == CardData.Kind.ITEM)
	var groups := [
		["skills", "Hero skills & items" if items else "Hero skills", "goes in a hero's slot",
			UiKit.icon("skill"), UiKit.SKILL_COLOR, gear],
		["cards", "Deck cards", "you draw it in fights", UiKit.icon("skill"), UiKit.SAND, deck],
		["totems", "Totems", "", UiKit.icon("hero"), UiKit.TEAL, totems],
	]
	(groups[1][3] as TextureRect).texture = load("res://art/icons/deck.png")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	for group: Array in groups:
		if (group[5] as Array).is_empty():
			continue
		if row.get_child_count() > 0:
			var divider := ColorRect.new()
			divider.name = "Divider"
			divider.color = Color(UiKit.TRIM, 0.7)
			divider.custom_minimum_size.x = 2
			row.add_child(divider)
		row.add_child(_group(group[0], group[1], group[2], group[3], group[4], group[5]))


func _group(key: String, title: String, hint: String, icon: TextureRect, tint: Color, cards: Array) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "Group_%s" % key
	var style := StyleBoxFlat.new()
	style.bg_color = Color(tint, 0.13)
	style.border_color = Color(tint, 0.55)
	style.set_border_width_all(1)
	style.set_content_margin_all(5)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	head.add_child(icon)
	var sign_text := UiKit.heading(title, 17, UiKit.INK)
	sign_text.name = "Sign"
	head.add_child(sign_text)
	var line := UiKit.label(hint if hint != "" else " ", 15, UiKit.MUTED)
	line.name = "Hint"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(line)
	var gap := Control.new() # Room for a tile that lifts.
	gap.custom_minimum_size.y = 4
	box.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for card: CardData in cards:
		var level := RunState.level_after_acquire(card)
		var origin := RunState.offered_origin(card)
		var note := "Lv %d > %d" % [level - 1, level] if level > 1 else "New"
		var info := OfferPopup.card_info(card, level, origin)
		var find := _is_find(card)
		if find:
			OfferPopup.add_find_note(info, RunState.pending_next_act)
		var place := _offer(OfferTile.for_card(card, level, origin), "Reward_%s" % card.id, card.display_name,
			"New card!" if find else note, info, _pick_card.bind(card))
		if find:
			OfferTile.mark_locked(place)
		row.add_child(place)
	return panel


## A reward as in the shop: a click shows it up close with everything it does, and "Take".
func _offer(tile: OfferTile, node_name: String, title: String, note: String, info: Dictionary, take: Callable) -> Control:
	tile.pressed.connect(func() -> void: OfferPopup.open_reward(self, info, take))
	return OfferTile.slot(tile, node_name, title, note)


## The heroes who grew closer in this fight: a portrait and half a heart, left of the window.
func _add_bond_gains(parent: Control) -> void:
	if not RunState.rules.hearts_enabled or RunState.last_bond_gains.is_empty():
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
	style.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", style)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	space.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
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
	section.add_theme_constant_override("separation", 4)
	parent.add_child(section)
	return section


## The buff tile of a boss: on your side of every battlefield for the rest of the run.
func _add_tile_choice(column: Control) -> void:
	var step := _section(column)
	step.add_child(_heading("%s: choose a buff tile" % _source()))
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
	step.add_child(_heading("%s: choose a totem" % _source()))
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
	var keep_later := _is_find(card) and not RunState.pending_next_act # Else it unlocks at once.
	_message = RunState.acquire(card)
	if keep_later:
		_message += " Survive this world to keep it."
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
