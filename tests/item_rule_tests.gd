extends RefCounted
## Items exist once per run and a hero may wear several Legendaries (ItemRules).
## Part of tests/run_tests.gd.

const NEW_ITEMS: Array[StringName] = [&"trinity", &"thornheart", &"mirror_bulwark", &"longwatch_rail"]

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
	_test_once()
	_test_offers()
	_test_several_legendaries()
	save.saved_decks = decks
	state.end_run(false)


func _start() -> void:
	state.start_run(db.library.classes[&"warrior"], 31)
	state.gold = 100000


func _item(id: StringName) -> CardData:
	return db.library.cards[id]


func _copies(data: CardData) -> Array:
	return state.deck.filter(func(c: CardInstance) -> bool: return c.data == data or c.part == data)


func _take(id: StringName) -> CardInstance:
	state.acquire(_item(id))
	return _copies(_item(id))[0]


func _test_once() -> void:
	_start()
	for id in NEW_ITEMS:
		var data := _item(id)
		t.check(data.rarity == CardData.Rarity.LEGENDARY and db.reward_pool().has(data) \
				and data.in_reward_pool and data.unlocked_by_default == _item(&"storm_coil").unlocked_by_default,
				"items: %s is found like other Legendaries" % id)
	var data := _item(&"iron_body")
	var item := _take(&"iron_body")
	state.acquire(data)
	t.check(_copies(data).size() == 1 and item.level == 1, "items: a second copy is not taken and does not level")
	t.check(not state.can_acquire(data), "items: an owned item can't be acquired")


func _test_offers() -> void:
	_start()
	for card: CardData in db.reward_pool().filter(func(c: CardData) -> bool: return c.is_gear()):
		if card != _item(&"trinity"):
			state.reserve.append(card)
	var owned: Array[CardData] = []
	for card: CardData in state.reserve.filter(func(c: CardData) -> bool: return c.is_gear()).slice(0, 5):
		state.acquire(card)
		owned.append(card)
	var sound := not owned.is_empty()
	var shown: Array[CardData] = []
	for i in 40:
		var gear: Array = state.shop_offers(shown)["gear"]
		sound = sound and not gear.any(owned.has) and (gear.size() < 2 or gear[0] != gear[1])
		shown.assign(gear)
	t.check(sound, "items: shop and rerolls never hold an owned or double item")
	state.shop_kept = {"gear": [owned[0]] as Array[CardData]}
	t.check(not state.open_shop()["gear"].has(owned[0]), "items: a locked offer goes once owned")
	for card: CardData in db.reward_pool().filter(func(c: CardData) -> bool: return c.is_gear()):
		state.acquire(card)
	t.check(state.shop_offers()["gear"].is_empty(), "items: nothing left to sell when you own them all")


func _test_several_legendaries() -> void:
	_start()
	var hero: CardInstance = state.heroes()[0]
	hero.level = 3
	var items: Array = NEW_ITEMS.slice(0, hero.item_slots()).map(_take)
	t.check(items.size() >= 2, "legendary: room for %d" % items.size())
	for item: CardInstance in items:
		t.check(state.gear_refusal(item, hero) == "" and state.equip(item, hero), "legendary: %s goes on too" % item.data.id)
	t.check(items.all(func(item: CardInstance) -> bool: return hero.items.has(item)), "legendary: one hero wears them all")
