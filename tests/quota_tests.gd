extends RefCounted
## Fair rarity: every world offers its quota of Rare, Epic and Legendary (RarityQuota).
## Part of tests/run_tests.gd.

const TIERS: Array[CardData.Rarity] = [CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]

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
	var decks: Dictionary = save.saved_decks.duplicate()
	save.saved_decks.clear()
	_test_worlds()
	_test_rerolls()
	_test_nothing_left()
	_test_save()
	save.saved_decks = decks
	state.end_run(false)


func _start(seed_value: int) -> void:
	state.start_run(db.library.classes[&"warrior"], seed_value)
	state.gold = 100000
	state.pending_picks.clear()


## One won fight and its shop; `rerolls` draws new offers that often.
func _fight(rerolls: int = 0) -> void:
	state.enter_node(state.available_nodes()[0])
	state.finish_battle("player", PlayerHp.to_points(state.hp))
	state.open_rewards()
	state.leave_rewards()
	var offers: Dictionary = state.open_shop()
	for i in rerolls:
		state.reroll_shop()
		offers = state.shop_offers(offers["cards"] + offers["gear"])
		state.shop_relics()
	state.pending_picks.clear()
	state.card_raise = false
	state.leave_shop()


## What the quota holds after `worlds` worlds, per tier of TIERS.
func _due(worlds: int) -> Array:
	return TIERS.map(func(tier: CardData.Rarity) -> int:
		var total := 0
		for world in range(1, worlds + 1):
			total += state.rules.quota_of(world, tier)
		return total)


func _given() -> Array:
	return TIERS.map(func(tier: CardData.Rarity) -> int: return int(state.quota.given.get(tier, 0)))


## Every tier within `slack` of what is due after `worlds` worlds.
func _near(worlds: int, slack: int) -> bool:
	var due := _due(worlds)
	var given := _given()
	return range(3).all(func(i: int) -> bool: return absi(given[i] - due[i]) <= slack)


func _test_worlds() -> void:
	for seed_value in range(1, 13):
		_start(seed_value)
		for world in range(1, state.rules.worlds_per_run + 1):
			for i in state.rules.map_floors:
				_fight()
			t.check(_near(world, 1), "quota: seed %d world %d given %s, due %s" % [seed_value, world, _given(), _due(world)])


func _test_rerolls() -> void:
	_start(5)
	for i in state.rules.map_floors:
		_fight(10)
	var due := _due(1)
	var given := _given()
	# Legendary and Epic never pass the quota; Rare only when a section has nothing lower.
	t.check(range(3).all(func(i: int) -> bool: return given[i] <= due[i] + 1),
			"quota: rerolls don't farm: %s, due %s" % [given, due])


func _test_nothing_left() -> void:
	_start(9)
	state.enter_node(state.available_nodes()[0])
	var legends: Array = db.all_relics().filter(func(r: RelicData) -> bool: return r.rarity == CardData.Rarity.LEGENDARY)
	state.relics.append_array(legends)
	for i in 20:
		var offers: Array[RelicData] = state.random_relics(2)
		t.check(offers.size() == 2 and offers.all(func(r: RelicData) -> bool: return not legends.has(r)),
				"quota: a tier with nothing left is skipped")


func _test_save() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var path: String = saver.file_path
	saver.file_path = "user://quota_test_run.json"
	_start(3)
	_fight()
	state.enter_node(state.available_nodes()[0])
	state.rewards_done = true
	saver.checkpoint("shop")
	var first: Array[CardData] = state.random_cards(8)
	var given := _given()
	t.check(saver.resume() == "shop" and state.random_cards(8) == first and _given() == given,
			"quota: the same offers after resume")
	# A run saved before the quota owes nothing for the worlds behind it.
	_start(3)
	for i in state.rules.map_floors:
		_fight()
	state.quota = RarityQuota.new()
	state.random_cards(8)
	t.check(_near(1, 2), "quota: an old save starts level: %s" % [_given()])
	saver.clear()
	saver.file_path = path
