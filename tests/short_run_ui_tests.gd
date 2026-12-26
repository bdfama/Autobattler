extends RefCounted
## The screens of the short runs: the start relic pick in the real main scene, the centred map,
## the shop's relic price, the fast win line, ready-made decks, the one hero of a deck and
## the faster turns. Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var db: Node
var save: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")
	save = t.root.get_node("SaveManager")


func run() -> void:
	var had_last: String = save.last_class
	await _test_start_flow()
	await _test_reroll()
	await _test_shop_price()
	_test_chest_text()
	await _test_fast_win()
	await _test_decks()
	await _test_pace()
	save.last_class = had_last
	state.end_run(false)


func _open(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _test_reroll() -> void:
	db.rules.start_relic_enabled = true
	state.start_run(_warrior(), 5)
	db.rules.start_relic_enabled = false
	var host := Control.new()
	t.root.add_child(host)
	var picks: Control = load("res://scripts/ui/pick_screen.gd").open_pick(host)
	await t.process_frame
	var total: int = db.rules.start_relic_rerolls
	var button := picks.find_child("RerollRelics", true, false) as Button
	t.check(button != null and not button.disabled and button.text == "Reroll (%d left)" % total, "a reroll button")
	var before: Array = state.next_pick()["options"].duplicate()
	(picks.find_child("Pick_0", true, false) as Button).pressed.emit()
	picks.reroll()
	t.check(state.start_relic_rerolls_left() == total, "no reroll through a close-up")
	for child in picks.get_children():
		if child is OfferPopup:
			child.free()
	button.pressed.emit()
	t.check(state.next_pick()["options"] != before and state.start_relic_rerolls_left() == total - 1, "three other relics")
	var shown := (picks.find_child("Pick_0", true, false).find_child("Name", true, false) as Label).text
	t.check(shown == state.next_pick()["options"][0].display_name, "redrawn in place")
	for i in total - 1:
		picks.reroll()
	button = picks.find_child("RerollRelics", true, false) as Button
	t.check(button.disabled and button.text == "No rerolls left", "off when used up")
	await _close(host)


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


func _warrior() -> PlayerClassData:
	return db.library.classes[&"warrior"]


## Main scene: start run, the relic pick, the hero's choice, the first skill, the map.
func _test_start_flow() -> void:
	db.rules.start_relic_enabled = true
	var main := await _open("res://scenes/main.tscn")
	var bus: Node = t.root.get_node("EventBus")
	state.start_run(_warrior(), 5)
	bus.go_to("map")
	await t.process_frame
	await t.process_frame
	var picks: Control = main.find_child("PickScreen", true, false)
	t.check(picks != null and state.next_pick()["kind"] == &"relic", "a run starts with the relic pick")
	if picks == null:
		db.rules.start_relic_enabled = false
		await _close(main)
		return
	t.check((picks.find_child("Title", true, false) as Label).text == "Choose your starting relic" \
			and (picks.find_child("Why", true, false) as Label).text == "It changes the rules for this whole run." \
			and picks.find_child("SkipPick", true, false) == null, "title and line, no skip")
	var options: Array = state.next_pick()["options"]
	var with_cards := -1
	for i in options.size():
		var relic: RelicData = options[i]
		var column: Control = picks.find_child("Pick_%d" % i, true, false)
		var cards: Array = state.start_relic_cards(relic)
		var shown := column.find_children("Card_*", "CardView", true, false).size()
		t.check((column.find_child("Name", true, false) as Label).text == relic.display_name, "its name")
		t.check(shown == cards.size() and (column.find_child("ComesWith", true, false) != null) == (cards.size() > 0)
				and (column.find_child("Element", true, false) != null) == (relic.element != CardData.Element.NEUTRAL),
				"%s: element and its two cards" % relic.id)
		if cards.size() > 0:
			with_cards = i
	var chosen: RelicData = options[with_cards]
	picks.take(with_cards)
	await t.process_frame
	t.check(state.relics.has(chosen), "the relic is taken")
	var guard := 0
	while (state.has_pending_level_up() or not state.next_pick().is_empty()) and guard < 8:
		guard += 1
		if state.has_pending_level_up():
			(picks.get_child(-1) as LevelUpPicker)._pick(0)
		else:
			picks.take(0)
		await t.process_frame
	t.check(main.find_child("PickScreen", true, false) == null, "then the other picks, and the map")
	var cards_shown := main.find_children("Card_*", "DestinationCard", true, false)
	t.check(cards_shown.size() == 3, "three fights")
	if cards_shown.size() == 3:
		var left: float = cards_shown[0].position.x
		var right: float = 1280.0 - cards_shown[2].position.x - cards_shown[2].size.x
		t.check(absf(left - right) < 2.0, "centred: %d / %d" % [left, right])
	db.rules.start_relic_enabled = false
	await _close(main)


func _test_shop_price() -> void:
	state.start_run(_warrior(), 9)
	state.pending_picks.clear()
	state.pending_level_ups.clear()
	state.gold = 1000
	var shop := await _open("res://scenes/screens/shop.tscn")
	var relic: RelicData = shop._relics[0]
	var price: Label = shop.find_child("Offer_relics_0", true, false).find_child("Value", true, false)
	t.check(price.text == str(state.relic_price(relic)), "the price of its rarity")
	await _close(shop)


func _test_chest_text() -> void:
	t.check(ChestView.relics_text(3, 3, 0) == "Choose 1 of 3 Epic relics" and ChestView.relics_text(4, 4, 0) == "Choose 1 of 4 Epic relics"
			and ChestView.relics_text(4, 3, 1) == "Choose 1 of 4 relics: 3 Epic, 1 Legendary"
			and ChestView.relics_text(3, 1, 0) == "Choose 1 of 3 relics", "the chest names its grades")


func _test_fast_win() -> void:
	for fast: bool in [true, false]:
		var panel := VictoryPanel.new().setup(true, 3.0, 20, [] as Array[Dictionary], [] as Array[Dictionary], [],
				db.library, 1.0, EncounterData.Kind.NORMAL, 2)
		panel.show_fast_win(2 if fast else 9, 40 if fast else 0, 5)
		t.root.add_child(panel)
		await t.process_frame
		var line: Label = panel.find_child("FastWin", true, false).get_node("Value")
		var button: String = (panel.find_child("Ok", true, false) as Button).text.strip_edges()
		t.check(line.text == ("Fast win: 2 turns  +40 gold" if fast else "Win within 5 turns for extra gold"), line.text)
		t.check(button.begins_with("+62" if fast else "+22"), "counted in the total: %s" % button)
		await _close(panel)


func _test_decks() -> void:
	var warrior := _warrior()
	var host := Control.new()
	t.root.add_child(host)
	var loaded: Array = []
	var shelf := DeckShelf.open(host, warrior, save.starting_deck(warrior), func(cards: Array[CardData], _text: String) -> void:
		loaded.assign(cards))
	await t.process_frame
	var ready_made: Array = save.ready_decks(warrior)
	var row: Control = shelf.find_child("Ready_0", true, false)
	t.check(not ready_made.is_empty() and row != null and shelf.find_child("Ready_%d" % (ready_made.size() - 1), true, false) != null
			and row.find_child("Delete", true, false) == null and row.find_child("Face", true, false).get_child_count() == 1,
			"ready-made decks with their hero, no delete")
	(row.find_child("Load", true, false) as Button).pressed.emit()
	t.check(loaded == Array(save.ready_deck(warrior, ready_made[0]["name"])), "loads like your own")
	await t.process_frame
	var none := DeckShelf.open(host, db.library.classes[&"mage"], [] as Array[CardData], func(_c: Array[CardData], _s: String) -> void: pass)
	await t.process_frame
	t.check((none.find_child("ReadyHead", true, false) == null) == save.ready_decks(db.library.classes[&"mage"]).is_empty(),
			"no section without decks")
	await _close(host)
	# One hero: another one takes its place.
	var deck: Array[CardData] = []
	deck.assign(save.starting_deck(warrior))
	var old: CardData = deck.filter(ContentLibrary.is_hero)[0]
	var other: CardData = db.library.cards.values().filter(func(c: CardData) -> bool:
		return ContentLibrary.is_hero(c) and c != old and not c.shelved and c.fits_class(&"warrior"))[0]
	var size := deck.size()
	t.check(DeckGroups.text(deck, DeckGroups.Group.HEROES, warrior) == "Hero 1/1"
			and DeckGroups.refusal(deck, warrior, other) == "", "another hero can be added")
	DeckGroups.add(deck, warrior, other)
	t.check(deck.size() == size and ContentLibrary.hero_count(deck) == 1 and deck.has(other) and not deck.has(old), "it swaps the hero")


func _test_pace() -> void:
	state.start_run(_warrior(), 5)
	state.pending_picks.clear()
	state.current_node = state.available_nodes()[0]
	var had: float = save.battle_speed
	var screen := await _open("res://scenes/screens/battle.tscn")
	screen.speed = 2.0
	t.check(is_equal_approx(screen.pace(), 2.8), "a turn plays 1.4x as fast as the button says")
	save.battle_speed = had
	await _close(screen)
