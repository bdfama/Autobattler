extends RefCounted
## Items exist once per run and a hero holds one Legendary (ItemRules).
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
	_test_one_legendary()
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
		t.check(data.rarity == CardData.Rarity.LEGENDARY and db.reward_pool().has(data) == save.is_card_unlocked(data) \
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


func _test_one_legendary() -> void:
	_start()
	var heroes: Array = db.reward_pool().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)
	for card: CardData in heroes:
		if state.heroes().size() >= 2:
			break
		state.acquire(card)
	var a: CardInstance = state.heroes()[0]
	var b: CardInstance = state.heroes()[1]
	a.level = 3
	b.level = 3
	var one := _take(&"trinity")
	var two := _take(&"storm_coil")
	var plain := _take(&"iron_body")
	t.check(state.equip(one, a), "legendary: the first one goes on")
	t.check(state.gear_refusal(two, a).contains("Legendary") and not state.equip(two, a), "legendary: a second one is refused")
	t.check(state.equip(two, a, 0) and state.holder_of(one) == null, "legendary: it can replace the first")
	state.equip(plain, a)
	state.equip(one, b)
	t.check(state.gear_refusal(plain, b, 0) != "" and not state.equip(plain, b, 0),
			"legendary: a swap may not give a hero a second one")
	t.check(state.holder_of(plain) == a and state.holder_of(one) == b, "legendary: the refused swap moves nothing")
	a.items.append(one)
	b.items.erase(one)
	ItemRules.settle(state.heroes())
	t.check(a.items.has(two) and not a.items.has(one) and state.bag().has(one), "legendary: an old save sends the second to the bag")
