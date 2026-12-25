extends RefCounted
## The screens where you choose: the free cards grouped by kind, why a pick comes, buying fallen heroes
## back, and nothing about hearts while they are off. Part of tests/run_tests.gd.

var t ## The test run: check() and root.
var state: Node
var db: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")


func run() -> void:
	var save: Node = t.root.get_node("SaveManager")
	var decks: Dictionary = save.saved_decks.duplicate()
	save.saved_decks.clear()
	var hearts: bool = state.rules.hearts_enabled
	state.rules.hearts_enabled = false
	await _test_groups()
	await _test_reasons()
	await _test_buy_back()
	await _test_no_hearts()
	state.rules.hearts_enabled = hearts
	save.saved_decks = decks


func _start(type: MapNode.Type) -> void:
	state.start_run(db.library.classes[&"warrior"], 21)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()
	state.current_node = 0
	state.map[0].type = type


func _open(scene: String) -> Control:
	var screen: Control = load("res://scenes/screens/%s.tscn" % scene).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _text(node: Node, child: String) -> String:
	var label := node.find_child(child, true, false) as Label
	return label.text if label != null else ""


## A made-up card of a kind, so the test does not depend on the content.
func _card(kind: CardData.Kind) -> CardData:
	var card := CardData.new()
	card.id = StringName("choice_%d" % kind)
	card.display_name = "Choice %d" % kind
	card.kind = kind
	return card


func _test_groups() -> void:
	_start(MapNode.Type.ELITE)
	var cards: Array[CardData] = [_card(CardData.Kind.SPELL), _card(CardData.Kind.SKILL), _card(CardData.Kind.ITEM)]
	var offer := {"kind": &"card", "options": cards.duplicate(), "picks": 2}
	var screen := FreeChoice.new().setup(offer, 2, func(_card: Resource) -> void: pass)
	t.root.add_child(screen)
	await t.process_frame
	var skills := screen.find_child("Group_skills", true, false)
	var deck := screen.find_child("Group_cards", true, false)
	t.check(skills != null and deck != null and screen.find_child("Group_totems", true, false) == null, "two groups, no empty one")
	t.check(skills.find_child("Reward_%s" % cards[1].id, true, false) != null \
			and skills.find_child("Reward_%s" % cards[2].id, true, false) != null \
			and deck.find_child("Reward_%s" % cards[0].id, true, false) != null, "every card in its group")
	t.check(_text(skills, "Sign") == "Items" and _text(deck, "Sign") == "Deck cards", "the signs")
	t.check(_text(screen, "Title") == "Choose 2 cards", "how many")
	(offer["options"] as Array).erase(cards[2])
	offer["picks"] = 1
	screen.refresh()
	await t.process_frame
	t.check(_text(screen.find_child("Group_skills", true, false), "Sign") == "Items" \
			and _text(screen, "Title") == "Choose 1 more", "one left")
	var popups: GDScript = load("res://scripts/ui/offer_popup.gd")
	t.check(popups.kind_word(cards[1]) == "Item" and popups.kind_word(cards[0]) == "Deck card" \
			and popups.kind_word(cards[2]) == "Item", "the words for the kinds")
	screen.free()


func _test_reasons() -> void:
	_start(MapNode.Type.FIGHT)
	var host := Control.new()
	t.root.add_child(host)
	var picks: GDScript = load("res://scripts/ui/pick_screen.gd")
	var places := "A new slot, and a new hero joins"
	state.reserve.append(t.card("iron_body")) # An item pick rolls from the reserve.
	for case: Array in [[&"deck_hero", &"start", "Select hero", "Pick your second hero"],
			[&"deck_skill", &"start", "Select skill", "Your first skill: it goes in a hero's slot"],
			[&"deck_hero", &"places", "Select hero", places],
			[&"deck_hero", &"boss", "Select hero", "World 1 cleared: a new slot, and a new hero joins"],
			[&"deck_spell", &"places", "Select spell", "An extra spell for your deck"],
			[&"deck_spell", &"boss", "Select spell", "World 1 cleared: an extra spell, and room to merge one more"],
			[&"deck_hero", &"fallen", "Select hero", "Bo fell: choose who takes the place"],
			[&"recruit", &"elite", "Recruit hero", "Epic defeated: a hero wants to join you"],
			[&"recruit", &"campfire", "Recruit hero", "Around the campfire: a hero wants to join you"],
			[&"recruit", &"", "Recruit hero", ""]]:
		state.pending_picks.clear()
		state._queue_pick(case[0], case[1])
		state.pending_picks[0]["fallen"] = "Bo"
		var screen: Control = picks.open_pick(host)
		t.check(screen != null and _text(screen, "Title") == case[2] and _text(screen, "Why") == case[3], "pick: %s" % case[3])
		t.check((screen.find_child("BuyBack", true, false) != null) == (case[1] == &"fallen"), "buying back is only said after a death")
		t.check((screen.find_child("SkipPick", true, false) != null) == (case[0] in [&"recruit", &"deck_spell"]), "what can be skipped")
		t.check(screen.find_child("Count", true, false) == null, "one choice needs no count")
		screen.free()
	state.pending_picks.clear()
	state._queue_pick(&"deck_hero", &"start")
	state._queue_pick(&"deck_hero", &"start")
	var first: Control = picks.open_pick(host)
	t.check(_text(first, "Why") == "Pick your first hero", "of two hero picks the first says so")
	first.free()
	state.pending_picks.clear()
	state._queue_pick(&"recruit", &"campfire")
	state._queue_pick(&"deck_skill", &"start")
	var two: Control = picks.open_pick(host)
	t.check(_text(two, "Count") == "Choice 1 of 2", "two wait")
	host.free()
	state.pending_picks.clear()


func _test_buy_back() -> void:
	_start(MapNode.Type.SHOP)
	var hero: CardInstance = state.heroes()[0]
	hero.level = 2
	var dead: Array[CardInstance] = [hero]
	state._bury(dead)
	state.pending_picks.clear()
	state.gold = 999
	var shop := await _open("shop")
	var place := shop.find_child("Offer_fallen_0", true, false)
	t.check(place != null and place.find_child("Fallen", true, false) != null, "the fallen hero is for sale")
	t.check(_text(place, "Value") == str(state.buy_back_price(hero)), "at its price")
	shop._reroll()
	await t.process_frame
	place = shop.find_child("Offer_fallen_0", true, false)
	t.check(place != null and place.find_child("Tile", true, false) == null and shop._offers["fallen"] == [hero], "it stays after a reroll")
	shop._open_fallen(0)
	var buy := shop.find_child("Buy", true, false) as Button
	t.check(buy != null, "the close-up sells it")
	var gold: int = state.gold
	var price: int = state.buy_back_price(hero)
	buy.pressed.emit()
	await t.process_frame
	t.check(state.deck.has(hero) and hero.level == 2 and state.gold == gold - price, "bought back as it was")
	shop._build()
	t.check(shop.find_child("Offer_fallen_0", true, false).find_child("Sold", true, false) != null, "stays sold")
	shop.free()


func _test_no_hearts() -> void:
	_start(MapNode.Type.REST)
	var hero: CardInstance = state.heroes()[0]
	hero.bond = 3
	var rest := await _open("rest")
	t.check(rest.find_child("CampTalk", true, false) == null and rest.find_children("Talk_*", "", true, false).is_empty(), "no talk at the fire")
	var team: Control = load("res://scripts/ui/team_screen.gd").open(rest)
	await t.process_frame
	t.check(team != null and team.find_child("Hearts", true, false) == null, "no hearts in the team")
	rest.free()
	state.map[0].type = MapNode.Type.ELITE
	state.last_bond_gains.assign([hero])
	var reward := await _open("reward")
	t.check(reward.find_child("BondGains", true, false) == null, "no hearts after a fight")
	state.last_bond_gains.clear()
	reward.free()
