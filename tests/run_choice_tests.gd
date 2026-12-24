extends RefCounted
## Choices known ahead on the map, why a pick comes, and buying fallen heroes back.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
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
	_test_choices()
	_test_why()
	_test_fallen()
	save.saved_decks = decks


func _start() -> void:
	state.start_run(db.library.classes[&"warrior"], 21)


## A hand-made map: [type, next nodes] per node, in floor order.
func _map(nodes: Array) -> void:
	state.map.clear()
	for spec: Array in nodes:
		var node := MapNode.new()
		node.index = state.map.size()
		node.type = spec[0]
		node.next.assign(spec[1])
		state.map.append(node)
	state.current_node = -1
	for i in state.map.size():
		state.map[i].floor_index = 0 if i < 2 else 1 + i


func _ids(choices: Dictionary, node: int) -> Array:
	return choices.get(node, []).map(func(c: Dictionary) -> StringName: return c["id"])


func _test_choices() -> void:
	_start()
	var pick_win: int = state.rules.hero_pick_wins[0]
	# Two starts, a fight and a shop, both lead to a fight, an elite and the boss.
	_map([[MapNode.Type.FIGHT, [2]], [MapNode.Type.SHOP, [2]], [MapNode.Type.FIGHT, [3]],
			[MapNode.Type.ELITE, [4]], [MapNode.Type.BOSS, []]])
	state.world_wins = pick_win - 2
	var rng_state: int = state.rng.state
	var choices: Dictionary = state.choices_ahead()
	t.check(choices[2][0] == {"id": &"hero", "sure": false, "win": pick_win}, "the pick depends on the path: %s" % [choices.get(2)])
	t.check(choices[3][0] == {"id": &"hero", "sure": false, "win": pick_win} and _ids(choices, 3).slice(1, 3) == [&"recruit", &"relic"], "or one fight later")
	t.check(not _ids(choices, 4).has(&"hero") and _ids(choices, 4).has(&"tile") and _ids(choices, 4).has(&"relic"), "no hero pick at a boss")
	t.check(choices[3].back() == {"id": &"reward", "sure": true, "count": state.rules.elite_reward_picks}
		and choices[0].back()["count"] == 1 and not choices.has(1), "rewards, and no choice at a shop")
	t.check(state.choices_ahead(0)[2][0] == {"id": &"hero", "sure": true, "win": pick_win} and not state.choices_ahead(0).has(1), "from one start: sure")
	t.check(state.choices_ahead(3) == choices, "a node that isn't available is ignored")
	t.check(state.wins_to_hero_pick() == 2, "two wins to go")
	state.world_wins = state.rules.hero_pick_wins.back()
	t.check(state.wins_to_hero_pick() == 0 and not _ids(state.choices_ahead(), 2).has(&"hero"), "already given")
	var hero := CardInstance.new(t.card("aegis_01"))
	state.fallen.append(hero)
	t.check(_ids(state.choices_ahead(), 1) == [&"fallen"], "a shop sells the fallen back")
	t.check(state.rng.state == rng_state and state.current_node == -1 and state.tile_offer.is_empty(), "nothing changes")


func _test_why() -> void:
	_start()
	var why := func() -> Array: return state.pending_picks.map(func(p: Dictionary) -> StringName: return p.get("why", &""))
	t.check(why.call() == [&"start", &"start"], "start picks")
	state.pending_picks.clear()
	state.rest_recruit()
	t.check(why.call() == [&"campfire"], "campfire recruit")
	state.pending_picks.clear()
	var dead := CardInstance.new(t.card("aegis_01"))
	state.deck.append(dead)
	state._bury([dead] as Array[CardInstance])
	t.check(why.call() == [&"fallen"] and state.pending_picks[0]["fallen"] == dead.data.display_name, "who fell")


func _test_fallen() -> void:
	_start()
	state.pending_picks.clear()
	var ids := ["aegis_01", "pyroclast", "briarwyn", "emberroot", "mosswarden"]
	var heroes: Array[CardInstance] = []
	for i in 4:
		var hero := CardInstance.new(t.card(ids[i]), i + 1)
		hero.origin = state.offered_origin(hero.data)
		state.deck.append(hero)
		heroes.append(hero)
	heroes[1].part = t.card(ids[4])
	heroes[1].wound = 0.4
	heroes[1].bond = BondData.TRUST
	var dead: Array[CardInstance] = [heroes[0], heroes[1]]
	state._bury(dead)
	t.check(state.fallen == dead and heroes[1].wound == 0.0 and heroes[1].level == 2 and heroes[1].bond == BondData.TRUST
		and not state.deck.has(heroes[1]), "the fallen are kept as they were")
	t.check(not state.can_acquire(heroes[0].data) and not state.can_acquire(t.card(ids[4])), "offered nowhere else")
	for i in 20:
		var offers: Dictionary = state.shop_offers()
		t.check(offers["fallen"] == [heroes[1], heroes[0]] and offers["heroes"].size() == maxi(state.rules.shop_heroes - 2, 0),
			"highest first, in place of new heroes")
		var cards: Array = offers["heroes"] + state.open_pack(&"heroes") + state.random_cards(8)
		t.check(not cards.has(heroes[0].data) and not cards.has(t.card(ids[4])), "never a fallen one")

	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_choice_run.json"
	saver.checkpoint("map")
	t.check(saver.resume() == "map" and state.fallen.size() == 2 and state.fallen[1].data == heroes[1].data
		and state.fallen[1].part == heroes[1].part and state.fallen[1].level == 2 and state.fallen[1].uid == heroes[1].uid
		and state.fallen[1].origin == heroes[1].origin, "the fallen survive a save")
	saver.clear()
	saver.file_path = file

	var back: CardInstance = state.fallen[1]
	var price: int = back.data.get_shop_price() + state.rules.buy_back_level_price
	t.check(state.buy_back_price(back) == price, "price grows with the level")
	state.gold = price - 1
	t.check(state.buy_back(back) == "" and state.fallen.size() == 2, "short of gold")
	state.gold = price
	t.check(state.can_buy_back(back) and state.buy_back(back).contains("bench") and state.gold == 0, "paid")
	t.check(state.deck.has(back) and state.bench().has(back) and state.fallen.size() == 1 and state.buy_back(back) == "", "back once")
	_start()
	t.check(state.fallen.is_empty(), "a new run has no fallen")
