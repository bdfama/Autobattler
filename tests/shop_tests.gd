extends RefCounted
## The shop after every fight: maps without shops, screen order, locking offers, gear only in shops.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var state: Node
var db: Node
var save: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")
	save = t.root.get_node("SaveManager")


func run() -> void:
	var decks: Dictionary = save.saved_decks.duplicate()
	save.saved_decks.clear()
	_test_maps()
	_test_screen_order()
	_test_lock()
	_test_lock_save()
	_test_rewards()
	_test_own_gear()
	save.saved_decks = decks
	state.end_run(false)


func _start(class_id: StringName = &"warrior", seed_value: int = 31) -> void:
	state.start_run(db.library.classes[class_id], seed_value)
	state.gold = 100000


func _test_maps() -> void:
	_start()
	var shops := 0
	var unhealed := 0
	var far := 0
	var heals: Array = [MapNode.Type.REST, MapNode.Type.WELL]
	var pre_boss: int = state.rules.map_floors - 2
	for s in range(1, 201):
		state.rng.seed = s
		state._generate_map()
		for node: MapNode in state.map:
			shops += int(node.type == MapNode.Type.SHOP)
			var ahead := func(depth: int) -> bool:
				return state._nodes_ahead(node, depth).any(func(n: MapNode) -> bool: return heals.has(n.type))
			if node.floor_index == 0:
				unhealed += int(not ahead.call(pre_boss - 1))
			if node.floor_index < pre_boss:
				far += int(not ahead.call(state.SERVICE_REACH))
	t.check(shops == 0, "shop: new maps hold no shop")
	t.check(unhealed == 0 and far == 0, "shop: a heal from every start and always one near (%d, %d)" % [unhealed, far])


func _test_screen_order() -> void:
	_start()
	t.check(state.after_reward() == "map", "shop: none before the first place")
	var node: MapNode = state.map[state.available_nodes()[0]]
	state.enter_node(node.index)
	for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
		node.type = type
		t.check(state.after_reward() == "shop", "shop: after %s" % MapNode.Type.keys()[type])
	node.type = MapNode.Type.TREASURE
	t.check(state.after_reward() == "map", "shop: none after treasure")
	node.type = MapNode.Type.SHOP
	t.check(state.enter_node(node.index) == "shop", "shop: an old save's shop node still opens")
	node.type = MapNode.Type.BOSS
	state.pending_next_act = true
	var act: int = state.act
	t.check(state.after_reward() == "shop", "shop: also before the next world")
	state.shop_locked = true
	state.leave_shop({"cards": [t.card("fireball")]})
	t.check(state.act == act + 1 and not state.pending_next_act and state.current_node == -1,
			"shop: leaving starts the next world")
	t.check(state.shop_kept["cards"] == [t.card("fireball")], "shop: a lock survives the new world")


## What is left of `offers` after buying the first of every section.
func _unsold(offers: Dictionary) -> Dictionary:
	var rest := {"pack": offers["pack"]}
	for key: String in ["heroes", "gear", "cards", "relics"]:
		rest[key] = offers[key].slice(1)
	return rest


func _full(offers: Dictionary) -> bool:
	var rules: GameRules = state.rules
	var all: Array = offers["heroes"] + offers["gear"] + offers["cards"] + offers["relics"]
	return offers["heroes"].size() == rules.shop_heroes and offers["gear"].size() == rules.shop_gear \
			and offers["cards"].size() == rules.shop_cards and offers["relics"].size() == rules.shop_relics \
			and all.all(func(o: Resource) -> bool: return all.count(o) == 1)


func _test_lock() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		_start(class_id)
		var kept := true
		var full := true
		for i in 30:
			var offers: Dictionary = state.open_shop()
			var unsold := _unsold(offers)
			state.shop_locked = true
			state.leave_shop(unsold)
			var next: Dictionary = state.open_shop()
			for key: String in ["heroes", "gear", "cards", "relics"]:
				kept = kept and unsold[key].all(func(o: Resource) -> bool: return next[key].has(o))
			kept = kept and next["pack"] == offers["pack"] and not state.shop_locked and state.shop_kept.is_empty()
			full = full and next["cards"].size() == state.rules.shop_cards and next["relics"].size() == state.rules.shop_relics \
					and (class_id == &"mage" or _full(next))
			state.leave_shop(_unsold(next))
			full = full and state.shop_kept.is_empty()
		t.check(kept, "shop: %s a lock keeps what is unsold, once" % class_id)
		t.check(full, "shop: %s sold places are filled with other offers, no lock keeps nothing" % class_id)

	_start()
	var first: Dictionary = state.open_shop()
	state.leave_shop(first)
	var changed := false
	for i in 5:
		changed = changed or state.open_shop()["cards"] != first["cards"]
	t.check(changed, "shop: without a lock the offers are new")
	state.shop_locked = true
	t.check(state.reroll_shop() and not state.shop_locked, "shop: a reroll unlocks")
	state.gold = 0
	state.shop_locked = true
	t.check(not state.reroll_shop() and state.shop_locked, "shop: a refused reroll does not")
	state.end_run(false)
	t.check(not state.shop_locked and state.shop_kept.is_empty(), "shop: the lock ends with the run")


func _test_lock_save() -> void:
	_start()
	var unsold := _unsold(state.open_shop())
	state.shop_locked = true
	state.leave_shop(unsold)
	state.shop_locked = true
	state.enter_node(state.available_nodes()[0])
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_shop_run.json"
	saver.checkpoint("shop")
	var kept: Dictionary = state.shop_kept.duplicate(true)
	var offers: Dictionary = state.open_shop()
	state.shop_locked = false
	t.check(saver.resume() == "shop" and state.shop_locked and state.shop_kept == kept, "shop: the lock survives a save")
	t.check(state.open_shop() == offers, "shop: the same offers after resume")
	saver.clear()
	saver.file_path = file


func _test_rewards() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		_start(class_id)
		var node: MapNode = state.map[state.available_nodes()[0]]
		state.enter_node(node.index)
		var gear := 0
		var short := 0
		for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
			node.type = type
			for i in 40:
				var cards: Array[CardData] = state.reward_cards(4)
				short += int(cards.size() != 4)
				gear += cards.filter(func(c: CardData) -> bool: return not (c.is_castable() or c.is_totem())).size()
		t.check(gear == 0 and short == 0, "shop: %s rewards hold deck cards only (%d, %d short)" % [class_id, gear, short])


func _test_own_gear() -> void:
	_start()
	var own: Array = state.reserve.filter(func(c: CardData) -> bool: return c.is_gear())
	t.check(not own.is_empty() and state.rules.shop_gear == 2, "shop: the deck has skills waiting")
	var sound := true
	for i in 30:
		var gear: Array = state.shop_offers()["gear"]
		sound = sound and gear.size() == 2 and own.has(gear[0]) and gear[0] != gear[1]
	t.check(sound, "shop: one of your own skills first")
	var bought: CardData = state.shop_offers()["gear"][0]
	state.acquire(bought)
	t.check(not state.reserve.has(bought), "shop: buying it takes it out of the reserve")
