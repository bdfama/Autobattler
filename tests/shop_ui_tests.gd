extends RefCounted
## The shop screen after every fight: the free offers, the lock and leaving, and the treasure screen.
## Part of tests/run_tests.gd.

const SHOP := "res://scenes/screens/shop.tscn"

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
	await _test_gifts()
	await _test_take_each()
	await _test_elite_cards()
	await _test_leave_warns()
	await _test_fullest()
	await _test_lock()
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


## Wins a fight of `type` and opens the shop.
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
	var screen := await _open(SHOP)
	await t.process_frame
	return screen


func _gifts(screen: Control) -> PackedStringArray:
	var names: PackedStringArray = []
	var row := screen._root.find_child("Free", true, false) as Control
	if row != null:
		for child in row.get_children():
			if child is Button:
				names.append(String(child.name).trim_prefix("Gift_"))
	return names


func _words(screen: Control, key: String) -> String:
	return (screen._root.find_child("Gift_%s" % key, true, false).find_child("Words", true, false) as Label).text


func _overlays(screen: Control) -> Array:
	return screen.get_children().filter(func(c: Node) -> bool:
		return c is FreeChoice or c is CharmPicker or c is RecipePagePicker or c is PickScreen or c is ChestView or c is LevelUpPicker)


## A recipe page and a charm, if the fight gave none.
func _add_offers(screen: Control) -> void:
	state.recipe_offer.assign(state.random_recipes(3))
	state.charm_offer.assign(_charms())
	screen._free = screen._free.filter(func(o: Dictionary) -> bool: return o["kind"] not in [&"recipe", &"charm"])
	screen._free.append({"kind": &"recipe", "options": state.recipe_offer.duplicate(), "picks": 1})
	screen._free.append({"kind": &"charm", "options": state.charm_offer.duplicate(), "picks": 1})


func _charms() -> Array:
	return db.library.charms.values().slice(0, 3)


## A gift per free offer and per kind of pick, for every fight; nothing opens by itself.
func _test_gifts() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
			var screen := await _win(type, class_id)
			var expected: PackedStringArray = []
			for offer: Dictionary in screen._free:
				expected.append(String(offer["kind"]))
			for pick: Dictionary in state.pending_picks:
				var group: String = screen._group_of(pick).to_lower()
				if not expected.has(group):
					expected.append(group)
			var label := "%s %s" % [class_id, MapNode.Type.keys()[type]]
			t.check(_gifts(screen) == expected and expected.has("card"), "shop ui: gifts after %s: %s" % [label, _gifts(screen)])
			t.check(_overlays(screen).is_empty(), "shop ui: nothing opens by itself after %s" % label)
			if type == MapNode.Type.ELITE:
				t.check(expected.has("relic") and expected.has("hero"), "shop ui: an elite gives a relic and a hero (%s)" % label)
			if type == MapNode.Type.BOSS:
				t.check(expected.has("relic") and expected.has("totem" if class_id == &"mage" else "tile"),
					"shop ui: a boss gives a relic and a tile or totem (%s)" % label)
			t._check_on_screen(screen, "shop after %s" % label)
			await _close(screen)


func _press_gift(screen: Control, key: String) -> void:
	(screen._root.find_child("Gift_%s" % key, true, false) as Button).pressed.emit()
	await t.process_frame


## Opens the gift, takes the first tile of the choice.
func _take_first(screen: Control, key: String, pattern: String) -> void:
	await _press_gift(screen, key)
	var choice: Node = screen._choice
	var places := choice.find_children(pattern, "Control", true, false).filter(
			func(n: Node) -> bool: return n.find_child("Tile", true, false) != null)
	t._check_on_screen(screen, "free %s choice" % key)
	(places[0].find_child("Tile", true, false) as Button).pressed.emit()
	(choice.find_child("OfferPopup", true, false).find_child("Take", true, false) as Button).pressed.emit()
	await t.process_frame
	for child in screen.get_children():
		if child is LevelUpPicker:
			child.free()


func _test_take_each() -> void:
	var screen := await _win(MapNode.Type.BOSS)
	var relics: int = state.relics.size()
	await _press_gift(screen, "relic")
	(screen._choice.find_child("CloseChoice", true, false) as Button).pressed.emit()
	await t.process_frame
	t.check(state.relics.size() == relics and _gifts(screen).has("relic"), "shop ui: closing loses nothing")
	# A free relic that is also for sale leaves the shelf.
	var free_relic: RelicData = screen._free_offer(&"relic")["options"][0]
	screen._relics[0] = free_relic
	var for_sale: int = screen._relics.size()
	await _take_first(screen, "relic", "Relic_*")
	t.check(state.relics.has(free_relic) and not state.pending_relic_choice and not _gifts(screen).has("relic")
			and screen._relics.size() == for_sale - 1 and screen._message.begins_with("+ "), "shop ui: a free relic")
	await _take_first(screen, "tile", "BuffTile_*")
	t.check(state.buff_tiles.size() == 1 and not _gifts(screen).has("tile"), "shop ui: a free buff tile")
	_add_offers(screen)
	screen._build()
	for key: String in ["recipe", "charm"]:
		await _press_gift(screen, key)
		var picker: Control = _overlays(screen)[0]
		(picker.find_child("CloseChoice", true, false) as Button).pressed.emit()
		await t.process_frame
		t.check(_gifts(screen).has(key), "shop ui: closing keeps the %s" % key)
	await _press_gift(screen, "recipe")
	(_overlays(screen)[0].find_child("Page_0", true, false) as Button).pressed.emit()
	await t.process_frame
	t.check(state.recipe_offer.is_empty() and not _gifts(screen).has("recipe") and screen._message != "", "shop ui: a free recipe page")
	var enabled: bool = state.rules.charms_enabled
	state.rules.charms_enabled = true # Off in the data for now.
	await _press_gift(screen, "charm")
	state.charms.clear() # A free seat.
	var charms: int = state.charms.size()
	_overlays(screen)[0]._pick(0)
	await t.process_frame
	t.check(state.charms.size() == charms + 1 and not _gifts(screen).has("charm"), "shop ui: a free charm")
	state.rules.charms_enabled = enabled
	await _close(screen)

	screen = await _win(MapNode.Type.BOSS, &"mage")
	var deck: int = state.deck.size()
	await _take_first(screen, "totem", "Totem_*")
	t.check(state.totem_offer.is_empty() and state.deck.size() >= deck and not _gifts(screen).has("totem"), "shop ui: a free totem")
	await _close(screen)

	screen = await _win(MapNode.Type.ELITE)
	var waiting: int = state.pending_picks.size()
	await _press_gift(screen, "hero")
	var picks := _overlays(screen)[0] as PickScreen
	(picks.find_child("ClosePick", true, false) as Button).pressed.emit()
	await t.process_frame
	t.check(state.pending_picks.size() == waiting and _overlays(screen).is_empty(), "shop ui: the pick can wait")
	await _press_gift(screen, "hero")
	(_overlays(screen)[0] as PickScreen).take(0)
	await t.process_frame
	for child in screen.get_children():
		if child is LevelUpPicker:
			child.free()
	t.check(state.pending_picks.size() == waiting - 1 and screen._message != ""
			and screen.get_children().all(func(c: Node) -> bool: return not c is PickScreen), "shop ui: a free hero, back in the shop")
	await _close(screen)


func _test_elite_cards() -> void:
	var screen := await _win(MapNode.Type.ELITE)
	var options: int = screen._free_offer(&"card")["options"].size()
	t.check(_words(screen, "card") == "Card · 2 of %d" % options, "shop ui: two cards after an elite (%s)" % _words(screen, "card"))
	await _take_first(screen, "card", "Reward_*")
	t.check(screen._choice != null and screen._choice.title_text() == "Choose 1 more"
			and screen._choice.find_children("Reward_*", "Control", true, false).size() == options - 1, "shop ui: the choice stays for the second")
	screen._choice.close()
	await t.process_frame
	await _take_first(screen, "card", "Reward_*")
	await t.process_frame
	t.check(not _gifts(screen).has("card") and not screen.get_children().any(func(c: Node) -> bool: return c is FreeChoice),
			"shop ui: the gift is gone after the last card")
	await _close(screen)


func _test_leave_warns() -> void:
	var screen := await _win(MapNode.Type.FIGHT)
	_went.clear()
	_button(screen, "Leave").pressed.emit()
	await t.process_frame
	var message := screen._root.find_child("Message", true, false) as Label
	t.check(_went.is_empty() and message.text == "Free offers left. Leave again to skip them."
			and _button(screen, "Leave").text == "Leave anyway", "shop ui: leaving warns once")
	_button(screen, "Leave").pressed.emit()
	t.check(_went == ["map"], "shop ui: the second press leaves")
	await _close(screen)
	screen = await _win(MapNode.Type.FIGHT)
	screen._free.clear()
	state.pending_picks.clear()
	_went.clear()
	_button(screen, "Leave").pressed.emit()
	t.check(_went == ["map"], "shop ui: nothing free, leaves at once")
	await _close(screen)
	screen = await _win(MapNode.Type.FIGHT)
	screen._free.clear()
	state.pending_picks.clear()
	state._queue_pick(&"recruit", &"elite")
	screen._build()
	_went.clear()
	_button(screen, "Leave").pressed.emit()
	await t.process_frame
	t.check(_went.is_empty() and screen._message == "A free hero pick is left. Leave again to choose on the map.",
			"shop ui: a waiting pick is mentioned (%s)" % screen._message)
	_button(screen, "Leave").pressed.emit()
	t.check(_went == ["map"] and state.pending_picks.size() == 1, "shop ui: the pick is not lost")
	await _close(screen)


## The most on screen at once: a world's last boss of the Mage with 3 curses, and an elite with a fallen hero.
func _test_fullest() -> void:
	var screen := await _win(MapNode.Type.BOSS, &"mage")
	var curses: Array = db.library.afflictions.values()
	for i in 3:
		state.afflictions.append(curses[i])
	state.world_unlocks.assign(db.all_cards().slice(0, 5))
	state.last_curse_text = "The elite cursed your deck: Heavy Burden"
	_add_offers(screen)
	state._queue_pick(&"deck_spell", &"places")
	state._queue_pick(&"recruit", &"elite")
	screen._message = "Free offers left. Leave again to skip them. Your spell pick waits on the map."
	screen._build()
	await t.process_frame
	await t.process_frame
	t.check(_gifts(screen).size() >= 6, "shop ui: at least 6 gifts at once (%s)" % _gifts(screen))
	t._check_on_screen(screen, "fullest Mage shop")
	var free := screen._root.find_child("Free", true, false) as Control
	t.check(free.get_combined_minimum_size().x <= free.size.x, "shop ui: the gifts fit (%s)" % free.get_combined_minimum_size().x)
	await _close(screen)
	state.pending_next_act = false
	screen = await _win(MapNode.Type.ELITE, &"warrior", true)
	t.check(_gifts(screen).has("hero") and state.fallen.size() == 1, "shop ui: a hero waits after an elite with a fallen hero (%s)" % _gifts(screen))
	t._check_on_screen(screen, "elite shop with a fallen hero")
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
	screen._warned = true # The free offers were warned about; see _test_leave_warns.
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
	screen._warned = true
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
