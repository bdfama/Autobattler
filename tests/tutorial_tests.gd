extends RefCounted
## The run side of the tutorial: its deck, the first shop, the gift, saving and unlocking.
## Part of tests/run_tests.gd.

const TEST_RUN := "user://test_tutorial_run.json"

var t: Object
var _save: Node
var _db: Node
var _run: Node


func _init(tests: Object) -> void:
	t = tests
	_save = t.root.get_node("SaveManager")
	_db = t.root.get_node("CardDB")
	_run = t.root.get_node("RunState")


func run() -> void:
	var path: String = _save.SAVE_PATH
	var had_save := FileAccess.file_exists(path)
	var before := FileAccess.get_file_as_bytes(path) if had_save else PackedByteArray()
	var run_path: String = RunSave.file_path
	RunSave.file_path = TEST_RUN
	var locks: bool = _save.ignore_locks
	var kept := [_save.unlocked_cards.duplicate(), _save.saved_decks.duplicate(true), _save.named_decks.duplicate(true),
			_save.spares.duplicate(), _save.tutorial_done]
	_save.ignore_locks = false
	_save.unlocked_cards = PackedStringArray()
	_save.saved_decks = {"warrior": PackedStringArray(["strike", "war_cry"])}
	_save.named_decks = {"warrior": [{"name": "Mine", "cards": ["strike"]}]}
	_test_start()
	_test_first_shop()
	_test_gift()
	_test_resume()
	_test_old_run()
	_test_done()
	_test_second_shop()
	_test_unlock()
	_run.end_run(false)
	RunSave.clear()
	RunSave.file_path = run_path
	_save.ignore_locks = locks
	_save.unlocked_cards = kept[0]
	_save.saved_decks = kept[1]
	_save.named_decks = kept[2]
	_save.spares = kept[3]
	_save.tutorial_done = kept[4]
	if had_save:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _card(id: StringName) -> CardData:
	return _db.get_card(id)


## A tutorial run standing in the shop after its first fight.
func _to_shop(seed_value: int) -> void:
	_run.start_tutorial(seed_value)
	_win_first()


func _win_first() -> void:
	_run.enter_node(_run.available_nodes()[0])
	_run.finish_battle("player", PlayerHp.to_points(_run.hp))
	_run.leave_rewards()


func _ids(offers: Dictionary) -> Array:
	var ids: Array = []
	for key: String in ["heroes", "gear", "cards", "relics"]:
		ids.append(offers[key].map(func(r: Resource) -> StringName: return r.id))
	return ids + [offers["packs"], offers["service"]]


func _neutral(offers: Dictionary) -> Array:
	return offers["relics"].filter(func(r: RelicData) -> bool: return r.element == CardData.Element.NEUTRAL)


func _test_start() -> void:
	var decks: Dictionary = _save.saved_decks.duplicate(true)
	var named: Dictionary = _save.named_decks.duplicate(true)
	_run.start_tutorial(5)
	var heroes: Array = _run.heroes().map(func(c: CardInstance) -> CardData: return c.data)
	t.check(_run.tutorial.on and _run.player_class.id == &"warrior", "tutorial: a warrior run with the guide on")
	t.check(heroes == [_card(&"cryo_frame")] and _run.reserve.is_empty(), "tutorial: Cryo-Frame is the only hero")
	t.check(_save.saved_decks == decks and _save.named_decks == named, "tutorial: saved and named decks untouched")
	_run.start_run(_db.get_class_data(&"warrior"), 5)
	t.check(not _run.tutorial.on, "tutorial: a normal run after it has the guide off")


func _test_first_shop() -> void:
	var sound := true
	for seed_value in range(1, 31):
		_to_shop(seed_value)
		var offers: Dictionary = _run.open_shop()
		var heroes: Array = offers["heroes"]
		var relics: Array = offers["relics"]
		sound = sound and heroes.count(_card(&"bloom_engine")) == 1 and heroes.size() <= _run.rules.shop_heroes \
				and relics.size() <= _run.rules.shop_relics and not _neutral(offers).is_empty() \
				and _neutral(offers)[0].id == _run.tutorial.relic_id and (relics.size() < 2 or relics[0] != relics[1]) \
				and heroes.all(func(c: CardData) -> bool: return heroes.count(c) == 1)
	t.check(sound, "tutorial: the first shop sells Bloom Engine and a neutral relic, once, in the usual places")


func _test_gift() -> void:
	_to_shop(7)
	_run.gold = 0
	var offers: Dictionary = _run.open_shop()
	var price: int = _card(&"bloom_engine").get_shop_price() + _run.relic_price(_neutral(offers)[0])
	t.check(_run.gold == price and _run.tutorial.gift == price, "tutorial: the gift covers both prices")
	_run.gold = 0
	_run.open_shop()
	t.check(_run.gold == 0 and _run.tutorial.gift == price, "tutorial: no second gift")
	_to_shop(7)
	_run.gold = 100000
	_run.open_shop()
	t.check(_run.gold == 100000 and _run.tutorial.gift == 0, "tutorial: no gift with enough gold")


func _test_resume() -> void:
	_to_shop(9)
	_run.gold = 1
	_run.tutorial.mark(&"map")
	RunSave.checkpoint("shop")
	var first := _ids(_run.open_shop())
	var gold: int = _run.gold
	var gift: int = _run.tutorial.gift
	t.check(RunSave.resume() == "shop" and _run.tutorial.on and _run.tutorial.has_seen(&"map") and _run.gold == 1,
			"tutorial: a checkpoint keeps the guide and its place")
	t.check(_ids(_run.open_shop()) == first and _run.gold == gold and _run.tutorial.gift == gift and gift > 0,
			"tutorial: same offers and the same gift after resume")


func _test_old_run() -> void:
	_run.start_run(_db.get_class_data(&"warrior"), 11)
	t.check(not _run.tutorial.on, "tutorial: off in a normal run")
	RunSave.checkpoint("map")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_RUN))
	data["state"].erase("tutorial")
	FileAccess.open(TEST_RUN, FileAccess.WRITE).store_string(JSON.stringify(data))
	_run.start_tutorial(11)
	t.check(RunSave.resume() == "map" and _run.tutorial != null and not _run.tutorial.on,
			"tutorial: a save without it loads as off")


func _test_done() -> void:
	_save.tutorial_done = false
	_run.start_tutorial(13)
	_run.tutorial.stop()
	_save.tutorial_done = false
	_save.load_game()
	_save.ignore_locks = false
	t.check(not _run.tutorial.on and _run.active and _save.tutorial_done, "tutorial: stop saves tutorial_done, the run goes on")


func _test_second_shop() -> void:
	_to_shop(15)
	_run.open_shop()
	_run.leave_shop()
	_win_first()
	_run.gold = 0
	RunSave.checkpoint("shop")
	var guided := _ids(_run.open_shop())
	var gold: int = _run.gold
	RunSave.resume()
	_run.tutorial.on = false
	t.check(gold == 0 and _ids(_run.open_shop()) == guided, "tutorial: the second shop is a normal one")


func _test_unlock() -> void:
	var hero := _card(&"bloom_engine")
	_to_shop(17)
	_run.open_shop()
	t.check(_run.spend_gold(hero.get_shop_price()), "tutorial: Bloom Engine can be paid")
	_run.acquire(hero)
	t.check(not _save.is_card_unlocked(hero), "tutorial: Bloom Engine is locked until the world is survived")
	for node: MapNode in _run.map:
		if node.type == MapNode.Type.BOSS and node.floor_index == _run.act_floors() - 1:
			_run.current_node = node.index
	_run.finish_battle("player", PlayerHp.to_points(_run.hp))
	t.check(_save.is_card_unlocked(hero), "tutorial: and unlocked after the world")
