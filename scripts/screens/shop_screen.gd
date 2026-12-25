extends Control
## Buy heroes, skills, items and cards (duplicates level them up), buy a relic or a surprise
## pack, use a service or reroll the offers.
## It comes after every fight; a free lock keeps the unsold offers for the next one.
## What the fight gave away stands in the "Free" row on the counter, with the hero and spell
## picks that wait; a click opens the choice over the shop, nothing opens by itself.
## A painted stall: every offer is a picture on a shelf with its price below; a click opens
## the close-up (OfferPopup) with Buy. Remove and Upgrade open the deck picker at once.

## Section key, sign, center x, top of the sign.
const SECTIONS := [
	["heroes", "Heroes", 320.0, 138.0], ["gear", "Hero skills & items", 640.0, 138.0], ["cards", "Deck cards", 960.0, 138.0],
	["relics", "Relics", 320.0, 350.0], ["pack", "Pack", 640.0, 350.0], ["services", "Services", 960.0, 350.0],
]
## Distance between the centers of two tiles on a shelf.
const SPACING := 152.0
## From the top of the sign to the tiles, and the height of a place (tile and price).
const SIGN_STEP := 36.0
const SLOT_HEIGHT := 164.0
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
var _popup: OfferPopup
## The free offers still to take (RunState.open_shop()["free"]).
var _free: Array[Dictionary] = []
## Card picks of the fight, for "Choose 1 more".
var _card_picks: int = 1
## What the boss chest held, for ChestView.
var _chest_contents: Dictionary = {}
## Leave was pressed once with something free waiting.
var _warned: bool = false
var _choice: FreeChoice


func _ready() -> void:
	PlaceChoice.add_place(self, "shop")
	_offers = RunState.open_shop()
	_relics = _offers["relics"]
	_pack = _offers["pack"]
	_offers.erase("relics") # Only the card sections stay in _offers.
	_offers.erase("pack")
	_free.assign(_offers["free"])
	_offers.erase("free")
	_note_free()
	_roll_origins()
	_build()


func _roll_origins() -> void:
	_origins.clear()
	for card: CardData in _offers["heroes"]:
		_origins.append(RunState.offered_origin(card))


func _note_free() -> void:
	_chest_contents = {"relics": 0, "cards": 0, "picks": 0, "sure_relics": 0, "extra": ""}
	for offer in _free:
		var count: int = (offer["options"] as Array).size()
		match offer["kind"]:
			&"relic":
				_chest_contents["relics"] = count
				var sure: int = (offer["options"] as Array).filter(func(r: RelicData) -> bool:
					return UiKit.RARITY_GRADE[r.rarity] >= UiKit.RARITY_GRADE[CardData.Rarity.RARE]).size()
				_chest_contents["sure_relics"] = mini(sure, int(RunState.boss_chest.get("sure_relics", 0)))
			&"card":
				_card_picks = offer["picks"]
				_chest_contents["cards"] = count
				_chest_contents["picks"] = offer["picks"]
			&"tile":
				_chest_contents["extra"] = "A buff tile to choose"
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
			&"tile":
				gone = RunState.tile_offer.is_empty()
			&"totem":
				gone = RunState.totem_offer.is_empty()
			&"recipe":
				gone = RunState.recipe_offer.is_empty()
			&"charm":
				gone = RunState.charm_offer.is_empty()
		if gone or options.is_empty():
			_free.remove_at(i)


func _build() -> void:
	_sync_free()
	if _free.is_empty() and RunState.pending_picks.is_empty():
		_warned = false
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
	_build_after_fight()
	_build_free()
	_build_counter()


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
			count = 3
		"pack":
			count = 1
		"heroes": # The fallen stand first.
			count = _offers["fallen"].size() + _offers["heroes"].size()
		_:
			count = _offers[key].size()
	if key == "gear" and not (_offers[key] as Array).any(func(c: CardData) -> bool: return c.kind == CardData.Kind.ITEM):
		title = "Hero skills"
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
				_fill_pack(slot)
			"services":
				_fill_service(slot, i)
			"heroes":
				var dead: int = _offers["fallen"].size()
				if i < dead:
					_fill_fallen(slot, i)
				else:
					_fill_card(slot, key, i - dead)
			_:
				_fill_card(slot, key, i)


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


## A hero of yours that died, to buy back as it was.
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
	_show_offer(OfferPopup.fallen_info(_offers["fallen"][index]), _buy_back.bind(index))


func _buy_back(index: int) -> void:
	if _sold.has("fallen%d" % index):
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
	slot.add_child(_price_plate(RunState.rules.relic_price))


func _fill_pack(slot: Control) -> void:
	slot.name = "Pack"
	if _pack_sold:
		slot.add_child(_sold_place())
		return
	if _pack == &"":
		slot.name = "NoPack"
		return
	var tile := OfferTile.new().setup(_pack_picture(), false)
	tile.tooltip_text = "%s: %s" % [PackPicker.TITLES[_pack], _pack_tip()]
	tile.pressed.connect(_open_pack_offer)
	slot.add_child(tile)
	_mark_locked(tile)
	slot.add_child(_price_plate(RunState.rules.pack_price))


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


## Remove and Upgrade, each once per shop; a click opens the deck at once. Heal as often as you pay.
func _fill_service(slot: Control, index: int) -> void:
	var rules := RunState.rules
	if index == 2:
		_fill_heal(slot)
		return
	var removing := index == 0
	slot.name = "Service_%d" % index # Not "Offer_": a reroll leaves it.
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


## Heals you and all heroes for gold; off when nobody is hurt or gold is short.
func _fill_heal(slot: Control) -> void:
	var rules := RunState.rules
	slot.name = "Service_2"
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
	var word := UiKit.heading("Heal %d%%" % rules.heal_percent, 15, UiKit.INK)
	word.name = "Word"
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.position = Vector2(0, OfferTile.SIDE - 30)
	word.size = Vector2(OfferTile.SIDE, 22)
	word.add_theme_color_override("font_outline_color", Color.BLACK)
	word.add_theme_constant_override("outline_size", 4)
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(word)
	slot.add_child(_price_plate(rules.heal_price))


func _heal() -> void:
	var before := RunState.hp
	if not RunState.buy_heal():
		return
	Sfx.play("coin")
	_message = "Healed: your HP %d > %d" % [before, RunState.hp] if RunState.hp != before else "Your heroes are healed."
	_build()


## The result message on the counter, and below it Reroll, Lock, the curses and Leave.
func _build_counter() -> void:
	var message := UiKit.label(_message, 17, UiKit.BETTER)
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
	var leave := UiKit.primary_button("Leave anyway" if _warned else _leave_text(), _leave, 0)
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


## With something free waiting the first press only says so.
func _leave() -> void:
	if not _warned and (not _free.is_empty() or not RunState.pending_picks.is_empty()):
		_warned = true
		var words: PackedStringArray = []
		if not _free.is_empty():
			words.append("Free offers left. Leave again to skip them.")
			if not RunState.pending_picks.is_empty():
				words.append("Your %s pick waits on the map." % _pick_word().to_lower())
		else:
			words.append("A free %s pick is left. Leave again to choose on the map." % _pick_word().to_lower())
		_message = " ".join(words)
		Sfx.play("card")
		_build()
		return
	_go()


## "Hero", "Spell" or "Skill": what the first waiting pick is.
func _pick_word() -> String:
	return _group_of(RunState.pending_picks[0])


static func _group_of(pick: Dictionary) -> String:
	return {&"deck_spell": "Spell", &"deck_skill": "Skill"}.get(pick["kind"], "Hero")


## Hands the unsold offers over, so a locked shop can show them again.
func _go() -> void:
	var unsold := {"relics": [] as Array[RelicData], "pack": &"" if _pack_sold else _pack}
	for key: String in ["heroes", "gear", "cards"]:
		var cards: Array[CardData] = []
		for i in _offers[key].size():
			if not _sold.has(key + str(i)):
				cards.append(_offers[key][i])
		unsold[key] = cards
	for i in _relics.size():
		if not _sold.has("relics%d" % i):
			unsold["relics"].append(_relics[i])
	RunState.leave_shop(unsold)
	EventBus.go_to("map")


## Padlock and word, gold while the shop is locked.
func _lock_button() -> Button:
	var locked := RunState.shop_locked
	var button := UiKit.button("", _toggle_lock, 0)
	button.name = "Lock"
	button.tooltip_text = "Free: keep these offers for the shop after your next fight. Sold places fill up again."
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


## New heroes, skills, items, cards and relics; the pack and the used services stay.
func _reroll() -> void:
	if not RunState.reroll_shop():
		return
	var shown: Array[CardData] = []
	for key: String in _offers:
		if key != "fallen": # Not cards; they stay for sale.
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
	var slots := _root.find_children("Offer_*", "Control", true, false)
	for i in slots.size():
		var slot: Control = slots[i]
		slot.modulate.a = 0.0
		var tween := slot.create_tween()
		tween.tween_interval(0.03 * i)
		tween.tween_property(slot, "scale", Vector2.ONE, 0.2).from(Vector2(0.1, 1.0)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(slot, "modulate:a", 1.0, 0.1)


func _pack_picture() -> Texture2D:
	return load(OfferTile.DIR + {&"heroes": "pack_heroes.png", &"cards": "pack_spells.png", &"charms": "pack_charms.png",
			&"recipes": "pack_charms.png"}[_pack])


func _pack_tip() -> String:
	return "open it and take 1 of %d %s" % [RunState.rules.pack_options, {&"heroes": "heroes", &"cards": "spells", &"charms": "charms",
			&"recipes": "recipe pages"}[_pack]]


## The close-up of an offer; `on_buy` runs when Buy is pressed.
func _show_offer(info: Dictionary, on_buy: Callable) -> void:
	if is_instance_valid(_popup) and not _popup.is_queued_for_deletion():
		return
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
	_show_offer(info, _buy.bind(key, index))


## A new hero or totem you have no place for.
func _roster_full(card: CardData) -> bool:
	if card.kind != CardData.Kind.HERO or RunState.find_instance(card) != null:
		return false
	if card.is_totem():
		return RunState.totems().size() >= RunState.rules.max_totems
	return RunState.heroes().size() >= RunState.roster_limit()


func _open_relic(index: int) -> void:
	_show_offer(OfferPopup.relic_info(_relics[index]), _buy_relic.bind(index))


func _open_pack_offer() -> void:
	var tip := _pack_tip()
	_show_offer({
		"title": PackPicker.TITLES[_pack], "kind": "Surprise pack", "picture": _pack_picture(),
		"zoom": Vector2(256, 256), "element": CardData.Element.NEUTRAL, "rarity": -1, "level": 0,
		"origin": CardInstance.Origin.NONE, "price": RunState.rules.pack_price, "maxed": false,
		"strip": [["", "1 of %d" % RunState.rules.pack_options, "You keep one"]],
		"blocks": [["", tip.left(1).to_upper() + tip.substr(1) + ".", false]],
	}, _buy_pack)


func _buy_pack() -> void:
	if _pack_sold or _pack == &"":
		return
	if _pack == &"charms":
		_buy_charm_pack()
		return
	if _pack == &"recipes":
		_buy_recipe_pack()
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
	var free_charms := RunState.charm_offer.duplicate() # Skipping the pack would drop them too.
	var picker := CharmPicker.new().setup(PackPicker.TITLES[&"charms"], charms,
		func(index: int, replace: int) -> bool: return RunState.add_charm(charms[index], replace))
	picker.finished.connect(func(message: String) -> void:
		_message = message
		RunState.charm_offer.assign(free_charms)
		_build())
	add_child(picker)


func _buy_recipe_pack() -> void:
	var pages := RunState.open_recipe_pack()
	if pages.is_empty():
		return
	_pack_sold = true
	Sfx.play("coin")
	Sfx.play("relic")
	_build()
	var picker := RecipePagePicker.new().setup(PackPicker.TITLES[&"recipes"], pages,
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
	var picker := DeckPicker.new()
	picker.price_of = func(card: CardInstance) -> int: return RunState.upgrade_price(card.data)
	picker.setup(DeckPicker.Mode.UPGRADE, "Upgrade which spell?")
	picker.picked.connect(func(card: CardInstance) -> void:
		if RunState.spend_gold(RunState.upgrade_price(card.data)):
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
	if not RunState.swap_boss():
		return
	_message = "%s waits for you now." % RunState.boss_encounter().display_name
	Sfx.play("coin")
	_build()


func _buy_breaker() -> void:
	if not RunState.buy_ban_breaker():
		return
	_message = "Ban Breaker ready for the boss."
	Sfx.play("coin")
	_build()


# ---------------------------------------------------------------- after the fight

## Under the header: the fight's class (a boss: the chest, click to open it), the world that is
## cleared, what it unlocked, the Epic's curse and who grew closer.
func _build_after_fight() -> void:
	if RunState.current_node < 0 or not RunState.map[RunState.current_node].is_battle():
		return
	var line := HFlowContainer.new()
	line.name = "AfterFight"
	line.position = Vector2(16, 62)
	# The boss corner takes the right side while the boss is ahead.
	line.size = Vector2(BOSS_AT.x - 40.0 if RunState.can_swap_boss() else 1248.0, 68)
	line.alignment = FlowContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("h_separation", 28)
	line.add_theme_constant_override("v_separation", 2)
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
	if boss and not RunState.world_unlocks.is_empty():
		var names := PackedStringArray(RunState.world_unlocks.slice(0, 3).map(func(c: CardData) -> String: return c.display_name))
		var more := RunState.world_unlocks.size() - names.size()
		var unlocks := _line_label("Unlocked for your deck: %s%s" % [", ".join(names), " and %d more" % more if more > 0 else ""],
				UiKit.COIN_COLOR)
		unlocks.name = "Unlocks"
		line.add_child(unlocks)
	if RunState.last_curse_text != "":
		var curse := UiKit.stat("curse", RunState.last_curse_text.trim_prefix("The Epic cursed you: ").trim_prefix("The Epic cursed your deck: "),
				18, UiKit.CURSE_TEXT, "The Epic cursed you. Cleanse it here.")
		curse.name = "Curse"
		line.add_child(curse)
	if RunState.rules.hearts_enabled and not RunState.last_bond_gains.is_empty():
		line.add_child(_bond_gains())
	if line.get_child_count() == 0:
		line.free()
		return
	# A dark plate behind it, so it reads on the painted stall.
	var back := OfferTile.plate(Color(OfferTile.PLATE_FILL, 0.85), WOOD_TRIM, 14)
	back.name = "AfterFightPlate"
	_root.add_child(back)
	_root.add_child(line)
	line.sort_children.connect(func() -> void:
		var area := Rect2()
		for child: Control in line.get_children():
			var rect := Rect2(line.position + child.position, child.size)
			area = rect if area.size == Vector2.ZERO else area.merge(rect)
		back.position = area.position - Vector2(14, 3)
		back.size = area.size + Vector2(28, 6))


func _line_label(text: String, color: Color) -> Label:
	var label := UiKit.label(text, 18, color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = 30
	return label


func _chest_button() -> Button:
	var grade: int = RunState.boss_chest["grade"]
	var gold := int(RunState.boss_chest.get("gold", 0))
	var button := UiKit.button("%s class chest%s" % [ChestRating.letter(grade as ChestRating.Grade),
			"  +%d gold" % gold if gold > 0 else ""], _open_chest, 0)
	button.name = "ChestClass"
	button.custom_minimum_size.y = 30
	button.add_theme_color_override("font_color", ChestView.color_of(grade))
	button.tooltip_text = "Open the chest: why this class and what was in it"
	return button


## Why the boss gave what it gave; only shown when asked.
func _open_chest() -> void:
	var shade := ColorRect.new()
	shade.name = "ChestShade"
	shade.color = Color(0.02, 0.05, 0.06, 0.97)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.z_index = UiKit.POPUP_Z
	add_child(shade)
	var view := ChestView.new().setup(RunState.boss_chest, _chest_contents)
	view.finished.connect(shade.queue_free)
	shade.add_child(view)
	(view.find_child("TakeRewards", true, false) as Button).text = "Back to the shop"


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


# ---------------------------------------------------------------- free offers

## The row on the counter: a gift per free offer and per kind of waiting pick.
func _build_free() -> void:
	var gifts: Array[Button] = []
	for offer in _free:
		gifts.append(_offer_gift(offer))
	var picks := {}
	for pick: Dictionary in RunState.pending_picks:
		var group := _group_of(pick)
		if not picks.has(group):
			picks[group] = []
		picks[group].append(pick)
	for group: String in picks:
		gifts.append(_pick_gift(group, picks[group]))
	if gifts.is_empty():
		return
	var row := HBoxContainer.new()
	row.name = "Free"
	row.position = Vector2(COUNTER_LEFT, 564)
	row.size = Vector2(COUNTER_RIGHT - COUNTER_LEFT, 52)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	var tag := OfferTile.plate(OfferTile.PLATE_FILL, UiKit.GOLD, 10)
	tag.name = "FreeTag"
	var word := UiKit.label("Free", 26, UiKit.GOLD)
	word.add_theme_font_override("font", UiKit.title_font())
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(word)
	row.add_child(tag)
	if gifts.size() > 5: # Smaller, so that all of them fit.
		row.add_theme_constant_override("separation", 6)
	for gift in gifts:
		row.add_child(gift)
		if gifts.size() > 5:
			(gift.find_child("Words", true, false) as Label).add_theme_font_size_override("font_size", 13)
			(gift.find_child("Art", true, false) as Control).custom_minimum_size = Vector2(18, 18)


func _offer_gift(offer: Dictionary) -> Button:
	var kind: StringName = offer["kind"]
	var options: Array = offer["options"]
	var picture: Texture2D
	var name_word: String
	match kind:
		&"card":
			name_word = "Card"
			picture = load("res://art/icons/deck.png")
		&"relic":
			name_word = "Relic"
			picture = load(ChoiceKit.RELIC_ICON)
		&"tile":
			name_word = "Buff tile"
			picture = (options[0] as BuffTileData).icon
		&"totem":
			name_word = "Totem"
			picture = UiKit.icon("hero").texture
		&"recipe":
			name_word = "Recipe page"
			picture = UiKit.icon("magic").texture
		&"charm":
			name_word = "Charm"
			picture = (options[0] as CharmData).art
	var picks := mini(int(offer["picks"]), options.size())
	return _gift(String(kind), "%s · %d of %d" % [name_word, picks, options.size()], picture, false,
			_open_free.bind(kind))


func _pick_gift(group: String, picks: Array) -> Button:
	var options: Array = picks[0]["options"]
	var words := "%s · 1 of %d" % [group, options.size() if not options.is_empty() else RunState.PICK_OPTIONS]
	if picks.size() > 1:
		words += "  ×%d" % picks.size()
	var icon: String = {"Hero": "hero", "Spell": "mana", "Skill": "skill"}[group]
	return _gift(group.to_lower(), words, UiKit.icon(icon).texture, group == "Hero", _open_pick.bind(group))


## A gold button with a picture and words; `bright` for a new hero.
func _gift(key: String, words: String, picture: Texture2D, bright: bool, on_pressed: Callable) -> Button:
	var button := UiKit.button("", on_pressed, 0)
	button.name = "Gift_%s" % key
	button.tooltip_text = "Free: choose it here"
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("7a5c14") if bright else LOCKED_FILL.darkened(0.2)
		if state != "normal":
			style.bg_color = style.bg_color.lightened(0.15)
		style.border_color = UiKit.GOLD
		style.set_border_width_all(3 if bright else 2)
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state, style)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var art := TextureRect.new()
	art.name = "Art"
	art.texture = picture
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(24, 24)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var label := UiKit.label(words, 15, UiKit.INK)
	label.name = "Words"
	label.add_theme_font_override("font", UiKit.medium_font())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	# Buttons don't grow with their children.
	var fit := func() -> void: button.custom_minimum_size = Vector2(row.get_combined_minimum_size().x + 14, 52)
	row.minimum_size_changed.connect(fit)
	fit.call()
	return button


func _free_offer(kind: StringName) -> Dictionary:
	for offer in _free:
		if offer["kind"] == kind:
			return offer
	return {}


func _choice_open() -> bool:
	return get_children().any(func(c: Node) -> bool:
		return (c is FreeChoice or c is CharmPicker or c is RecipePagePicker or c is PickScreen) and not c.is_queued_for_deletion())


func _open_free(kind: StringName) -> void:
	var offer := _free_offer(kind)
	if offer.is_empty() or _choice_open():
		return
	Sfx.play("card")
	if kind == &"charm" or kind == &"recipe":
		var picker: Control = CharmPicker.open_offer(self, true) if kind == &"charm" else RecipePagePicker.open_offer(self, true)
		picker.connect("finished", func(message: String) -> void: _claimed(message))
		return
	_choice = FreeChoice.new().setup(offer, _card_picks, _take_free.bind(kind))
	add_child(_choice)


func _take_free(option: Resource, kind: StringName) -> void:
	var offer := _free_offer(kind)
	if offer.is_empty():
		return
	var message := ""
	match kind:
		&"card":
			var card := option as CardData
			var keep_later := FreeChoice.is_find(card) and not RunState.pending_next_act # Else it unlocks at once.
			message = RunState.acquire(card)
			if keep_later:
				message += " Survive this world to keep it."
			(offer["options"] as Array).erase(card)
			offer["picks"] = int(offer["picks"]) - 1
			Sfx.play("card")
		&"relic":
			var relic := option as RelicData
			RunState.add_relic(relic)
			RunState.pending_relic_choice = false
			_drop_relic(relic)
			message = "+ %s" % relic.display_name
			Sfx.play("relic")
		&"tile":
			RunState.add_buff_tile(option as BuffTileData)
			message = "%s lies on your side of the battlefield." % (option as BuffTileData).display_name
			Sfx.play("card")
		&"totem":
			if RunState.take_totem_offer(RunState.totem_offer.find(option as CardData)):
				message = "%s is yours." % (option as CardData).display_name
			Sfx.play("card")
	_claimed(message)


## A free relic is not for sale any more.
func _drop_relic(relic: RelicData) -> void:
	var at := _relics.find(relic)
	if at < 0:
		return
	for i in range(at, _relics.size()):
		_sold.erase("relics%d" % i)
		if _sold.get("relics%d" % (i + 1), false):
			_sold["relics%d" % i] = true
	_relics.remove_at(at)


## Something free was taken (or a choice skipped): the counter says what.
func _claimed(message: String) -> void:
	_message = message
	_warned = false
	_build()
	if is_instance_valid(_choice) and not _choice.is_queued_for_deletion():
		if _free.any(func(o: Dictionary) -> bool: return is_same(o, _choice.offer)):
			_choice.refresh()
		else:
			_choice.close()
	LevelUpPicker.open_if_pending(self, _build)


func _open_pick(group: String) -> void:
	if _choice_open():
		return
	for i in RunState.pending_picks.size(): # The screen takes the first one.
		if _group_of(RunState.pending_picks[i]) == group:
			var pick: Dictionary = RunState.pending_picks[i]
			RunState.pending_picks.remove_at(i)
			RunState.pending_picks.push_front(pick)
			break
	Sfx.play("card")
	var screen := PickScreen.open_pick(self, true)
	if screen == null: # Nothing to choose after all.
		_build()
		return
	screen.finished.connect(_claimed)
