extends Control
## Buy heroes, skills, items and cards (duplicates level them up), buy a relic or use a service.
## Framed sections: heroes, skills & items and cards on top, relics and services below.

const MARGIN := 24.0
const GAP := 8.0
const TOP_Y := 54.0
const TOP_HEIGHT := 406.0
const BOTTOM_Y := TOP_Y + TOP_HEIGHT + GAP
const BOTTOM_HEIGHT := 244.0
## Widths of the outer and the middle top section; relics span the first two.
const SIDE_WIDTH := 476.0
const MIDDLE_WIDTH := 264.0
const RELIC_WIDTH := 344
## Section key, heading, x, width.
const TOP_SECTIONS := [
	["heroes", "Heroes", MARGIN, SIDE_WIDTH],
	["gear", "Skills & items", MARGIN + SIDE_WIDTH + GAP, MIDDLE_WIDTH],
	["cards", "Cards", MARGIN + SIDE_WIDTH + MIDDLE_WIDTH + GAP * 2, SIDE_WIDTH],
]

var _offers: Dictionary = {}
## Origin of each offered hero; stays shown after it is sold.
var _origins: Array[CardInstance.Origin] = []
var _relics: Array[RelicData] = []
## "heroes0", "relics1" and so on.
var _sold: Dictionary = {}
var _removed_here: bool = false
var _upgraded_here: bool = false
var _message: String = ""
var _root: Control


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_offers = RunState.shop_offers()
	for card: CardData in _offers["heroes"]:
		_origins.append(RunState.offered_origin(card))
	_relics = RunState.random_relics(RunState.rules.shop_relics)
	_build()


func _build() -> void:
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	UiKit.run_header(_root)
	for section: Array in TOP_SECTIONS:
		var column := _section(section[0], section[1], Rect2(section[2], TOP_Y, section[3], TOP_HEIGHT))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 40)
		column.add_child(row)
		for i in _offers[section[0]].size():
			row.add_child(_card_slot(section[0], i))
	_build_relics()
	_build_services()


## A framed section with its heading; returns the column for its content.
func _section(key: String, title: String, rect: Rect2, accent: Color = UiKit.TRIM) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = "Section_%s" % key
	var style := UiKit.panel_style(UiKit.PANEL if accent == UiKit.TRIM else accent.darkened(0.72), accent, 2)
	style.set_content_margin_all(12)
	style.content_margin_left = 20
	style.content_margin_right = 20
	panel.add_theme_stylebox_override("panel", style)
	panel.position = rect.position
	panel.size = rect.size
	_root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var head := HBoxContainer.new()
	head.name = "Head"
	head.add_theme_constant_override("separation", 16)
	column.add_child(head)
	var label := UiKit.heading(title, 17, UiKit.GOLD if accent == UiKit.TRIM else accent.lightened(0.35))
	head.add_child(label)
	return column


## The colored rarity name over an offer. Drop it once cards and relic cards show it themselves.
func _rarity_tag(rarity: CardData.Rarity) -> Label:
	var tag := UiKit.label(CardData.rarity_name(rarity), 15, UiKit.rarity_color(rarity))
	tag.name = "RarityTag"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return tag


func _card_slot(key: String, index: int) -> Control:
	var card: CardData = _offers[key][index]
	var slot := VBoxContainer.new()
	slot.name = "Offer_%s_%d" % [key, index]
	slot.custom_minimum_size.x = CardView.FULL_SIZE.x
	slot.add_theme_constant_override("separation", 4)
	if _sold.has(key + str(index)):
		slot.add_child(_blank(Vector2(0, 20)))
		var empty := _sold_place()
		empty.custom_minimum_size = CardView.FULL_SIZE
		slot.add_child(empty)
		return slot
	# Heroes have no rarity to speak of as long as they are all common.
	if key != "heroes" or card.rarity != CardData.Rarity.COMMON:
		var tag := _rarity_tag(card.rarity)
		tag.custom_minimum_size.y = 20
		slot.add_child(tag)
	else:
		slot.add_child(_blank(Vector2(0, 20)))
	var level := RunState.level_after_acquire(card)
	var shown := mini(level, RunState.rules.max_level)
	var price := card.get_shop_price()
	var can_buy := RunState.gold >= price and RunState.can_acquire(card)
	var view: CardView
	if key == "heroes" and _origins[index] != CardInstance.Origin.NONE:
		var offered := CardInstance.new(card, shown)
		offered.origin = _origins[index]
		view = CardView.new().setup_instance(offered, true) # Draws the origin badge.
	else:
		view = CardView.new().setup(card, shown, true)
	view.dimmed = not can_buy
	view.pressed.connect(_buy.bind(key, index))
	slot.add_child(view)
	var buy: Button
	if not RunState.can_acquire(card):
		buy = _plain_button("Max level", _buy.bind(key, index))
	else:
		buy = _price_button(price, "" if level == 1 else " → Lv%d" % level, _buy.bind(key, index))
	buy.name = "Buy_%s_%d" % [key, index]
	buy.disabled = not can_buy
	buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.add_child(buy)
	return slot


func _build_relics() -> void:
	var column := _section("relics", "Relics", Rect2(MARGIN, BOTTOM_Y, SIDE_WIDTH + GAP + MIDDLE_WIDTH, BOTTOM_HEIGHT),
		UiKit.RELIC_COLOR)
	# The message shares the heading's line, so it never moves anything.
	var message := UiKit.label(_message, 15, Color("9be8b4"))
	message.name = "Message"
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	message.mouse_filter = Control.MOUSE_FILTER_PASS
	message.tooltip_text = _message
	column.get_node("Head").add_child(message)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	var price := RunState.rules.relic_price
	for i in _relics.size():
		var relic := _relics[i]
		var slot := VBoxContainer.new()
		slot.name = "Offer_relics_%d" % i
		slot.custom_minimum_size.x = RELIC_WIDTH
		slot.add_theme_constant_override("separation", 4)
		row.add_child(slot)
		if _sold.has("relics%d" % i):
			var empty := _sold_place()
			empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
			slot.add_child(empty)
			continue
		var top := HBoxContainer.new()
		slot.add_child(top)
		var tag := _rarity_tag(relic.rarity)
		tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		top.add_child(tag)
		var buy := _price_button(price, "", _buy_relic.bind(i))
		buy.name = "BuyRelic_%d" % i
		buy.disabled = RunState.gold < price
		top.add_child(buy)
		var card := UiKit.relic_card(relic, _buy_relic.bind(i), "", RELIC_WIDTH)
		card.name = "Relic_%d" % i
		card.disabled = RunState.gold < price
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.add_child(card)


func _build_services() -> void:
	var x := MARGIN + SIDE_WIDTH + MIDDLE_WIDTH + GAP * 2
	var column := _section("services", "Services", Rect2(x, BOTTOM_Y, SIDE_WIDTH, BOTTOM_HEIGHT))
	column.add_theme_constant_override("separation", 3)
	var rules := RunState.rules
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	column.add_child(pair)
	var remove := _service("Remove", "Remove a card", rules.remove_price, _remove,
		_removed_here or RunState.deck.size() <= 1)
	pair.add_child(remove)
	var upgrade := _service("Upgrade", "Upgrade a spell", rules.upgrade_spell_price, _upgrade,
		_upgraded_here or RunState.upgradable_spells().is_empty())
	pair.add_child(upgrade)
	for i in RunState.afflictions.size():
		var affliction := RunState.afflictions[i]
		var cleanse := _service("Cleanse_%d" % i, "Cleanse %s" % affliction.display_name, rules.cleanse_price,
			_cleanse.bind(affliction), false)
		cleanse.tooltip_text = affliction.build_description()
		column.add_child(cleanse)
	var space := _blank(Vector2.ZERO)
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	var leave := UiKit.primary_button("Leave", func() -> void: EventBus.go_to("map"))
	leave.name = "Leave"
	leave.custom_minimum_size.y = 38
	column.add_child(leave)


func _service(node_name: String, text: String, price: int, on_pressed: Callable, unavailable: bool) -> Button:
	var b := _price_button(price, " · " + text, on_pressed)
	b.name = node_name
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = unavailable or RunState.gold < price
	return b


## A low button, so that every service fits.
func _plain_button(text: String, on_pressed: Callable) -> Button:
	var b := UiKit.button(text, on_pressed, 0)
	b.custom_minimum_size.y = 36
	var states := {
		"normal": [UiKit.INSET, UiKit.TRIM],
		"hover": [UiKit.INSET.lightened(0.12), UiKit.GOLD],
		"pressed": [UiKit.INSET.darkened(0.3), UiKit.GOLD],
		"disabled": [UiKit.DISABLED_FILL, UiKit.DISABLED_TRIM],
	}
	for state: String in states:
		var style := PixelFrame.create(states[state][0], states[state][1])
		style.set_content_margin_all(2)
		style.content_margin_left = 9
		style.content_margin_right = 9
		b.add_theme_stylebox_override(state, style)
	return b


## Coin and number, reddish when you can't pay it.
func _price_button(price: int, suffix: String, on_pressed: Callable) -> Button:
	var b := _plain_button(str(price) + suffix, on_pressed)
	b.icon = PlaceChoice.scaled_icon("coin")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 6)
	b.add_theme_color_override("font_disabled_color",
		PlaceChoice.SHORT_COLOR if RunState.gold < price else UiKit.DISABLED_TEXT)
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.6))
	return b


## The empty, sunken place of something that was bought.
func _sold_place() -> PanelContainer:
	var place := PanelContainer.new()
	place.name = "Sold"
	place.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.INSET, UiKit.TRIM_DARK, 2).sunken())
	var label := UiKit.heading("Sold", 22, UiKit.MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place.add_child(label)
	return place


func _blank(min_size: Vector2) -> Control:
	var blank := Control.new()
	blank.custom_minimum_size = min_size
	blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return blank


func _buy(key: String, index: int) -> void:
	var card: CardData = _offers[key][index]
	if _sold.has(key + str(index)) or not RunState.can_acquire(card):
		return
	if RunState.spend_gold(card.get_shop_price()):
		_message = RunState.acquire(card)
		_sold[key + str(index)] = true
		_build()
		LevelUpPicker.open_if_pending(self, _build)


func _buy_relic(index: int) -> void:
	if _sold.has("relics%d" % index):
		return
	if RunState.spend_gold(RunState.rules.relic_price):
		var relic := _relics[index]
		_message = UiKit.relic_gain_message(relic, RunState.add_relic(relic))
		_sold["relics%d" % index] = true
		_build()


func _upgrade() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.UPGRADE, "Upgrade which spell?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.rules.upgrade_spell_price):
			_message = RunState.upgrade_spell(card.data)
			_upgraded_here = true
		_build()
		LevelUpPicker.open_if_pending(self, _build))
	add_child(picker)


func _remove() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.REMOVE, "Remove which card, hero or skill?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.rules.remove_price):
			RunState.remove_card(card)
			_removed_here = true
			_message = "%s removed." % card.data.display_name
		_build())
	add_child(picker)


func _cleanse(affliction: RelicData) -> void:
	if RunState.spend_gold(RunState.rules.cleanse_price):
		RunState.cleanse_affliction(affliction)
		_message = "%s cleansed." % affliction.display_name
		_build()
