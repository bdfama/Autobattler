extends Control
## Buy heroes, skills, items and cards (duplicates level them up), buy a relic or one of two
## surprise packs, use the one service of this shop or reroll the offers.
## It comes after every fight, once the rewards are handed out (rewards_screen.gd).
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
## The boss corner: top right, between the header and the shelves.
const BOSS_AT := Vector2(704, 54)
const BOSS_SIZE := Vector2(560, 78)
## Eternal: what was switched off for good, at the right under the header (no boss corner then).
const OFF_AT := Vector2(704, 56)

var _offers: Dictionary = {}
## Origin of each offered hero; stays shown after it is sold.
var _origins: Array[CardInstance.Origin] = []
var _relics: Array[RelicData] = []
## "heroes0", "relics1" and so on.
var _sold: Dictionary = {}
var _removed_here: bool = false
var _upgraded_here: bool = false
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
	_build_boss()
	_build_curse()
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
				_fill_pack(slot, i)
			"services":
				_fill_service(slot)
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


func _fill_pack(slot: Control, index: int) -> void:
	if index >= _packs.size():
		slot.name = "NoPack"
		return
	slot.name = "Pack_%d" % index # Not "Offer_": a reroll leaves it.
	if _sold.has("pack%d" % index):
		slot.add_child(_sold_place())
		return
	var kind := _packs[index]
	var tile := _pack_tile(kind)
	tile.tooltip_text = "%s: %s" % [_pack_title(kind), RunState.pack_state.tip(kind, RunState.rules)]
	tile.pressed.connect(_open_pack_offer.bind(index))
	slot.add_child(tile)
	_mark_locked(tile)
	slot.add_child(_price_plate(PackRules.price(kind, RunState.rules)))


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


## The one service of this shop: Remove or Upgrade once (a click opens the deck at once), or
## Heal as often as you pay. A reroll leaves it.
func _fill_service(slot: Control) -> void:
	if _service == &"":
		slot.name = "NoService"
		return
	slot.name = "Service"
	if _service == &"heal":
		_fill_heal(slot)
		return
	if _service == &"retrain":
		_fill_retrain(slot)
		return
	var rules := RunState.rules
	var removing := _service == &"remove"
	var price := rules.remove_price if removing else RunState.cheapest_upgrade()
	var used := _removed_here if removing else _upgraded_here
	var nothing := RunState.deck.size() <= 1 if removing else RunState.upgradable_spells().is_empty()
	var tile := OfferTile.new().setup(load(OfferTile.DIR + ("remove.png" if removing else "upgrade.png")), false)
	tile.name = "Remove" if removing else "Upgrade"
	tile.tooltip_text = ("Remove a card, hero or skill from your deck" if removing \
		else "Upgrade a spell: all its copies gain a level. The price goes up with its level: %s" % ", ".join(rules.upgrade_spell_prices)) + " (once per shop)"
	if used:
		tile.tooltip_text += "\nAlready used in this shop."
	elif nothing:
		tile.tooltip_text += "\nNothing to %s." % ("remove" if removing else "upgrade")
	tile.disabled = used or nothing or RunState.gold < price
	if used or nothing:
		tile.dim()
	tile.pressed.connect(_remove if removing else _upgrade)
	slot.add_child(tile)
	slot.add_child(_price_plate(-1, "Used") if used else _price_plate(price))


## Once per shop: swaps a SKILL or PASSIVE of a hero (RetrainPicker).
func _fill_retrain(slot: Control) -> void:
	var tile := OfferTile.new().setup(load(OfferTile.DIR + "upgrade.png"), false)
	tile.name = "Retrain"
	var refusal := Retrain.refusal(RunState)
	tile.tooltip_text = "Retrain: swap a SKILL or PASSIVE of a hero for 1 of 3 others (once per shop)"
	if refusal != "":
		tile.tooltip_text += "\n" + refusal
		tile.disabled = true
		if RunState.retrained or Retrain.heroes(RunState).is_empty():
			tile.dim()
	tile.pressed.connect(_retrain)
	slot.add_child(tile)
	_add_service_word(tile, "Retrain")
	slot.add_child(_price_plate(-1, "Used") if RunState.retrained else _price_plate(RunState.rules.retrain_price))


func _retrain() -> void:
	if _refuse(RunState.rules.retrain_price):
		return
	var picker := RetrainPicker.new()
	picker.done.connect(func(message: String) -> void:
		_message = message
		Sfx.play("coin")
		_build())
	add_child(picker)


## Heals you and all heroes for gold; off when nobody is hurt or gold is short.
func _fill_heal(slot: Control) -> void:
	var rules := RunState.rules
	var tile := OfferTile.new().setup(load("res://art/ui/icon_heal.png"), false)
	tile.name = "Heal"
	var hurt := RunState.needs_healing()
	tile.tooltip_text = "Heal: you and all your heroes get back %d%% of their HP" % rules.heal_percent
	if not hurt:
		tile.tooltip_text += "\nNobody is hurt."
		tile.dim()
	elif RunState.gold < rules.heal_price:
		tile.tooltip_text += "\nNot enough gold."
	tile.disabled = not hurt or RunState.gold < rules.heal_price
	tile.pressed.connect(_heal)
	slot.add_child(tile)
	_add_service_word(tile, "Heal %d%%" % rules.heal_percent)
	slot.add_child(_price_plate(rules.heal_price))


## The name of a service over the foot of its tile.
func _add_service_word(tile: Control, text: String) -> void:
	var word := UiKit.heading(text, 15, UiKit.INK)
	word.name = "Word"
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.position = Vector2(0, OfferTile.SIDE - 30)
	word.size = Vector2(OfferTile.SIDE, 22)
	word.add_theme_color_override("font_outline_color", Color.BLACK)
	word.add_theme_constant_override("outline_size", 4)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(word)


func _heal() -> void:
	if _refuse(RunState.rules.heal_price):
		return
	var before := RunState.hp
	if not RunState.buy_heal():
		return
	Sfx.play("coin")
	_message = "Healed: your HP %d > %d" % [before, RunState.hp] if RunState.hp != before else "Your heroes are healed."
	_build()


## The result message on the counter, and below it Reroll, Lock, the curses and Leave.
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
	if RunState.afflictions.is_empty():
		return
	var curses := HBoxContainer.new()
	curses.name = "Curses"
	curses.position = Vector2(lock.position.x + lock.size.x + COUNTER_GAP, 657)
	curses.size = Vector2(leave.position.x - COUNTER_GAP - curses.position.x, 44)
	curses.alignment = BoxContainer.ALIGNMENT_CENTER
	curses.add_theme_constant_override("separation", 8)
	curses.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(curses)
	for i in RunState.afflictions.size():
		curses.add_child(_cleanse_button(i))


func _cleanse_button(index: int) -> Button:
	var affliction := RunState.afflictions[index]
	var price := RunState.rules.cleanse_price
	var short := RunState.gold < price
	var button := UiKit.button("", _cleanse.bind(affliction), 0)
	button.name = "Cleanse_%d" % index
	button.disabled = short
	button.tooltip_text = "Cleanse %s\n%s" % [affliction.display_name, affliction.build_description()]
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	row.add_child(UiKit.icon("curse", 16))
	# Three side by side only have room for the name; the tooltip says what it does.
	var text := affliction.display_name if RunState.afflictions.size() > 2 else "Cleanse %s" % affliction.display_name
	var word := UiKit.label(text, 15, UiKit.DISABLED_TEXT if short else UiKit.INK)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	row.add_child(UiKit.icon("coin", 16))
	var cost := UiKit.label(str(price), 15, PlaceChoice.SHORT_COLOR if short else UiKit.COIN_COLOR)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(cost)
	# Buttons don't grow with their children.
	var fit := func() -> void: button.custom_minimum_size.x = row.get_combined_minimum_size().x + (18 if RunState.afflictions.size() > 2 else 24)
	row.minimum_size_changed.connect(fit)
	fit.call()
	return button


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


func _pack_picture(kind: StringName) -> Texture2D:
	return load(OfferTile.DIR + PackRules.picture(kind))


func _pack_title(kind: StringName) -> String:
	return RunState.pack_state.title(kind)


## A pack on sale. Those that borrow the spell pack's picture get a tint and a word on it
## (dummy until they have art); the Legendary one is gold all over.
func _pack_tile(kind: StringName) -> OfferTile:
	var legendary := kind == PackRules.LEGENDARY
	var tile := OfferTile.new().setup(_pack_picture(kind), false, CardData.Rarity.LEGENDARY if legendary else -1)
	var color := UiKit.GOLD
	var word := "Legendary"
	match kind:
		&"element":
			color = UiKit.element_color(RunState.pack_state.element).lightened(0.25)
			word = CardData.element_name(RunState.pack_state.element)
		&"combo":
			color = Color("e58cff")
			word = "Combo"
		&"gear":
			color = Color("9fe08a")
			word = "Gear"
		_:
			if not legendary:
				return tile
	(tile.get_node("Picture") as TextureRect).self_modulate = color
	var badge := OfferTile.plate(OfferTile.PLATE_FILL, color, 6)
	badge.name = "PackBadge"
	badge.add_child(UiKit.heading(word, 15, color))
	# Only in the tree the theme's font gives the real size.
	badge.ready.connect(func() -> void:
		badge.size = badge.get_combined_minimum_size()
		badge.position = Vector2(roundf((OfferTile.SIDE - badge.size.x) / 2.0), OfferTile.SIDE - badge.size.y - 4))
	tile.add_child(badge)
	return tile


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


func _open_pack_offer(index: int) -> void:
	var kind := _packs[index]
	var tip := RunState.pack_state.tip(kind, RunState.rules)
	_show_offer({
		"title": _pack_title(kind), "kind": "Surprise pack", "picture": _pack_picture(kind),
		"zoom": Vector2(256, 256), "element": RunState.pack_state.element if kind == &"element" else CardData.Element.NEUTRAL,
		"rarity": CardData.Rarity.LEGENDARY if kind == PackRules.LEGENDARY else -1, "level": 0,
		"origin": CardInstance.Origin.NONE, "price": PackRules.price(kind, RunState.rules), "maxed": false,
		"strip": [["", "1 of %d" % RunState.rules.pack_options, "You keep one"]],
		"blocks": [["", tip.left(1).to_upper() + tip.substr(1) + ".", false]],
	}, _buy_pack.bind(index), PackRules.price(kind, RunState.rules))


func _buy_pack(index: int) -> void:
	if index >= _packs.size() or _sold.has("pack%d" % index) or _refuse(PackRules.price(_packs[index], RunState.rules)):
		return
	var kind := _packs[index]
	if kind == &"recipes":
		_buy_recipe_pack(index)
		return
	var cards := RunState.open_pack(kind)
	if cards.is_empty():
		return
	_sold["pack%d" % index] = true
	Sfx.play("coin")
	Sfx.play("relic")
	_build()
	var picker := PackPicker.new().setup(kind, cards)
	picker.finished.connect(func(message: String) -> void:
		_message = message
		_build()
		LevelUpPicker.open_if_pending(self, _build))
	add_child(picker)


func _buy_recipe_pack(index: int) -> void:
	var pages := RunState.open_recipe_pack()
	if pages.is_empty():
		return
	_sold["pack%d" % index] = true
	Sfx.play("coin")
	Sfx.play("relic")
	_build()
	var picker := RecipePagePicker.new().setup(_pack_title(&"recipes"), pages,
		func(index: int) -> bool:
			RunState.apply_recipe_page(pages[index])
			return true)
	picker.finished.connect(func(message: String) -> void:
		_message = message
		_build())
	add_child(picker)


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


func _upgrade() -> void:
	if _refuse(RunState.cheapest_upgrade()):
		return
	var picker := DeckPicker.new()
	picker.price_of = func(card: CardInstance) -> int: return RunState.upgrade_price(card.data)
	picker.setup(DeckPicker.Mode.UPGRADE, "Upgrade which spell?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if _refuse(RunState.upgrade_price(card.data)):
			return
		if RunState.spend_gold(RunState.upgrade_price(card.data)):
			_message = RunState.upgrade_spell(card.data)
			Sfx.play("coin")
			_upgraded_here = true
		_build()
		LevelUpPicker.open_if_pending(self, _build))
	add_child(picker)


func _remove() -> void:
	if _refuse(RunState.rules.remove_price):
		return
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
	if _refuse(RunState.rules.cleanse_price):
		return
	if RunState.spend_gold(RunState.rules.cleanse_price):
		RunState.cleanse_affliction(affliction)
		Sfx.play("coin")
		_message = "%s cleansed." % affliction.display_name
		_build()


# ---------------------------------------------------------------- the boss ahead

## Who waits at the end of this world and what it forbids, with what you can do about it.
func _build_boss() -> void:
	if not RunState.can_swap_boss():
		return
	var encounter := RunState.boss_encounter()
	var corner := OfferTile.plate(Color(ThreatPanel.BAN_FILL, 0.94), ThreatPanel.BAN_TRIM, 8)
	corner.name = "BossCorner"
	corner.position = BOSS_AT
	corner.size = BOSS_SIZE
	_root.add_child(corner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(row)
	row.add_child(_boss_picture(encounter))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var who := UiKit.heading(encounter.display_name, 18, UiKit.INK)
	who.name = "BossName"
	words.add_child(who)
	UiKit.fit_label(who, 250.0, 15)
	for i in RunState.bans.size():
		words.add_child(_ban_line(i))
	var buttons := VBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 4)
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(buttons)
	var price := RunState.boss_swap_price()
	var swap := _boss_button("Swap boss", "Free" if price == 0 else str(price), price > 0,
			RunState.gold >= price, _swap_boss)
	swap.name = "SwapBoss"
	swap.tooltip_text = "Another boss with other bans for this world."
	buttons.add_child(swap)
	var bought := RunState.has_ban_breaker
	var cost := RunState.rules.ban_breaker_price
	var breaker := _boss_button("Ban Breaker", "Ready" if bought else str(cost), not bought,
			not bought and RunState.gold >= cost, _buy_breaker)
	breaker.name = "BanBreaker"
	breaker.tooltip_text = "The bans do nothing in the first %d turns of this boss fight." % RunState.rules.ban_breaker_turns
	buttons.add_child(breaker)


func _boss_picture(encounter: EncounterData) -> TextureRect:
	var art: Texture2D = encounter.enemies[0].unit.art
	var rect := TextureRect.new()
	rect.name = "BossPicture"
	if art != null:
		var facing := art.resource_path.get_base_dir() + "/south-west.png"
		if ResourceLoader.exists(facing):
			art = load(facing)
		var crop := AtlasTexture.new()
		crop.atlas = art
		crop.region = art.get_image().get_used_rect()
		rect.texture = crop
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(62, 62)
	rect.tooltip_text = "%s waits at the end of this world." % encounter.display_name
	return rect


## The forbidden sign and the ban's title; the tooltip says the rest.
func _ban_line(index: int) -> HBoxContainer:
	var entry := RunState.bans[index]
	var data := ThreatPanel.ban_data(entry)
	var line := HBoxContainer.new()
	line.name = "Ban_%d" % index
	line.add_theme_constant_override("separation", 6)
	line.tooltip_text = data.describe(entry["element"])
	line.mouse_filter = Control.MOUSE_FILTER_STOP
	line.add_child(ThreatPanel.forbidden_sign(14))
	var title := UiKit.label(data.title(entry["element"]), 15, ThreatPanel.BAN_INK)
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(title)
	return line


## Words on the left, coin and price (or a word) on the right.
func _boss_button(text: String, value: String, coin: bool, can: bool, on_pressed: Callable) -> Button:
	var button := UiKit.button("", on_pressed, 190)
	button.custom_minimum_size = Vector2(190, 30)
	button.disabled = not can
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var word := UiKit.label(text, 15, UiKit.INK if can else UiKit.DISABLED_TEXT)
	word.add_theme_font_override("font", UiKit.medium_font())
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(word)
	if coin:
		row.add_child(UiKit.icon("coin", 16))
	var color := UiKit.COIN_COLOR if can else PlaceChoice.SHORT_COLOR
	if not coin:
		color = UiKit.BETTER
	var amount := UiKit.label(value, 15, color)
	amount.name = "Value"
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(amount)
	return button


func _swap_boss() -> void:
	if _refuse(RunState.boss_swap_price()) or not RunState.swap_boss():
		return
	_message = "%s waits for you now." % RunState.boss_encounter().display_name
	Sfx.play("coin")
	_build()


func _buy_breaker() -> void:
	if _refuse(RunState.rules.ban_breaker_price) or not RunState.buy_ban_breaker():
		return
	_message = "Ban Breaker ready for the boss."
	Sfx.play("coin")
	_build()


# ---------------------------------------------------------------- the Epic's curse

## Under the header, on a dark plate so it reads on the painted stall.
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


func _build_curse() -> void:
	if RunState.last_curse_text == "" or RunState.current_node < 0 or not RunState.map[RunState.current_node].is_battle():
		return
	var back := OfferTile.plate(Color(OfferTile.PLATE_FILL, 0.85), WOOD_TRIM, 14)
	back.name = "CursePlate"
	var curse := UiKit.stat("curse", RunState.last_curse_text.trim_prefix("The Epic cursed you: ").trim_prefix("The Epic cursed your deck: "),
			18, UiKit.CURSE_TEXT, "The Epic cursed you. Cleanse it here.")
	curse.name = "Curse"
	back.add_child(curse)
	back.position = Vector2(16, 62)
	_root.add_child(back)
