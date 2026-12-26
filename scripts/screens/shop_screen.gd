class_name ShopScreen
extends Control
## Buy heroes, skills, items and cards (duplicates level them up), buy a relic or one of two
## surprise packs, use the one service of this shop or reroll the offers.
## It comes after every fight, once the rewards are handed out (rewards_screen.gd).
## Its parts: ShopServices, ShopPacks and ShopBossCorner.
## A painted stall: every offer is a picture on a shelf with its price below; a click opens
## the close-up (OfferPopup) with Buy. Remove and Upgrade open the deck picker at once.

## Section key, sign, center x, top of the sign.
const SECTIONS := [
	["heroes", "Heroes", 320.0, 138.0], ["gear", "Items", 640.0, 138.0], ["cards", "Deck cards", 960.0, 138.0],
	["relics", "Relics", 320.0, 362.0], ["pack", "Packs", 640.0, 362.0], ["services", "Service", 960.0, 362.0],
]
## Distance between the centers of two tiles on a shelf.
const SPACING := 152.0
## From the top of the sign to the tiles, and the height of a place (tile and price).
const SIGN_STEP := 36.0
const SLOT_HEIGHT := 184.0
## Room between two shelves, and between two things on the counter.
const SHELF_GAP := 16.0
const COUNTER_LEFT := 70.0
const COUNTER_RIGHT := 1210.0
const COUNTER_GAP := 10.0
const LOCKED_FILL := Color("5a4518")
const SIGN_FILL := Color("2a1d19")
const WOOD_TRIM := Color("86603a")
## Eternal: what was switched off for good, at the right under the header (no boss corner then).
const OFF_AT := Vector2(704, 56)

var _offers: Dictionary = {}
## Origin of each offered hero; stays shown after it is sold.
var _origins: Array[CardInstance.Origin] = []
var _relics: Array[RelicData] = []
## "heroes0", "relics1" and so on.
var _sold: Dictionary = {}
## Kinds of the surprise packs for sale, at most two.
var _packs: Array[StringName] = []
## &"remove", &"upgrade", &"heal", &"retrain", or &"" if this shop has no service.
var _service: StringName = &""
var _message: String = ""
## The message says why something was not done.
var _refused: bool = false
## Cards unlocked in Eternal, which has no rewards screen to say it.
var _news: Array[CardData] = []
var _root: Control
var _popup: OfferPopup
var _services := ShopServices.new(self)
var _pack_shelf := ShopPacks.new(self)
var _boss_corner := ShopBossCorner.new(self)


func _ready() -> void:
	PlaceChoice.add_place(self, "shop")
	_offers = RunState.open_shop()
	_relics = _offers["relics"]
	_packs.assign(_offers["packs"])
	_service = _offers["service"]
	_offers.erase("relics") # Only the card sections stay in _offers.
	_offers.erase("packs")
	_offers.erase("service")
	_roll_origins()
	if RunState.is_eternal() and RunState.pending_next_act: # The boss's world is survived.
		_news.assign(RunState.world_unlocks)
	_build()
	LevelUpPicker.open_if_pending(self, _build)


func _roll_origins() -> void:
	_origins.clear()
	for card: CardData in _offers["heroes"]:
		_origins.append(RunState.offered_origin(card))


## The tutorial keeps gold for what this shop asks for (TutorialRun): says why on the counter.
func _refuse(price: int, thing: Resource = null) -> bool:
	return _show_refusal(RunState.tutorial.buy_refusal(RunState, price, thing))


func _show_refusal(reason: String) -> bool:
	if reason == "":
		return false
	_message = reason
	_refused = true
	_build()
	return true


func _build() -> void:
	_restock()
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_add_interest(UiKit.run_header(_root))
	for section: Array in SECTIONS:
		_build_section(section[0], section[1], section[2], section[3])
	_boss_corner._build_boss()
	_build_news()
	_build_off()
	_build_counter()


## Offers that can't grow any more (after a buy, pack, upgrade or level-up) make place for
## new ones; a replaced hero gets its origin rolled.
func _restock() -> void:
	var before: Array = (_offers["heroes"] as Array).duplicate()
	if not RunState.refresh_stock(_offers, _relics, _sold):
		return
	var heroes: Array = _offers["heroes"]
	_origins.resize(heroes.size())
	for i in heroes.size():
		if i >= before.size() or before[i] != heroes[i]:
			_origins[i] = RunState.offered_origin(heroes[i])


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


## A wooden sign with the places of its offers in a row below it.
func _build_section(key: String, title: String, center: float, top: float) -> void:
	var count: int = 1
	match key:
		"relics":
			count = _relics.size()
		"services":
			count = 1
		"pack":
			count = maxi(_packs.size(), 1)
		"heroes": # The fallen stand first.
			count = _offers["fallen"].size() + _offers["heroes"].size()
		_:
			count = _offers[key].size()
	var gone := _gone_text(key) if count == 0 else ""
	if key == "gear" and not (_offers[key] as Array).any(func(c: CardData) -> bool: return c.kind == CardData.Kind.ITEM):
		title = "Items"
	var width := maxf(count * SPACING - (SPACING - OfferTile.SIDE), OfferTile.SIDE)
	if key == "heroes": # Three fallen would reach into the gear shelf.
		var gear_width: float = (_offers["gear"] as Array).size() * SPACING - (SPACING - OfferTile.SIDE)
		center = minf(center, SECTIONS[1][2] - gear_width / 2.0 - SHELF_GAP - width / 2.0)
	var section := Control.new()
	section.name = "Section_%s" % key
	section.position = Vector2(center - width / 2.0, top)
	section.size = Vector2(width, SIGN_STEP + SLOT_HEIGHT)
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(section)
	var board := OfferTile.plate(SIGN_FILL, WOOD_TRIM, 12)
	board.name = "Sign"
	var text := UiKit.label(title, 23, UiKit.GOLD)
	text.add_theme_font_override("font", UiKit.title_font())
	board.add_child(text)
	section.add_child(board)
	board.size = board.get_combined_minimum_size()
	board.position = Vector2(roundf((width - board.size.x) / 2.0), 0)
	if gone != "":
		var line := UiKit.label(gone, 17, UiKit.INK)
		line.name = "Gone"
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_color_override("font_outline_color", Color.BLACK)
		line.add_theme_constant_override("outline_size", 5)
		line.custom_minimum_size.x = 260
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		section.add_child(line)
		line.position = Vector2(roundf((width - 260.0) / 2.0), SIGN_STEP + 44.0)
		line.size.x = 260
	for i in count:
		var slot := Control.new()
		slot.position = Vector2(i * SPACING, SIGN_STEP)
		slot.size = Vector2(OfferTile.SIDE, SLOT_HEIGHT)
		slot.pivot_offset = slot.size / 2.0
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		section.add_child(slot)
		match key:
			"relics":
				_fill_relic(slot, i)
			"pack":
				_pack_shelf._fill_pack(slot, i)
			"services":
				_services._fill_service(slot)
			"heroes":
				var dead: int = _offers["fallen"].size()
				if i < dead:
					_fill_fallen(slot, i)
				else:
					_fill_card(slot, key, i - dead)
			_:
				_fill_card(slot, key, i)


## Why an empty shelf stays empty late in Eternal; "" when it is only sold out.
func _gone_text(key: String) -> String:
	var fight := EternalFade.next_fight(RunState)
	if key == "relics" and fight >= EternalFade.RELICS_AFTER + EternalFade.SPREAD:
		return "No relics for sale anymore"
	if key == "gear" and fight >= EternalFade.ITEMS_AFTER + EternalFade.SPREAD:
		return "No items for sale anymore"
	return ""


## Eternal: what the last win switched off for good.
func _build_off() -> void:
	if not RunState.is_eternal() or RunState.last_off.is_empty():
		return
	var back := OfferTile.plate(Color(OfferTile.PLATE_FILL, 0.92), UiKit.GOLD, 10)
	back.name = "OffPlate"
	back.tooltip_text = "%s: %s" % [RelicBar.OFF_WORDS, ", ".join(RunState.last_off)]
	back.mouse_filter = Control.MOUSE_FILTER_PASS
	var line := UiKit.label(back.tooltip_text, 16, UiKit.GOLD)
	line.name = "Off"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 532
	line.max_lines_visible = 3
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(line)
	back.position = OFF_AT
	_root.add_child(back)


func _fill_card(slot: Control, key: String, index: int) -> void:
	slot.name = "Offer_%s_%d" % [key, index]
	if _sold.has(key + str(index)):
		slot.add_child(_sold_place())
		return
	var card: CardData = _offers[key][index]
	var level := RunState.level_after_acquire(card)
	var origin: CardInstance.Origin = _origins[index] if key == "heroes" else CardInstance.Origin.NONE
	var tile := OfferTile.for_card(card, level, origin)
	tile.pressed.connect(_open_card.bind(key, index))
	slot.add_child(tile)
	_mark_locked(tile)
	if not RunState.can_acquire(card):
		tile.dim()
		var full := "%d totems max" % RunState.rules.max_totems if card.is_totem() else "Roster full"
		slot.add_child(_price_plate(-1, full if _roster_full(card) else "Max level"))
		return
	slot.add_child(_price_plate(card.get_shop_price()))


func _fill_fallen(slot: Control, index: int) -> void:
	slot.name = "Offer_fallen_%d" % index
	if _sold.has("fallen%d" % index):
		slot.add_child(_sold_place())
		return
	var hero: CardInstance = _offers["fallen"][index]
	var tile := OfferTile.for_fallen(hero)
	tile.pressed.connect(_open_fallen.bind(index))
	slot.add_child(tile)
	if not RunState.can_buy_back(hero):
		tile.dim()
		slot.add_child(_price_plate(-1, "Roster full"))
		return
	slot.add_child(_price_plate(RunState.buy_back_price(hero)))


func _open_fallen(index: int) -> void:
	var hero: CardInstance = _offers["fallen"][index]
	_show_offer(OfferPopup.fallen_info(hero), _buy_back.bind(index), RunState.buy_back_price(hero))


func _buy_back(index: int) -> void:
	if _sold.has("fallen%d" % index) or _refuse(RunState.buy_back_price(_offers["fallen"][index])):
		return
	var message := RunState.buy_back(_offers["fallen"][index])
	if message == "":
		return
	_message = message
	Sfx.play("coin")
	_sold["fallen%d" % index] = true
	_build()


func _fill_relic(slot: Control, index: int) -> void:
	slot.name = "Offer_relics_%d" % index
	if _sold.has("relics%d" % index):
		slot.add_child(_sold_place())
		return
	var relic := _relics[index]
	var tile := OfferTile.for_relic(relic)
	tile.pressed.connect(_open_relic.bind(index))
	slot.add_child(tile)
	_mark_locked(tile)
	slot.add_child(_price_plate(RunState.relic_price(relic)))


## A little padlock on top of an offer that the lock keeps.
func _mark_locked(tile: OfferTile) -> void:
	if not RunState.shop_locked:
		return
	var back := OfferTile.plate(OfferTile.PLATE_FILL, UiKit.GOLD, 0)
	back.name = "LockMark"
	back.position = Vector2((OfferTile.SIDE - 22) / 2.0, -6)
	back.size = Vector2(22, 24)
	var mark := UiKit.lock_mark()
	mark.custom_minimum_size = mark.size
	mark.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.add_child(mark)
	tile.add_child(back)


## The result message on the counter, and below it Reroll, Lock and Leave.
func _build_counter() -> void:
	var message := UiKit.label(_message, 17, PlaceChoice.SHORT_COLOR if _refused else UiKit.BETTER)
	_refused = false
	message.name = "Message"
	message.position = Vector2(140, 623)
	message.size = Vector2(1000, 28)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 5)
	message.mouse_filter = Control.MOUSE_FILTER_PASS
	message.tooltip_text = _message
	_root.add_child(message)
	var reroll := _reroll_button()
	_root.add_child(reroll)
	reroll.position = Vector2(COUNTER_LEFT, 654)
	reroll.size = Vector2(196, 50)
	var lock := _lock_button()
	_root.add_child(lock)
	lock.position = Vector2(reroll.position.x + reroll.size.x + COUNTER_GAP, 654)
	lock.size = Vector2(130, 50)
	var leave := UiKit.primary_button(_leave_text(), _leave, 0)
	leave.name = "Leave"
	_root.add_child(leave)
	leave.size = Vector2(maxf(110.0, leave.get_combined_minimum_size().x + 16.0), 50)
	leave.position = Vector2(COUNTER_RIGHT - leave.size.x, 654)


func _leave_text() -> String:
	if not RunState.pending_next_act:
		return "Leave"
	return "Onward to %s" % ("Eternal" if RunState.act >= RunState.rules.worlds_per_run else RunState.rules.act_names[RunState.act])


## Hands the unsold offers over, so a locked shop can show them again.
func _leave() -> void:
	if _show_refusal(RunState.tutorial.leave_refusal(RunState)):
		return
	var unsold := {"relics": [] as Array[RelicData], "packs": [] as Array[StringName]}
	for key: String in ["heroes", "gear", "cards"]:
		var cards: Array[CardData] = []
		for i in _offers[key].size():
			if not _sold.has(key + str(i)):
				cards.append(_offers[key][i])
		unsold[key] = cards
	for i in _relics.size():
		if not _sold.has("relics%d" % i):
			unsold["relics"].append(_relics[i])
	for i in _packs.size():
		if not _sold.has("pack%d" % i):
			unsold["packs"].append(_packs[i])
	RunState.leave_shop(unsold)
	EventBus.go_to("map")


## Padlock and word, gold while the shop is locked.
func _lock_button() -> Button:
	var locked := RunState.shop_locked
	var button := UiKit.button("", _toggle_lock, 0)
	button.name = "Lock"
	button.tooltip_text = "Free: keep these offers for the shop after your next %s. Sold places fill up again." \
		% ("boss" if RunState.is_eternal() else "fight")
	if locked:
		var style := StyleBoxFlat.new()
		style.bg_color = LOCKED_FILL
		style.border_color = UiKit.GOLD
		style.set_border_width_all(3)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			button.add_theme_stylebox_override(state, style)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var mark := UiKit.lock_mark()
	mark.custom_minimum_size = mark.size
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var word := UiKit.label("Locked" if locked else "Lock", 20, UiKit.GOLD if locked else UiKit.INK)
	word.name = "Word"
	word.add_theme_font_override("font", UiKit.medium_font())
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	return button


func _toggle_lock() -> void:
	RunState.shop_locked = not RunState.shop_locked
	Sfx.play("card")
	_build()


## Round arrow, coin and price.
func _reroll_button() -> Button:
	var price := RunState.reroll_price()
	var short := RunState.gold < price
	var button := UiKit.button("", _reroll, 0)
	button.name = "Reroll"
	button.disabled = short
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
	arrows.texture = load(OfferTile.DIR + "reroll.png")
	arrows.custom_minimum_size = Vector2(36, 36)
	arrows.modulate.a = 0.5 if short else 1.0
	row.add_child(arrows)
	var word := UiKit.label("Reroll", 20, UiKit.DISABLED_TEXT if short else UiKit.INK)
	word.add_theme_font_override("font", UiKit.medium_font())
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	var cost := UiKit.stat("coin", str(price), 20, PlaceChoice.SHORT_COLOR if short else UiKit.COIN_COLOR)
	cost.name = "Price"
	row.add_child(cost)
	return button


## New heroes, skills, items, cards and relics; the packs and the service stay.
func _reroll() -> void:
	if _refuse(RunState.reroll_price()) or not RunState.reroll_shop():
		return
	var shown: Array[CardData] = []
	for key: String in _offers:
		if key != "fallen": # Not cards; they stay for sale.
			shown.append_array(_offers[key])
	_offers = RunState.shop_offers(shown)
	_roll_origins()
	_relics = RunState.shop_relics(_relics)
	for key: String in _sold.keys():
		if not key.begins_with("pack"):
			_sold.erase(key)
	_message = ""
	Sfx.play("card")
	_build()
	_flip_in()


## The new offers flip in quickly one after another; they can be clicked right away.
func _flip_in() -> void:
	var slots := _root.find_children("Offer_*", "Control", true, false)
	for i in slots.size():
		var slot: Control = slots[i]
		slot.modulate.a = 0.0
		var tween := slot.create_tween()
		tween.tween_interval(0.03 * i)
		tween.tween_property(slot, "scale", Vector2.ONE, 0.2).from(Vector2(0.1, 1.0)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(slot, "modulate:a", 1.0, 0.1)


## The close-up of an offer; `on_buy` runs when Buy is pressed.
func _show_offer(info: Dictionary, on_buy: Callable, price: int, thing: Resource = null) -> void:
	if is_instance_valid(_popup) and not _popup.is_queued_for_deletion():
		return
	var reason := RunState.tutorial.buy_refusal(RunState, price, thing)
	if reason != "":
		info["refused"] = reason
	Sfx.play("card")
	_popup = OfferPopup.new().setup(info)
	_popup.bought.connect(on_buy)
	add_child(_popup)


func _open_card(key: String, index: int) -> void:
	var card: CardData = _offers[key][index]
	var origin: CardInstance.Origin = _origins[index] if key == "heroes" else CardInstance.Origin.NONE
	var info := OfferPopup.card_info(card, RunState.level_after_acquire(card), origin)
	if _roster_full(card):
		info["refused"] = "%d totems is the most" % RunState.rules.max_totems if card.is_totem() \
				else "Roster full (%d heroes)" % RunState.roster_limit()
	_show_offer(info, _buy.bind(key, index), card.get_shop_price(), card)


## A new hero or totem you have no place for.
func _roster_full(card: CardData) -> bool:
	if card.kind != CardData.Kind.HERO or RunState.find_instance(card) != null:
		return false
	if card.is_totem():
		return RunState.totems().size() >= RunState.rules.max_totems
	return RunState.heroes().size() >= RunState.roster_limit()


func _open_relic(index: int) -> void:
	var relic := _relics[index]
	_show_offer(OfferPopup.relic_info(relic), _buy_relic.bind(index), RunState.relic_price(relic), relic)


## Coin and number under a tile, red when you can't pay it; `word` replaces them when
## price < 0.
func _price_plate(price: int, word: String = "") -> PanelContainer:
	var plate := OfferTile.plate(OfferTile.PLATE_FILL, UiKit.TRIM, 10)
	plate.name = "Price"
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(row)
	if price >= 0:
		row.add_child(UiKit.icon("coin", 16))
	var color := UiKit.MUTED if price < 0 else (PlaceChoice.SHORT_COLOR if RunState.gold < price else UiKit.INK)
	var value := UiKit.heading(str(price) if price >= 0 else word, 19, color)
	value.name = "Value"
	row.add_child(value)
	# Only in the tree the theme's font gives the real size.
	plate.ready.connect(func() -> void:
		var wide := plate.get_combined_minimum_size().x
		plate.size = Vector2(wide, 30)
		plate.position = Vector2(roundf((OfferTile.SIDE - wide) / 2.0), OfferTile.SIDE + 2))
	return plate


## The empty place of something that was bought, with a small plate.
func _sold_place() -> PanelContainer:
	var plate := OfferTile.plate(OfferTile.PLATE_FILL, WOOD_TRIM, 16)
	plate.name = "Sold"
	var label := UiKit.heading("Sold", 19, UiKit.MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_child(label)
	plate.position = Vector2(26, OfferTile.SIDE - 34)
	plate.size = Vector2(80, 30)
	return plate


func _buy(key: String, index: int) -> void:
	var card: CardData = _offers[key][index]
	if _sold.has(key + str(index)) or not RunState.can_acquire(card) or _refuse(card.get_shop_price(), card):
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
	var relic := _relics[index]
	if _refuse(RunState.relic_price(relic), relic):
		return
	if RunState.spend_gold(RunState.relic_price(relic)):
		RunState.add_relic(relic)
		Sfx.play("coin")
		Sfx.play("relic")
		_message = "+ %s" % relic.display_name
		_sold["relics%d" % index] = true
		_build()


## One line under the header: what was unlocked, in Eternal also by buying here.
func _build_news() -> void:
	if not RunState.is_eternal():
		return
	for card in UnlockNews.take_deeds():
		if not _news.has(card):
			_news.append(card)
	if _news.is_empty():
		return
	var line := UnlockNews.line(_news)
	line.add_theme_color_override("font_outline_color", Color.BLACK)
	line.add_theme_constant_override("outline_size", 5)
	line.position = Vector2(20, 104)
	line.size = Vector2(670, 30)
	line.clip_text = true
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	line.tooltip_text = ", ".join(_news.map(func(c: CardData) -> String: return c.display_name))
	_root.add_child(line)
