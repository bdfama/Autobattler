extends RefCounted
## David's starter hero: one shop level per world. Part of tests/run_tests.gd.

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
	_test_one_per_world()
	_test_merged()
	_test_fallen()
	_test_lock()
	_test_save()
	_test_gwyn()
	save.saved_decks = decks
	state.end_run(false)


func _start(class_id: StringName = &"warrior", seed_value: int = 11) -> CardInstance:
	state.start_run(db.library.classes[class_id], seed_value)
	state.gold = 100000
	state.pending_picks.clear()
	state.pending_level_ups.clear()
	return state.heroes()[0] if class_id == &"warrior" else null


func _first(offers: Dictionary, card: CardData) -> bool:
	return not offers["heroes"].is_empty() and offers["heroes"][0] == card


## Neither packs, rewards nor random cards hold `card`.
func _nowhere_else(card: CardData) -> bool:
	var clean := true
	for i in 30:
		state.gold = 100000
		clean = clean and not state.open_pack(&"heroes").has(card) and not state.random_cards(5).has(card) \
				and not state.reward_cards(4).has(card)
	return clean


func _test_one_per_world() -> void:
	var hero := _start()
	var data := hero.data
	t.check(state.starter_levels.ids == [data.id] and state.starter_levels.bought_act == 0, "starter: noted, nothing taken")
	var every := true
	var others := false
	var offers: Dictionary = {}
	for i in 20:
		offers = state.open_shop()
		every = every and _first(offers, data) and offers["heroes"].size() == state.rules.shop_heroes \
				and offers["heroes"].count(data) == 1
		state.reroll_shop()
		offers = state.shop_offers(_typed(offers["heroes"]))
		every = every and _first(offers, data)
		others = others or state.find_instance(offers["heroes"][1]) == null
		state.leave_shop()
	t.check(every, "starter: in every shop of world 1, also after a reroll")
	t.check(others, "starter: the other place still shows new heroes")
	t.check(_nowhere_else(data), "starter: not in packs or rewards while due")

	offers = state.open_shop()
	state.acquire(data)
	t.check(hero.level == 2 and state.starter_levels.bought_act == 1 and not state.can_acquire(data), "starter: bought once")
	state.refresh_stock(offers, offers["relics"], {"heroes0": true})
	var gone: bool = not offers["heroes"].slice(1).has(data)
	for i in 10:
		state.reroll_shop()
		gone = gone and not state.shop_offers()["heroes"].has(data) and not state.open_shop()["heroes"].has(data)
	state.pending_next_act = true # The shop after the world boss.
	gone = gone and not state.open_shop()["heroes"].has(data)
	t.check(gone and _nowhere_else(data), "starter: gone for the rest of the world")

	state.leave_shop()
	t.check(state.act == 2 and _first(state.open_shop(), data), "starter: back in world 2")
	state.acquire(data)
	t.check(hero.level == 3 and not state.open_shop()["heroes"].has(data), "starter: level 3 in world 2")


func _typed(cards: Array) -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(cards)
	return list


func _test_merged() -> void:
	var hero := _start()
	var starter := hero.data
	var other: CardData = t.card("bloom_engine" if starter.id != &"bloom_engine" else "cryo_frame")
	# The starter is the half that leaves: the merged card is the other one.
	var offers: Dictionary = state.open_shop()
	var keep := CardInstance.new(other)
	keep.part = starter
	state.deck.erase(hero)
	state.deck.append(keep)
	state.refresh_stock(offers, offers["relics"], {})
	t.check(offers["heroes"].has(other) and not offers["heroes"].has(starter), "starter: merged in the shop, offered")
	t.check(_first(state.open_shop(), other) and _nowhere_else(other), "starter: a merged starter counts")
	state.acquire(other)
	t.check(state.starter_levels.bought_act == 1 and not state.open_shop()["heroes"].has(other), "starter: merged, once")


func _test_fallen() -> void:
	var hero := _start()
	var data := hero.data
	RunRewards.bury(state, [hero] as Array[CardInstance])
	var pick: Dictionary = state.next_pick()
	var taken: CardData = pick["options"][0]
	state.take_pick(0)
	t.check(state.starter_levels.ids == [taken.id] and state.starter_levels.bought_act == 0, "starter: the replacement is the starter")
	var offers: Dictionary = state.open_shop()
	t.check(_first(offers, taken) and offers["fallen"].has(hero) and not offers["heroes"].has(data),
			"starter: a place beside a fallen hero")
	for id: String in ["wildspark", "cryo_frame", "bloom_engine", "nullwing", "briarwyn"]:
		if state.fallen.size() < state.SHOP_FALLEN and not [data, taken].has(t.card(id)):
			state.fallen.append(CardInstance.new(t.card(id)))
	offers = state.open_shop()
	t.check(_first(offers, taken) and offers["fallen"].size() == state.SHOP_FALLEN - 1
			and offers["heroes"].size() == 1, "starter: one place with three fallen")
	state.buy_back(hero)
	state.starter_levels.bought_act = state.act
	t.check(state.can_acquire(data) and not state.can_acquire(taken), "starter: a bought back one is an ordinary hero")


func _test_lock() -> void:
	var data := _start().data
	var locked: Array[CardData] = []
	for card: CardData in db.reward_pool():
		if locked.size() < state.rules.shop_heroes and card.kind == CardData.Kind.HERO and card != data and state.can_acquire(card):
			locked.append(card)
	state.shop_kept = {"heroes": locked}
	t.check(state.open_shop()["heroes"] == locked, "starter: locked heroes are not dropped for it")
	t.check(_first(state.open_shop(), data), "starter: in the next shop")
	state.shop_kept = {"heroes": [locked[0], data] as Array[CardData]}
	var offers: Dictionary = state.open_shop()
	t.check(offers["heroes"] == [data, locked[0]], "starter: a locked starter stands first, once")


func _test_save() -> void:
	var data := _start().data
	state.acquire(data)
	state.enter_node(state.available_nodes()[0])
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_starter_run.json"
	state.rewards_done = true
	saver.checkpoint("shop")
	state.starter_levels = StarterLevels.new()
	t.check(saver.resume() == "shop" and state.starter_levels.ids == [data.id] and state.starter_levels.bought_act == 1,
			"starter: saved and loaded")
	saver.clear()
	saver.file_path = file


func _test_gwyn() -> void:
	_start(&"mage")
	state.open_shop()
	t.check(state.starter_levels.ids.is_empty() and state.starter_levels.due(state) == null, "starter: none for Gwyn")
