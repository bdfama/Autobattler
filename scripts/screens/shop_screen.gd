extends Control
## Buy heroes, skills, items and cards (duplicates level them up), buy a relic or a surprise
## pack, use a service or reroll the offers.
## Framed sections: heroes, skills & items and cards on top; relics, pack and services below.

const MARGIN := 24.0
const GAP := 8.0
const TOP_Y := 54.0
const TOP_HEIGHT := 386.0
const BOTTOM_Y := TOP_Y + TOP_HEIGHT + GAP
const BOTTOM_HEIGHT := 264.0
## Widths of the outer and the middle top section.
const SIDE_WIDTH := 476.0
const MIDDLE_WIDTH := 264.0
const RELIC_WIDTH := 320
const RELICS_SECTION_WIDTH := RELIC_WIDTH * 2 + 56.0
const PACK_WIDTH := 160.0
const SERVICES_WIDTH := 1280.0 - MARGIN * 2 - RELICS_SECTION_WIDTH - PACK_WIDTH - GAP * 2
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
## Kind of the surprise pack for sale, &"" if this shop has none.
var _pack: StringName = &""
var _pack_sold: bool = false
var _message: String = ""
var _root: Control


func _ready() -> void:
	ScreenBackdrop.add_to(self)
	_offers = RunState.shop_offers()
	_roll_origins()
	_relics = RunState.random_relics(RunState.rules.shop_relics)
	_pack = RunState.shop_pack() # After the other rolls, so those stay as they were.
	_build()


func _roll_origins() -> void:
	_origins.clear()
	for card: CardData in _offers["heroes"]:
		_origins.append(RunState.offered_origin(card))


func _build() -> void:
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_add_interest(UiKit.run_header(_root))
	for section: Array in TOP_SECTIONS:
		var column := _section(section[0], section[1], Rect2(section[2], TOP_Y, section[3], TOP_HEIGHT))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 40)
		column.add_child(row)
		for i in _offers[section[0]].size():
			row.add_child(_card_slot(section[0], i))
	_build_relics()
	_build_pack()
	_build_services()


## What saving gold is worth, right beside the gold.
func _add_interest(bar: HBoxContainer) -> void:
	var amount := RunState.interest()
	var chip := HBoxContainer.new()
	chip.name = "Interest"
	chip.add_theme_constant_override("separation", 3)
	chip.tooltip_text = "+%d gold extra after your next won fight\n%s" % [amount, UiKit.interest_rule()]
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	chip.add_child(UiKit.icon("coin", 16))
	chip.add_child(UiKit.icon("up", 16))
	var value := UiKit.label("+%d" % amount, 17, UiKit.BETTER if amount > 0 else UiKit.MUTED)
	value.name = "Value"
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(value)
	bar.add_child(chip)
	bar.move_child(chip, bar.get_node("Gold").get_index() + 1)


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


func _card_slot(key: String, index: int) -> Control:
	var card: CardData = _offers[key][index]
	var slot := VBoxContainer.new()
	slot.name = "Offer_%s_%d" % [key, index]
	slot.custom_minimum_size.x = CardView.FULL_SIZE.x
	slot.add_theme_constant_override("separation", 4)
	if _sold.has(key + str(index)):
		var empty := _sold_place()
		empty.custom_minimum_size = CardView.FULL_SIZE
		slot.add_child(empty)
		return slot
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
	var column := _section("relics", "Relics", Rect2(MARGIN, BOTTOM_Y, RELICS_SECTION_WIDTH, BOTTOM_HEIGHT),
		UiKit.RELIC_COLOR)
	# The prices share the heading's line, each above its relic: long relic texts need the height.
	var head: HBoxContainer = column.get_node("Head")
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.custom_minimum_size.y = 36
	var title := head.get_child(0)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	var price := RunState.rules.relic_price
	for i in _relics.size():
		var relic := _relics[i]
		var above := HBoxContainer.new()
		above.custom_minimum_size.x = RELIC_WIDTH
		head.add_child(above)
		if i == 0:
			title.reparent(above, false)
		var space := _blank(Vector2.ZERO)
		space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		above.add_child(space)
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
		var buy := _price_button(price, "", _buy_relic.bind(i))
		buy.name = "BuyRelic_%d" % i
		buy.disabled = RunState.gold < price
		above.add_child(buy)
		var card := UiKit.relic_card(relic, _buy_relic.bind(i), "", RELIC_WIDTH)
		card.name = "Relic_%d" % i
		card.disabled = RunState.gold < price
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.add_child(card)


func _build_pack() -> void:
	var x := MARGIN + RELICS_SECTION_WIDTH + GAP
	var title: String = "Pack" if _pack_sold else PackPicker.TITLES.get(_pack, "Pack")
	var column := _section("pack", title, Rect2(x, BOTTOM_Y, PACK_WIDTH, BOTTOM_HEIGHT))
	(column.get_node("Head") as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	var slot := VBoxContainer.new()
	slot.name = "Pack"
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot.add_theme_constant_override("separation", 4)
	column.add_child(slot)
	if _pack_sold or _pack == &"":
		var empty := _sold_place()
		if not _pack_sold:
			empty.name = "NoPack"
			empty.get_child(0).free()
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.add_child(empty)
		return
	var rules := RunState.rules
	var what: String = {&"heroes": "heroes", &"cards": "spells", &"charms": "charms"}[_pack]
	var tip := "Open it and take 1 of %d %s" % [rules.pack_options, what]
	var art := PackPicker.PackArt.new().setup(_pack)
	art.name = "Art"
	art.tooltip_text = tip
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.pressed.connect(_buy_pack)
	slot.add_child(art)
	var buy := _price_button(rules.pack_price, "", _buy_pack)
	buy.name = "BuyPack"
	buy.tooltip_text = tip
	buy.disabled = RunState.gold < rules.pack_price
	buy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.add_child(buy)


func _build_services() -> void:
	var x := MARGIN + RELICS_SECTION_WIDTH + PACK_WIDTH + GAP * 2
	var column := _section("services", "Services", Rect2(x, BOTTOM_Y, SERVICES_WIDTH, BOTTOM_HEIGHT))
	column.add_theme_constant_override("separation", 3)
	# The message shares the heading's line, so it never moves anything.
	var message := UiKit.label(_message, 15, Color("9be8b4"))
	message.name = "Message"
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	message.mouse_filter = Control.MOUSE_FILTER_PASS
	message.tooltip_text = _message
	column.get_node("Head").add_child(message)
	var rules := RunState.rules
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	column.add_child(pair)
	var remove := _service("Remove", "Remove", rules.remove_price, _remove,
		_removed_here or RunState.deck.size() <= 1)
	remove.tooltip_text = "Remove a card, hero or skill (once per shop)"
	pair.add_child(remove)
	var upgrade := _service("Upgrade", "Upgrade", rules.upgrade_spell_price, _upgrade,
		_upgraded_here or RunState.upgradable_spells().is_empty())
	upgrade.tooltip_text = "Upgrade a spell (once per shop)"
	pair.add_child(upgrade)
	for i in RunState.afflictions.size():
		var affliction := RunState.afflictions[i]
		var cleanse := _service("Cleanse_%d" % i, "Cleanse %s" % affliction.display_name, rules.cleanse_price,
			_cleanse.bind(affliction), false)
		cleanse.tooltip_text = affliction.build_description()
		cleanse.clip_text = true
		column.add_child(cleanse)
	var space := _blank(Vector2.ZERO)
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	column.add_child(foot)
	foot.add_child(_reroll_button())
	var leave := UiKit.primary_button("Leave", func() -> void: EventBus.go_to("map"), 0)
	leave.name = "Leave"
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(leave)


## Round arrow, coin and price.
func _reroll_button() -> Button:
	var price := RunState.reroll_price()
	var short := RunState.gold < price
	var button := UiKit.button("", _reroll, 0)
	button.name = "Reroll"
	button.disabled = short
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = "Reroll: new heroes, skills, items, cards and relics, sold places fill up again.\n" \
		+ "Each reroll costs %d more in this shop." % RunState.rules.reroll_price_step
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var arrows := UiKit.icon("coin")
	arrows.name = "Arrows"
	arrows.texture = load("res://art/ui/reroll.png")
	arrows.custom_minimum_size = Vector2(32, 32)
	arrows.modulate.a = 0.5 if short else 1.0
	row.add_child(arrows)
	var cost := UiKit.stat("coin", str(price), 20, PlaceChoice.SHORT_COLOR if short else UiKit.COIN_COLOR)
	cost.name = "Price"
	row.add_child(cost)
	return button


## New heroes, skills, items, cards and relics; the pack and the used services stay.
func _reroll() -> void:
	if not RunState.reroll_shop():
		return
	var shown: Array[CardData] = []
	for key: String in _offers:
		shown.append_array(_offers[key])
	_offers = RunState.shop_offers(shown)
	_roll_origins()
	_relics = RunState.random_relics(RunState.rules.shop_relics, _relics)
	_sold.clear()
	_message = ""
	Sfx.play("card")
	_build()
	_flip_in()


## The new offers flip in quickly one after another; they can be clicked right away.
func _flip_in() -> void:
	var slots := _root.find_children("Offer_*", "VBoxContainer", true, false)
	for i in slots.size():
		var slot: Control = slots[i]
		slot.modulate.a = 0.0
		var tween := slot.create_tween()
		tween.tween_interval(0.03 * i)
		tween.tween_callback(func() -> void: slot.pivot_offset = slot.size / 2.0)
		tween.tween_property(slot, "scale", Vector2.ONE, 0.2).from(Vector2(0.1, 1.0)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(slot, "modulate:a", 1.0, 0.1)


func _buy_pack() -> void:
	if _pack_sold or _pack == &"":
		return
	if _pack == &"charms":
		_buy_charm_pack()
		return
	var cards := RunState.open_pack(_pack)
	if cards.is_empty():
		return
	_pack_sold = true
	Sfx.play("coin")
	Sfx.play("relic")
	_build()
	var picker := PackPicker.new().setup(_pack, cards)
	picker.finished.connect(func(message: String) -> void:
		_message = message
		_build()
		LevelUpPicker.open_if_pending(self, _build))
	add_child(picker)


func _buy_charm_pack() -> void:
	var charms := RunState.open_charm_pack()
	if charms.is_empty():
		return
	_pack_sold = true
	Sfx.play("coin")
	Sfx.play("relic")
	_build()
	var picker := CharmPicker.new().setup(PackPicker.TITLES[&"charms"], charms,
		func(index: int, replace: int) -> bool: return RunState.add_charm(charms[index], replace))
	picker.finished.connect(func(message: String) -> void:
		_message = message
		_build())
	add_child(picker)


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
	b.icon = UiKit.icon_texture("coin")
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
		Sfx.play("coin")
		_sold[key + str(index)] = true
		_build()
		LevelUpPicker.open_if_pending(self, _build)


func _buy_relic(index: int) -> void:
	if _sold.has("relics%d" % index):
		return
	if RunState.spend_gold(RunState.rules.relic_price):
		var relic := _relics[index]
		RunState.add_relic(relic)
		Sfx.play("coin")
		Sfx.play("relic")
		_message = "+ %s" % relic.display_name
		_sold["relics%d" % index] = true
		_build()


func _upgrade() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.UPGRADE, "Upgrade which spell?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.rules.upgrade_spell_price):
			_message = RunState.upgrade_spell(card.data)
			Sfx.play("coin")
			_upgraded_here = true
		_build()
		LevelUpPicker.open_if_pending(self, _build))
	add_child(picker)


func _remove() -> void:
	var picker := DeckPicker.new().setup(DeckPicker.Mode.REMOVE, "Remove which card, hero or skill?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.rules.remove_price):
			RunState.remove_card(card)
			Sfx.play("coin")
			_removed_here = true
			_message = "%s removed." % card.data.display_name
		_build())
	add_child(picker)


func _cleanse(affliction: RelicData) -> void:
	if RunState.spend_gold(RunState.rules.cleanse_price):
		RunState.cleanse_affliction(affliction)
		Sfx.play("coin")
		_message = "%s cleansed." % affliction.display_name
		_build()
