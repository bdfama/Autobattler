extends RefCounted
## The rewards screen after a won fight and the shop behind it: the rewards in order, the packs and
## the service, the lock and leaving, and the treasure screen.
## Part of tests/run_tests.gd.

const SHOP := "res://scenes/screens/shop.tscn"
const REWARDS := "res://scenes/screens/rewards.tscn"

var t ## The test run: check() and lib.
var state: Node
var db: Node
var bus: Node
var _went: Array[String] = []


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")
	bus = t.root.get_node("EventBus")


func run() -> void:
	# main.gd is not in the tree here, so screen changes are only recorded.
	var listen := func(screen: String) -> void: _went.append(screen)
	bus.screen_requested.connect(listen)
	await _test_treasure()
	await _test_order()
	await _test_take_nothing()
	await _test_take_each()
	await _test_level_up_between()
	await _test_nothing_and_freed()
	await _test_level_three_not_sold()
	await _test_duplicate_replaced()
	await _test_shelves()
	await _test_fullest()
	await _test_leave()
	await _test_lock()
	await _test_pack_kinds()
	await _test_deed_news()
	await _test_eternal_news()
	await _test_eternal_off()
	await _test_boss()
	await _test_curses()
	bus.screen_requested.disconnect(listen)
	state.end_run(false)


func _start() -> void:
	state.start_run(db.library.classes[&"warrior"], 31)
	state.pending_picks.clear()
	state.gold = 100000


func _open(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


func _node_of(type: MapNode.Type) -> int:
	for node: MapNode in state.map:
		if node.type == type:
			return node.index
	return -1


func _button(screen: Control, name: String) -> Button:
	return screen.find_child(name, true, false) as Button


func _test_treasure() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.TREASURE)
	state.pending_relic_choice = true
	var screen := await _open("res://scenes/screens/reward.tscn")
	var relics := screen.find_children("Relic_*", "Control", true, false).filter(
			func(n: Node) -> bool: return n.find_child("Tile", true, false) != null)
	t.check(relics.size() == 3, "shop ui: a treasure offers 3 relics")
	t._check_on_screen(screen, "treasure screen")
	var owned: int = state.relics.size()
	(relics[0].find_child("Tile", true, false) as Button).pressed.emit()
	_button(screen, "Take").pressed.emit()
	await t.process_frame
	t.check(state.relics.size() == owned + 1 and not state.pending_relic_choice, "shop ui: Take gives the relic")
	_went.clear()
	screen._finish()
	t.check(_went == ["map"], "shop ui: the treasure leads to the map (%s)" % [_went])
	await _close(screen)


## Wins a fight of `type` and opens the rewards screen.
func _win(type: MapNode.Type, class_id: StringName = &"warrior", downed_hero: bool = false) -> Control:
	state.start_run(db.library.classes[class_id], 31)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()
	state.gold = 100000
	state.current_node = _node_of(MapNode.Type.FIGHT)
	var node: MapNode = state.map[state.current_node]
	node.type = type
	if type == MapNode.Type.BOSS:
		node.floor_index = state.act_floors() - 1
		state.note_pace(2, 30.0)
	var downed: Array[CardInstance] = []
	if downed_hero:
		downed.append(state.heroes()[0])
	state.finish_battle("player", PlayerHp.to_points(state.hp), downed)
	state.pending_level_ups.clear()
	var screen := await _open(REWARDS)
	await _frames()
	return screen


## Goes on to the shop once the rewards are handed out.
func _to_shop(screen: Control) -> Control:
	_went.clear()
	_button(screen, "ToShop").pressed.emit()
	t.check(_went == ["shop"] and state.rewards_done, "shop ui: To the shop goes on (%s)" % [_went])
	await _close(screen)
	var shop := await _open(SHOP)
	await _frames()
	return shop


func _frames() -> void:
	for i in 3:
		await t.process_frame


## The reward that is up, null when all are handed out.
func _up(screen: Control) -> Node:
	var found := screen.get_children().filter(
			func(c: Node) -> bool: return screen._is_reward(c) and not c.is_queued_for_deletion())
	# Only a level-up may lie over another reward.
	t.check(found.size() <= 1 or (found.size() == 2 and found[1] is LevelUpPicker), "shop ui: one reward at a time (%s)" % [found])
	return null if found.is_empty() else found.back()


func _name_of(reward: Node) -> String:
	if reward == null:
		return "none"
	if reward is FreeChoice:
		return String(reward.offer["kind"])
	if reward is DeckPicker:
		return "raise"
	if reward is PickScreen:
		return "pick"
	return "level" if reward is LevelUpPicker else "chest"


## Settles the reward that is up: takes the first thing, or passes it where that can be done.
func _settle(screen: Control, take: bool) -> void:
	var reward := _up(screen)
	if reward is FreeChoice:
		if take and reward.offer["kind"] == &"relic":
			(reward.find_child("Relic_*", true, false) as Button).pressed.emit()
		elif take:
			var tile := reward.find_child("Tile", true, false) as Button
			tile.pressed.emit()
			(reward.find_child("OfferPopup", true, false).find_child("Take", true, false) as Button).pressed.emit()
		else:
			(reward.find_child("CloseChoice", true, false) as Button).pressed.emit()
	elif reward is PickScreen:
		var level := reward.get_children().filter(
				func(c: Node) -> bool: return c is LevelUpPicker and not c.is_queued_for_deletion())
		if not level.is_empty():
			level[0]._pick(0)
		elif take or reward.find_child("SkipPick", true, false) == null:
			reward.take(0)
		else:
			(reward.find_child("SkipPick", true, false) as Button).pressed.emit()
	elif reward is LevelUpPicker:
		reward._pick(0)
	elif reward is DeckPicker: # The boss's free level.
		if take:
			(reward.find_children("*", "CardView", true, false)[0] as CardView).pressed.emit()
		else:
			(reward.find_child("CloseDeck", true, false) as Button).pressed.emit()
	else:
		var view := reward.find_child("ChestView", true, false) as ChestView
		view.skip()
		view.open()
		view.skip()
		(view.find_child("TakeRewards", true, false) as Button).pressed.emit()
	await _frames()


## Settles everything; returns what came up, in order.
func _settle_all(screen: Control, take: bool) -> Array[String]:
	var seen: Array[String] = []
	for i in 20:
		var reward := _up(screen)
		if reward == null:
			break
		t.check(_button(screen, "ToShop") == null, "shop ui: no button while a reward is up")
		var kind := _name_of(reward)
		if reward is not LevelUpPicker and (seen.is_empty() or seen.back() != kind):
			seen.append(kind) # Several picks of one offer count once.
		t._check_on_screen(screen, "reward %s" % _name_of(reward))
		await _settle(screen, take)
	return seen


## After a boss the chest, the free offers one by one and the picks; then the button. A normal fight
## starts with its card.
func _test_order() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
			var screen := await _win(type, class_id)
			var expected: Array[String] = []
			if type == MapNode.Type.BOSS:
				expected.append("chest")
			for offer: Dictionary in screen._free:
				expected.append(String(offer["kind"]))
			# Classes that place heroes take the relic before the upgrade.
			if type == MapNode.Type.BOSS and state.has_card_raise():
				expected.insert(expected.size() if state.places_heroes() else 1, "raise")
			var picks: int = state.pending_picks.size()
			var label := "%s %s" % [class_id, MapNode.Type.keys()[type]]
			if type == MapNode.Type.ELITE and expected.is_empty() and picks == 0 and state.rewards_done:
				await _close(screen) # Nothing to give or tell: it went on to the shop.
				continue
			var seen := await _settle_all(screen, true)
			t.check(seen.slice(0, expected.size()) == expected, "shop ui: order after %s: %s, not %s" % [label, seen, expected])
			t.check(seen.slice(expected.size()).all(func(n: String) -> bool: return n == "pick")
					and (picks == 0 or seen.has("pick")) and state.pending_picks.is_empty(), "shop ui: then the picks (%s: %s)" % [label, seen])
			match type:
				MapNode.Type.FIGHT:
					t.check(expected.size() > 0 and expected[0] == "card", "shop ui: a card first after a fight (%s)" % label)
				MapNode.Type.ELITE:
					t.check(not expected.has("recipe") and not expected.has("relic") and not expected.has("card"),
							"shop ui: an Epic gives no page, relic or card (%s)" % label)
				MapNode.Type.BOSS:
					t.check(expected.has("totem") == (class_id == &"mage") and expected.has("relic")
							and expected.has("card") == (class_id == &"mage"), "shop ui: a boss gives chest, relic, card (%s: %s)" % [label, expected])
			t.check(_up(screen) == null and _button(screen, "ToShop") != null, "shop ui: then the button (%s)" % label)
			t.check(screen.find_children("Offer_*", "Control", true, false).is_empty()
					and screen.find_children("Section_*", "Control", true, false).is_empty()
					and _button(screen, "Reroll") == null and _button(screen, "Leave") == null,
					"shop ui: no shop on the rewards screen (%s)" % label)
			t.check(not expected.has("card") or screen.find_child("Gains", true, false) != null,
					"shop ui: a line per thing you got (%s)" % label)
			screen._build()
			await _frames()
			t.check(_up(screen) == null, "shop ui: nothing opens again")
			t._check_on_screen(screen, "rewards after %s" % label)
			var shop := await _to_shop(screen)
			t.check(_up_in_shop(shop) == 0, "shop ui: the shop hands out nothing (%s)" % label)
			t._check_on_screen(shop, "shop after %s" % label)
			await _close(shop)


func _test_take_nothing() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var screen := await _win(MapNode.Type.BOSS, class_id)
		var relics: int = state.relics.size()
		var deck: int = state.deck.size()
		await _settle(screen, false)
		if _up(screen) is DeckPicker: # The raise, passed too.
			await _settle(screen, false)
		t.check(_up(screen) is FreeChoice and (_up(screen).find_child("CloseChoice", true, false) as Button).text == "Take nothing",
				"shop ui: a free offer can be passed")
		var before: int = state.pending_picks.filter(func(p: Dictionary) -> bool: return p["kind"] == &"deck_hero").size()
		await _settle_all(screen, false)
		t.check(state.relics.size() == relics and screen._free.is_empty()
				and (state.deck.size() == deck or before > 0), "shop ui: taking nothing gains nothing")
		t.check(state.totem_offer.is_empty() and not state.pending_relic_choice
				and state.pending_picks.is_empty(),
				"shop ui: passed offers are gone for good")
		await _close(screen)


func _test_take_each() -> void:
	var screen := await _win(MapNode.Type.BOSS, &"mage") # David's boss gives no cards.
	await _settle(screen, true) # The chest.
	if _up(screen) is DeckPicker: # The raise; its perk pick follows.
		await _settle(screen, true)
	while _up(screen) is LevelUpPicker:
		await _settle(screen, true)
	await _settle(screen, true) # The totem.
	while _up(screen) is LevelUpPicker:
		await _settle(screen, true)
	var free_relic: RelicData = screen._free_offer(&"relic")["options"][0]
	await _settle(screen, true)
	t.check(state.relics.has(free_relic) and not state.pending_relic_choice 
			and screen._lines.has("+ %s" % free_relic.display_name), "shop ui: a free relic (%s)" % [screen._lines])
	var choice := _up(screen) as FreeChoice
	t.check(choice != null and choice.offer["picks"] == 2, "shop ui: the S chest gives two cards")
	await _settle(screen, true)
	t.check(_up(screen) == choice or _up(screen) is LevelUpPicker, "shop ui: the next pick stays in the same choice")
	if _up(screen) is LevelUpPicker:
		await _settle(screen, true)
	t.check(choice.title_text() == "Choose 1 more", "shop ui: one more card")
	await _settle(screen, true)
	while _up(screen) is LevelUpPicker:
		await _settle(screen, true)
	await _settle_all(screen, true)
	t.check(_up(screen) == null and state.pending_picks.is_empty(), "shop ui: all settled")
	await _close(screen)


## A level-up that a taken card causes comes before the next offer.
func _test_level_up_between() -> void:
	var screen := await _win(MapNode.Type.BOSS, &"mage") # David's boss gives no cards.
	await _settle(screen, true) # The chest.
	if _up(screen) is DeckPicker: # The raise; skipped, so no perk pick in between.
		await _settle(screen, false)
	await _settle(screen, false) # The totem.
	t.check(_name_of(_up(screen)) == "relic", "shop ui: the relic is up")
	state.pending_level_ups.append({"card": state.heroes()[0], "detonates": HeroSkill.DETONATES.duplicate()})
	await _settle(screen, true)
	t.check(_up(screen) is LevelUpPicker, "shop ui: the level-up first (%s)" % _name_of(_up(screen)))
	await _settle(screen, true)
	t.check(_name_of(_up(screen)) == "card", "shop ui: then the next offer (%s)" % _name_of(_up(screen)))
	await _close(screen)


## Nothing to give or tell: straight to the shop. And freed with the chest up.
func _test_nothing_and_freed() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.ELITE)
	state.pending_level_ups.clear()
	state.new_unlocks.clear()
	_went.clear()
	var screen := await _open(REWARDS)
	await _frames()
	t.check(_went == ["shop"] and state.rewards_done and screen.find_child("Title", true, false) == null,
			"shop ui: an Epic without news goes straight to the shop (%s)" % [_went])
	await _close(screen)
	screen = await _win(MapNode.Type.BOSS)
	screen.queue_free() # With the chest up.
	await _frames()
	t.check(not is_instance_valid(screen), "shop ui: freed midway")


func _up_in_shop(shop: Control) -> int:
	return shop.get_children().filter(func(c: Node) -> bool:
		return c is FreeChoice or c is PickScreen or c.name == &"ChestShade" or c.name == &"CardRaise").size()


## A hero that reaches level 3 in the rewards is not for sale after them.
func _test_level_three_not_sold() -> void:
	var screen := await _win(MapNode.Type.FIGHT)
	var hero: CardInstance = state.heroes()[0]
	await _settle_all(screen, false)
	hero.level = state.max_level_of(hero.data)
	for i in 5:
		var shop := await _open(SHOP)
		t.check(not shop._offers["heroes"].has(hero.data), "shop ui: a level 3 hero is not sold")
		state.gold = 100000
		state.reroll_shop()
		await _close(shop)
	await _close(screen)


## Buying a duplicate that reaches the highest level replaces the other offer of it.
func _test_duplicate_replaced() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.FIGHT)
	var shop := await _open(SHOP)
	var card: CardData = state.upgradable_spells()[0].data
	for copy: CardInstance in state.copies_of(card):
		copy.level = state.max_level_of(card) - 1
	shop._offers["cards"][0] = card
	shop._offers["cards"][1] = card
	shop._build()
	shop._buy("cards", 0)
	await _frames()
	t.check(shop._offers["cards"][1] != card and state.level_after_acquire(shop._offers["cards"][1]) <= state.max_level_of(shop._offers["cards"][1]),
			"shop ui: a maxed duplicate is replaced")
	await _close(shop)


## Two packs side by side and one service; a reroll leaves them.
func _test_shelves() -> void:
	var screen := await _win(MapNode.Type.FIGHT)
	await _settle_all(screen, false)
	screen = await _to_shop(screen)
	var packs: Array[StringName] = [&"heroes", &"cards"]
	screen._packs.assign(packs)
	screen._relics.resize(state.rules.shop_relics)
	for service: StringName in [&"remove", &"upgrade", &"heal", &""]:
		screen._service = service
		screen._build()
		await t.process_frame
		var label := "shop ui: service %s" % service
		if service == &"":
			t.check(screen._root.find_child("NoService", true, false) != null, label)
			continue
		var tile := _button(screen, String(service).capitalize())
		t.check(tile != null and absf(tile.get_global_rect().get_center().x - 960.0) < 2.0
				and screen._root.find_children("Service", "Control", true, false).size() == 1, "%s, centred" % label)
		t._check_on_screen(screen, label)
	var first := screen._root.find_child("Pack_0", true, false) as Control
	var second := screen._root.find_child("Pack_1", true, false) as Control
	var relics := screen._root.find_child("Section_relics", true, false) as Control
	var services := screen._root.find_child("Section_services", true, false) as Control
	t.check(first != null and second != null and relics.get_global_rect().end.x < first.get_global_rect().position.x
			and second.get_global_rect().end.x < services.get_global_rect().position.x, "shop ui: two packs fit between")
	screen._build()
	_button(screen, "Reroll").pressed.emit()
	await t.process_frame
	t.check(screen._packs == packs, "shop ui: a reroll leaves the packs")
	(screen._root.find_child("Pack_1", true, false).find_child("*", true, false) as Button).pressed.emit()
	(screen.find_child("OfferPopup", true, false).find_child("Buy", true, false) as Button).pressed.emit()
	await t.process_frame
	t.check(screen._root.find_child("Pack_1", true, false).find_child("Sold", true, false) != null
			and screen._root.find_child("Pack_0", true, false).find_child("Sold", true, false) == null
			and screen.get_node_or_null("PackPicker") != null, "shop ui: one pack sold, the other stays")
	screen.get_node("PackPicker").free()
	_button(screen, "Lock").pressed.emit()
	_button(screen, "Leave").pressed.emit()
	t.check(state.shop_kept["packs"] == [&"heroes"], "shop ui: the unsold pack is kept (%s)" % [state.shop_kept.get("packs")])
	await _close(screen)
	state.shop_kept = {}


## Every new pack: its title, its own price, and it opens into its cards.
func _test_pack_kinds() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.FIGHT)
	for kind: StringName in [&"element", &"combo", &"gear", PackRules.LEGENDARY]:
		state.gold = 9999
		state.pack_state.element = CardData.Element.WATER
		var screen := await _open(SHOP)
		screen._packs.assign([kind])
		screen._sold.erase("pack0")
		screen._build()
		await t.process_frame
		var label := "shop ui: %s pack" % kind
		var slot := screen._root.find_child("Pack_0", true, false) as Control
		var price := slot.find_child("Value", true, false) as Label
		t.check(slot.find_child("PackBadge", true, false) != null
				and price.text == str(PackRules.price(kind, state.rules)), "%s: marked and priced" % label)
		(slot.find_child("*", true, false) as Button).pressed.emit()
		(screen.find_child("OfferPopup", true, false).find_child("Buy", true, false) as Button).pressed.emit()
		await t.process_frame
		var picker := screen.get_node_or_null("PackPicker")
		t.check(picker != null and picker.find_children("PackCard_*", "Control", true, false).size()
				== state.rules.pack_options and state.gold == 9999 - PackRules.price(kind, state.rules),
				"%s: opens and costs its price" % label)
		await _close(screen)


func _test_deed_news() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.FIGHT)
	var card: CardData = db.library.cards.values()[0]
	state.new_unlocks.assign([card.id, &"not_a_card"])
	var screen := await _open(REWARDS)
	var line := screen.find_child("Unlocks", true, false) as Label
	t.check(line != null and card.display_name in line.text and state.new_unlocks == ([&"not_a_card"] as Array[StringName]),
			"shop ui: a deed card is announced, other news stays")
	await _close(screen)
	state.new_unlocks.clear()


## Eternal has no rewards screen: the shop names what the boss's world and its fight unlocked.
func _test_eternal_news() -> void:
	_start()
	state.act = db.rules.worlds_per_run + 1
	state.pending_next_act = true
	var cards: Array = db.library.cards.values()
	state.world_unlocks.assign([cards[0]])
	state.new_unlocks.assign([cards[1].id])
	var screen := await _open(SHOP)
	var line := screen.find_child("Unlocks", true, false) as Label
	t.check(line != null and cards[0].display_name in line.text and cards[1].display_name in line.text,
			"shop ui: Eternal unlocks in the shop")
	t.check((screen.find_child("Lock", true, false) as Button).tooltip_text.contains("next boss"), "shop ui: next shop after the boss")
	screen._build()
	t.check(screen.find_child("Unlocks", true, false) != null, "shop ui: the line stays after a rebuild")
	await _close(screen)
	state.world_unlocks.clear()
	state.pending_next_act = false


## Late in Eternal the shop sells no relics, later no items, and it names what went off.
func _test_eternal_off() -> void:
	for block: int in [7, 10]:
		_start()
		state.act = db.rules.worlds_per_run + block
		state.floor_offset = (state.act - 1) * db.rules.map_floors
		state.current_node = 2
		state.pending_next_act = true
		state.last_off = PackedStringArray(["Old Thing"])
		var screen := await _open(SHOP)
		var relics := screen.find_child("Section_relics", true, false)
		t.check(relics.find_child("Offer_relics_0", true, false) == null
				and (relics.find_child("Gone", true, false) as Label).text == "No relics for sale anymore", "shop ui: no relics from fight 20")
		var gear := screen.find_child("Section_gear", true, false)
		t.check((gear.find_child("Gone", true, false) != null) == (block == 10), "shop ui: no items from fight 30 (block %d)" % block)
		t.check((screen.find_child("Off", true, false) as Label).text == "Switched off for good: Old Thing", "shop ui: names what went off")
		await _close(screen)
		state.pending_next_act = false
		state.last_off = PackedStringArray()


## The most on screen at once: a world's last boss of the Mage with 3 curses, and an elite with a fallen hero.
func _test_fullest() -> void:
	var screen := await _win(MapNode.Type.BOSS, &"mage")
	await _settle_all(screen, false)
	screen = await _to_shop(screen)
	var curses: Array = db.library.afflictions.values()
	for i in 3:
		state.afflictions.append(curses[i])
	state.last_curse_text = "The Epic cursed your deck: Heavy Burden"
	screen._message = "Healed: your HP 40 > 90"
	screen._build()
	await _frames()
	t._check_on_screen(screen, "fullest Mage shop")
	await _close(screen)
	state.pending_next_act = false
	screen = await _win(MapNode.Type.ELITE, &"warrior", true)
	t.check(state.fallen.size() == 1, "shop ui: a fallen hero")
	var seen := await _settle_all(screen, true)
	t.check(seen.has("pick"), "shop ui: a hero waits after an elite with a fallen hero (%s)" % [seen])
	t._check_on_screen(screen, "elite rewards with a fallen hero")
	await _close(screen)


func _test_leave() -> void:
	var screen := await _win(MapNode.Type.FIGHT)
	await _settle_all(screen, false)
	screen = await _to_shop(screen)
	_went.clear()
	_button(screen, "Leave").pressed.emit()
	t.check(_went == ["map"], "shop ui: leaves at once")
	await _close(screen)


func _test_lock() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.FIGHT)
	var screen := await _open(SHOP)
	_button(screen, "Lock").pressed.emit()
	await t.process_frame
	t.check(state.shop_locked and screen.find_child("LockMark", true, false) != null, "shop ui: locked and marked")
	_button(screen, "Lock").pressed.emit()
	await t.process_frame
	t.check(not state.shop_locked and screen.find_child("LockMark", true, false) == null, "shop ui: unlocked again")
	_button(screen, "Lock").pressed.emit()
	_button(screen, "Reroll").pressed.emit()
	await t.process_frame
	t.check(not state.shop_locked and _button(screen, "Lock").find_child("Word", true, false).text == "Lock",
		"shop ui: a reroll unlocks")
	_button(screen, "Lock").pressed.emit()
	var cards: Array = screen._offers["cards"].duplicate()
	var relics: Array = screen._relics.duplicate()
	screen._sold["cards0"] = true
	_button(screen, "Leave").pressed.emit()
	await _close(screen)
	screen = await _open(SHOP)
	t.check(screen._offers["cards"][0] == cards[1] and screen._offers["cards"].size() == cards.size()
		and screen._relics == relics, "shop ui: locked offers come back, the sold place fills up")
	await _close(screen)


func _test_boss() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.BOSS)
	state.pending_next_act = true
	var act: int = state.act
	var screen := await _open(SHOP)
	var leave := _button(screen, "Leave")
	t.check(leave.text == "Onward to %s" % state.rules.act_names[act], "shop ui: onward after a boss (%s)" % leave.text)
	_went.clear()
	leave.pressed.emit()
	t.check(state.act == act + 1 and not state.pending_next_act and _went == ["map"], "shop ui: leaving starts the next world")
	await _close(screen)


func _test_curses() -> void:
	_start()
	var curses: Array = db.library.afflictions.values()
	for i in 3:
		state.afflictions.append(curses[i])
	state.current_node = _node_of(MapNode.Type.BOSS)
	state.pending_next_act = true
	var screen := await _open(SHOP)
	await t.process_frame
	var last := 0.0
	var bar: Array = ["Reroll", "Lock", "Cleanse_0", "Cleanse_1", "Cleanse_2", "Leave"]
	for name: String in bar:
		var rect := _button(screen, name).get_global_rect()
		t.check(rect.position.x >= last and rect.end.x <= 1280.0 and rect.end.y <= 720.0, "shop ui: %s has room %s" % [name, rect])
		last = rect.end.x
	await _close(screen)
	state.pending_next_act = false
