class_name FreeChoice
extends Control
## The overlay over the shop for one free offer of a fight (RunState.open_shop()["free"]): the
## totems, buff tiles, relics or cards as tiles. A click shows one up close with "Take", which
## calls `take` with the option. "Take nothing" calls `leave` and closes. The shop keeps the offer
## up to date and calls `refresh()` or `close()`.

const TILE_WIDTH := 220.0

var offer: Dictionary
## func(option: Resource) -> void
var _take: Callable
var _total: int = 1
var _body: Control
## What "Take nothing" drops.
var leave: Callable


func setup(p_offer: Dictionary, total_picks: int, take: Callable) -> FreeChoice:
	offer = p_offer
	_total = total_picks
	_take = take
	name = "FreeChoice"
	return self


func _ready() -> void:
	z_index = UiKit.POPUP_Z
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.06, 0.97)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	refresh()


func close() -> void:
	queue_free()


func title_text() -> String:
	var picks: int = offer["picks"]
	match offer["kind"]:
		&"card":
			if picks < _total:
				return "Choose %d more" % picks
			return "Choose a card" if picks == 1 else "Choose %d cards" % picks
		&"relic":
			return "Choose a relic"
		&"tile":
			return "Choose a buff tile"
	return "Choose a totem"


func refresh() -> void:
	if _body != null:
		remove_child(_body)
		_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	var column := UiKit.centered_column(_body, 18)
	var title := UiKit.title(title_text())
	title.name = "Title"
	column.add_child(title)
	var free := UiKit.label("Free", 20, UiKit.GOLD)
	free.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(free)
	if offer["kind"] == &"card":
		_add_groups(column)
	else:
		var row := _row(column, 16)
		for option: Resource in offer["options"]:
			row.add_child(_place(option))
	if offer["kind"] == &"tile":
		var note := UiKit.label("The hero that starts there gets it, every fight.", 16, UiKit.MUTED)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(note)
	var foot := _row(column, 20)
	foot.add_child(TeamScreen.deck_button(self))
	var shut := UiKit.button("Take nothing", func() -> void:
		if leave.is_valid():
			leave.call()
		close(), 180)
	shut.name = "CloseChoice"
	shut.tooltip_text = "Go on without it."
	foot.add_child(shut)


func _row(parent: Control, separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


func _place(option: Resource) -> Control:
	if option is RelicData:
		var relic := option as RelicData
		var place := _slot(OfferTile.for_relic(relic), "Relic_%s" % relic.id, relic.display_name, "",
				OfferPopup.relic_info(relic), option)
		if RunState.fits_build(relic):
			_add_fits(place)
		return place
	if option is BuffTileData:
		var tile := option as BuffTileData
		var icon := OfferTile.for_icon(tile.icon, tile.display_name, tile.rarity())
		var info := OfferPopup.buff_tile_info(tile)
		icon.pressed.connect(func() -> void: OfferPopup.open_reward(self, info, _take.bind(option)))
		return OfferTile.slot(icon, "BuffTile_%s" % tile.id, tile.display_name, UnitData.zone_name(tile.zone),
				tile.describe(), TILE_WIDTH)
	var totem := option as CardData
	var level := RunState.level_after_acquire(totem)
	return _slot(OfferTile.for_card(totem, level), "Totem_%s" % totem.id, totem.display_name,
			"Level %d" % level if level > 1 else "New", OfferPopup.card_info(totem, level), option)


func _slot(tile: OfferTile, node_name: String, title: String, note: String, info: Dictionary,
		option: Resource) -> Control:
	tile.pressed.connect(func() -> void: OfferPopup.open_reward(self, info, _take.bind(option)))
	return OfferTile.slot(tile, node_name, title, note)


## "Fits your build" under the name.
func _add_fits(place: Control) -> void:
	place.custom_minimum_size.y += 30
	var mark := OfferTile.fits_mark()
	# Only in the tree the theme's font gives the real size.
	mark.ready.connect(func() -> void:
		mark.size = mark.get_combined_minimum_size()
		mark.position = Vector2(roundf((place.custom_minimum_size.x - mark.size.x) / 2.0), OfferTile.SIDE + 30))
	place.add_child(mark)


## A card that taking it would add to your locked finds (the same test as RunState.acquire).
static func is_find(card: CardData) -> bool:
	return card.is_castable() and RunState.is_locked_find(card) and RunState.find_instance(card) == null \
			and not RunState.reserve.has(card)


## The offered cards by what they are, side by side: hero skills (and items), deck cards, totems.
func _add_groups(parent: Control) -> void:
	var cards: Array = offer["options"]
	var gear := cards.filter(func(c: CardData) -> bool: return c.is_gear())
	var totems := cards.filter(func(c: CardData) -> bool: return c.is_totem())
	var deck := cards.filter(func(c: CardData) -> bool: return not c.is_gear() and not c.is_totem())
	var items := gear.any(func(c: CardData) -> bool: return c.kind == CardData.Kind.ITEM)
	var groups := [
		["skills", "Items", "goes in a hero's slot",
			UiKit.icon("skill"), UiKit.SKILL_COLOR, gear],
		["cards", "Deck cards", "you draw it in fights", UiKit.icon("skill"), UiKit.SAND, deck],
		["totems", "Totems", "", UiKit.icon("hero"), UiKit.TEAL, totems],
	]
	(groups[1][3] as TextureRect).texture = load("res://art/icons/deck.png")
	var row := _row(parent, 8)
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
	var head := _row(box, 6)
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
	var row := _row(box, 8)
	for card: CardData in cards:
		var level := RunState.level_after_acquire(card)
		var origin := RunState.offered_origin(card)
		var info := OfferPopup.card_info(card, level, origin)
		var find := is_find(card)
		if find:
			OfferPopup.add_find_note(info, RunState.pending_next_act)
		var note := "New card!" if find else ("Extra choice" if level > RunState.max_level_of(card) \
				else "Lv %d > %d" % [level - 1, level] if level > 1 else "New")
		var place := _slot(OfferTile.for_card(card, level, origin), "Reward_%s" % card.id, card.display_name,
				note, info, card)
		if find:
			OfferTile.mark_locked(place)
		row.add_child(place)
	return panel
