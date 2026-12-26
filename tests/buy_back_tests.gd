extends RefCounted
## A fallen hero is bought back once, one level lower. Part of tests/run_tests.gd.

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
	_test_levels()
	_test_offers()
	_test_twice()
	_test_merge()
	_test_save()
	_test_starter()
	save.saved_decks = decks
	state.end_run(false)


func _start() -> void:
	state.start_run(db.library.classes[&"warrior"], 21)
	state.gold = 100000
	state.pending_picks.clear()
	state.pending_level_ups.clear()
	state.act = 2 # Room on the bench.


func _hero(id: String, level: int, perks: int = 2) -> CardInstance:
	var hero := CardInstance.new(t.card(id), level)
	hero.part_level = level
	hero.origin = state.offered_origin(hero.data)
	for perk: PerkData in db.library.perks.values():
		if hero.perks.size() < perks and perk.passive:
			hero.perks.append(perk)
	state.deck.append(hero)
	return hero


func _die(hero: CardInstance) -> void:
	RunRewards.bury(state, [hero] as Array[CardInstance])


func _test_levels() -> void:
	for level: int in [3, 2, 1]:
		_start()
		var hero := _hero("aegis_01", level)
		var perks := hero.perks.duplicate()
		_die(hero)
		var back_level := maxi(level - 1, 1)
		var kept := perks.slice(0, 1) if level == 2 else perks
		var price: int = hero.data.get_shop_price() + state.rules.buy_back_level_price * (back_level - 1)
		t.check(state.buy_back_price(hero) == price, "level %d: price of level %d" % [level, back_level])
		var preview: CardInstance = state.returning_hero(hero)
		t.check(preview != hero and preview.level == back_level and preview.perks == kept and preview.bought_back,
				"level %d: preview" % level)
		t.check(hero.level == level and hero.perks == perks and not hero.bought_back and state.fallen == [hero],
				"level %d: the preview changes nothing" % level)
		var gold: int = state.gold
		state.buy_back(hero)
		t.check(hero.level == back_level and hero.part_level == back_level and hero.perks == kept and hero.bought_back
				and gold - state.gold == price, "level %d comes back as %d" % [level, back_level])
	_start()
	var single := _hero("aegis_01", 2, 1)
	_die(single)
	state.buy_back(single)
	t.check(single.level == 1 and single.perks.size() == 1, "the only perk stays")


func _test_offers() -> void:
	_start()
	var hero := _hero("aegis_01", 3)
	_die(hero)
	state.buy_back(hero)
	t.check(state.max_level_of(hero.data) == 2 and not state.can_acquire(hero.data), "top level 2")
	t.check(not state.raisable().has(hero), "no free level from a world boss")
	state.acquire(hero.data)
	state.level_hero(hero)
	t.check(hero.level == 2, "not by acquire or a level")
	var offered := false
	for i in 20:
		state.gold = 100000
		var offers: Dictionary = state.open_shop()
		offered = offered or offers["heroes"].has(hero.data) or state.open_pack(&"heroes").has(hero.data) \
				or state.reward_cards(4).has(hero.data)
	t.check(not offered, "not in shops, packs or rewards")


func _test_twice() -> void:
	_start()
	var hero := _hero("aegis_01", 3)
	_die(hero)
	t.check(not state.pending_picks[0]["gone"], "first death: for sale")
	state.pending_picks.clear()
	state.buy_back(hero)
	_die(hero)
	t.check(state.fallen == [hero] and state.pending_picks[0].get("gone", false), "second death: gone")
	t.check(not state.can_buy_back(hero) and state.buy_back(hero) == "" and state.open_shop()["fallen"].is_empty(),
			"second death: not for sale")
	t.check(not state.can_acquire(hero.data) and not state.open_pack(&"heroes").has(hero.data), "second death: nowhere offered")
	_start()
	var first := _hero("aegis_01", 2)
	_die(first)
	state.buy_back(first)
	state.pending_picks.clear()
	var other := _hero("pyroclast", 2)
	RunRewards.bury(state, [first, other] as Array[CardInstance])
	t.check(state.pending_picks[0]["back"] == other.data.display_name and state.open_shop()["fallen"] == [other], "one of two still for sale")


func _test_merge() -> void:
	for level: int in [1, 3]:
		_start()
		var keep := _hero("aegis_01", level)
		var other := _hero("pyroclast", 1)
		keep.origin = CardInstance.Origin.NATURE
		other.origin = CardInstance.Origin.MECH
		other.bought_back = true
		state.merges_left = 1 # A new run has none.
		var preview: CardInstance = state.merge_preview(keep, other)
		t.check(preview.bought_back and not keep.bought_back, "merge preview: level %d" % level)
		state.merge_heroes(keep, other)
		t.check(keep.bought_back and keep.level == level and state.max_level_of(keep.data) == 2,
				"merge: bought back, level %d stays" % level)


func _test_save() -> void:
	_start()
	var hero := _hero("aegis_01", 3)
	_die(hero)
	state.buy_back(hero)
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_buy_back_run.json"
	saver.checkpoint("map")
	var resumed: bool = saver.resume() == "map"
	var loaded: CardInstance = state.find_instance(hero.data)
	t.check(resumed and loaded != null and loaded.bought_back and loaded.level == 2, "saved and loaded")
	saver.clear()
	saver.file_path = file


func _test_starter() -> void:
	_start()
	var hero: CardInstance = state.heroes()[0]
	_die(hero)
	var taken: CardData = state.next_pick()["options"][0]
	state.take_pick(0)
	state.buy_back(hero)
	t.check(state.starter_levels.ids == [taken.id] and state.can_acquire(hero.data), "the old starter is an ordinary hero")
	state.acquire(hero.data)
	t.check(hero.level == 2 and state.starter_levels.bought_act == 0 and not state.can_acquire(hero.data),
			"and stops at level 2")
