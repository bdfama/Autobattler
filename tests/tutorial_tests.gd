extends RefCounted
## The run side of the tutorial: its fixed world 1, shops and required buys, merge, saving and unlocking.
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
			_save.spares.duplicate(), _save.tutorial_done, _save.achievements.duplicate()]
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
	var relics: bool = _db.rules.start_relic_enabled
	_db.rules.start_relic_enabled = true
	_test_same_world()
	_db.rules.start_relic_enabled = relics
	_test_ids()
	_test_draw_order()
	_test_recipe_card()
	_test_required()
	_test_reroll()
	_test_merge()
	_test_achievement()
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
	_save.achievements = kept[5]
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
	_run.open_shop()
	var price: int = _card(&"bloom_engine").get_shop_price()
	t.check(_run.gold == price and _run.tutorial.gift == price, "tutorial: the gift covers Bloom Engine")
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
	t.check(_run.tutorial.world_seed == 9 and _run.tutorial.required(_run).is_empty(),
			"tutorial: and the seed of world 2")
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


## To the shop after the Epic, Bloom Engine bought in the first one and merged; `keep_bloom` picks
## the hero that stays.
func _to_second_shop(keep_bloom: bool = true) -> void:
	_to_shop(15)
	_run.open_shop()
	_buy(_run.tutorial.required(_run)[0])
	_run.leave_shop()
	_run.enter_node(_run.available_nodes()[0])
	var pair: Array = _run.tutorial.merge_pair(_run)
	_run.merge_heroes(pair[0 if keep_bloom else 1], pair[1 if keep_bloom else 0])
	_run.finish_battle("player", PlayerHp.to_points(_run.hp))
	_run.leave_rewards()


func _buy(thing: Resource) -> void:
	if thing is RelicData:
		_run.spend_gold(_run.relic_price(thing))
		_run.add_relic(thing)
	else:
		_run.spend_gold((thing as CardData).get_shop_price())
		_run.acquire(thing)


func _test_second_shop() -> void:
	for keep_bloom: bool in [true, false]:
		var kept := _card(&"bloom_engine" if keep_bloom else &"cryo_frame")
		_to_second_shop(keep_bloom)
		_run.gold = 0
		var offers: Dictionary = _run.open_shop()
		var needed: Array = _run.tutorial.required(_run)
		t.check(needed.size() == 2 and needed[0] == kept and needed[1].id == &"tidal_pearl" and offers["heroes"][0] == kept
				and offers["relics"].has(needed[1]) and _run.gold == kept.get_shop_price() + _run.relic_price(needed[1]),
				"tutorial: shop 2 asks for %s's card and the relic, paid for" % kept.id)
		for thing: Resource in needed:
			_buy(thing)
		var merged: CardInstance = _run.heroes()[0]
		t.check(merged.level == 2 and merged.part != null and _run.tutorial.required(_run).is_empty()
				and _run.tutorial.leave_refusal(_run) == "", "tutorial: the merged %s is level 2" % kept.id)
		var entry: Dictionary = _run.pending_level_ups.filter(func(e: Dictionary) -> bool: return e.has("merged"))[0]
		t.check(entry["options"].map(func(p: PerkData) -> StringName: return p.id) == TutorialPlan.MERGED_PERKS,
				"tutorial: fixed level 2 choices")


## Everything world 1 shows, for _test_same_world().
func _world(seed_value: int) -> Array:
	_run.start_tutorial(seed_value)
	var seen: Array = [_run.seed_value, _run.boss_ids, _run.bans.duplicate(true), _run.player_skills]
	for node: MapNode in _run.map:
		seen.append([node.encounter.id, node.opening.id if node.opening != null else &""])
	var pick: Dictionary = _run.next_pick()
	seen.append(pick["options"].map(func(r: RelicData) -> Array:
		return [r.id, _run.start_relic_cards(r).map(func(c: CardData) -> StringName: return c.id)]))
	seen.append(_run.start_relic_rerolls_left())
	seen.append(_run.pending_level_ups[0]["options"].map(func(p: PerkData) -> StringName: return p.id))
	_run.take_pick(0)
	_run.enter_node(0)
	var fight: FightDeck = _run.fight_deck()
	seen.append((fight.hand + fight.pile).map(func(c: CardInstance) -> StringName: return c.data.id))
	_run.finish_battle("player", PlayerHp.to_points(_run.hp))
	seen.append(_run.open_rewards()[0]["options"].map(func(c: CardData) -> StringName: return c.id))
	_run.leave_rewards()
	seen.append(_ids(_run.open_shop()).slice(0, 5))
	return seen


func _test_same_world() -> void:
	var first := _world(3)
	var kept := [_save.last_boss, _save.last_start_relics.duplicate(), _save.unlocked_cards.duplicate()]
	_save.last_boss = &"first_champion"
	_save.last_start_relics.assign([&"iron_heart", &"thorn_crown"])
	_save.unlocked_cards = PackedStringArray(["bloom_engine", "inferno"])
	var other := _world(99)
	_save.last_boss = kept[0]
	_save.last_start_relics.assign(kept[1])
	_save.unlocked_cards = kept[2]
	t.check(first == other, "tutorial: world 1 is the same for every seed and save")
	t.check(_run.final_boss_id != TutorialPlan.BOSS, "tutorial: its boss is not the final one again")
	_to_shop(3)
	_run.open_shop()
	_run.tutorial.stop()
	_run.start_next_act()
	t.check(_run.seed_value == 3, "tutorial: world 2 runs on the given seed")


func _test_ids() -> void:
	var lib: Object = _db.library
	var cards: Array = TutorialPlan.REWARDS.duplicate()
	var relics: Array = TutorialPlan.BOSS_RELICS + TutorialPlan.START_RELICS.keys()
	for pair: Array in TutorialPlan.START_RELICS.values():
		cards.append_array(pair)
	for shop: Dictionary in TutorialPlan.SHOPS:
		cards.append_array(shop["heroes"] + shop["gear"] + shop["cards"])
		relics.append_array(shop["relics"])
	for order: Array in TutorialPlan.DRAW_ORDER:
		cards.append_array(order)
	var encounters: Array = TutorialPlan.ENCOUNTERS + TutorialPlan.OPENINGS.filter(func(id: StringName) -> bool: return id != &"")
	var perks: Array = TutorialPlan.START_PERKS + TutorialPlan.MERGED_PERKS + TutorialPlan.MERGED_PASSIVES + [TutorialPlan.SHOP_HERO_PERK]
	var missing: Array = cards.filter(func(id: StringName) -> bool: return not lib.cards.has(id) or lib.cards[id].shelved)
	missing += relics.filter(func(id: StringName) -> bool: return not lib.relics.has(id))
	missing += encounters.filter(func(id: StringName) -> bool: return not lib.encounters.has(id))
	missing += perks.filter(func(id: StringName) -> bool: return not lib.perks.has(id))
	t.check(missing.is_empty() and lib.bans.has(TutorialPlan.BAN) and lib.recipes.has(TutorialPlan.RECIPE),
			"tutorial: every planned id exists %s" % [missing])


func _test_draw_order() -> void:
	_run.start_tutorial(4)
	_run.next_pick()
	_run.take_pick(0)
	_run.enter_node(0)
	var fight: FightDeck = _run.fight_deck()
	var hand: Array = fight.hand.map(func(c: CardInstance) -> StringName: return c.data.id)
	t.check(hand == [&"fire_strike", &"water_strike", &"fire_strike", &"tidal_guard", &"strike"],
			"tutorial: the first hand is planned %s" % [hand])
	t.check(fight.pile.back().data.id == TutorialPlan.CARD_FOR_YOU and fight.pile.size() + hand.size() == _run.draw_pile().size(),
			"tutorial: and the rest of the pile")


func _test_recipe_card() -> void:
	_run.start_tutorial(4)
	_run.enter_node(0)
	var fight: FightDeck = _run.fight_deck()
	var sim := BattleSim.new(_run.rules, 1000, 1000, [], _run.first_encounter(), 1, _run.bonuses(), 1)
	sim.use_recipes(_run.recipes())
	sim.start()
	var card: CardInstance = _run.tutorial.recipe_card(sim, fight.hand)
	t.check(card != null and card.data.element == CardData.Element.FIRE, "tutorial: recipe_card starts with Fire")
	sim.recipes.slot_card(card)
	t.check(_run.tutorial.recipe_card(sim, fight.hand) == null, "tutorial: one card per turn")
	var water: Array[CardInstance] = [CardInstance.new(_card(&"water_strike"))]
	sim.recipes.load_slot([{"name": "x", "element": CardData.Element.WATER, "worth": 1, "card": null, "art": null}])
	t.check(_run.tutorial.recipe_card(sim, fight.hand) == null, "tutorial: nothing on a slot that is no start of the recipe")
	sim.recipes.load_slot([{"name": "x", "element": CardData.Element.FIRE, "worth": 1, "card": null, "art": null}])
	var none: Array[CardInstance] = [CardInstance.new(_card(&"fire_strike"))]
	t.check(_run.tutorial.recipe_card(sim, water) == water[0] and _run.tutorial.recipe_card(sim, none) == null,
			"tutorial: the next element or nothing")


func _test_required() -> void:
	_to_shop(5)
	_run.open_shop()
	var hero := _card(&"bloom_engine")
	var price: int = hero.get_shop_price()
	_run.gold = price + 10
	var tutorial: TutorialRun = _run.tutorial
	t.check(tutorial.required(_run) == [hero] and tutorial.leave_refusal(_run) == "Buy Bloom Engine first.",
			"tutorial: Bloom Engine has to be bought")
	t.check(tutorial.buy_refusal(_run, 50, null) == "Keep %d gold for Bloom Engine." % price
			and tutorial.buy_refusal(_run, 10, null) == "" and tutorial.buy_refusal(_run, price, hero) == "",
			"tutorial: its gold is kept")
	_run.gold = 0
	t.check(tutorial.required(_run).is_empty() and tutorial.leave_refusal(_run) == ""
			and tutorial.buy_refusal(_run, 10, null) == "", "tutorial: nothing blocks without gold")
	_run.gold = 500
	_buy(hero)
	t.check(tutorial.required(_run).is_empty(), "tutorial: done after buying")


func _test_reroll() -> void:
	_to_second_shop()
	_run.open_shop()
	var needed: Array = _run.tutorial.required(_run)
	var kept := true
	for i in 5:
		var offers: Dictionary = _run.shop_offers()
		var relics: Array = _run.shop_relics()
		kept = kept and offers["heroes"][0] == needed[0] and relics.has(needed[1])
	t.check(kept, "tutorial: a reroll keeps the required offers")


func _test_merge() -> void:
	_to_shop(5)
	_run.open_shop()
	_buy(_card(&"bloom_engine"))
	_run.leave_shop()
	t.check(not _run.tutorial.must_merge(_run), "tutorial: no forced merge before the Epic")
	_run.enter_node(1)
	_run.place_hero(_run.heroes()[0], Vector2i(3, 6))
	var pair: Array = _run.tutorial.merge_pair(_run)
	t.check(_run.tutorial.must_merge(_run) and pair[0].data.id == &"bloom_engine" and pair[1].data.id == &"cryo_frame",
			"tutorial: the Epic asks for the merge")
	_run.merge_heroes(pair[0], pair[1])
	t.check(not _run.tutorial.must_merge(_run) and _run.heroes().size() == 1, "tutorial: merged")
	var hero: CardInstance = _run.heroes()[0]
	_run.place_hero(hero, Vector2i(3, 6))
	_run.finish_battle("player", PlayerHp.to_points(_run.hp), [hero] as Array[CardInstance])
	t.check(_run.heroes() == [hero] and _run.is_on_board(hero) and hero.wound == _run.rules.fallen_wound
			and _run.fallen.is_empty(), "tutorial: a fallen hero is wounded, not lost")


func _test_achievement() -> void:
	var list: Array = _db.all_achievements()
	t.check(list.size() > 0 and list[0].id == &"tutorial" and list[0].title == "Wisp Approved", "tutorial: its achievement")
	_save.achievements = PackedStringArray()
	_run.start_tutorial(1)
	_run.tutorial.stop()
	t.check(not _run.tutorial.finish() and _save.achievements.is_empty(), "tutorial: skipping earns nothing")
	_run.start_tutorial(1)
	t.check(_run.tutorial.finish() and not _run.tutorial.on, "tutorial: finishing earns it")
	_run.start_tutorial(1)
	t.check(not _run.tutorial.finish(), "tutorial: only once")
	_save.achievements = PackedStringArray()
	_save.load_game()
	_save.ignore_locks = false
	t.check(_save.achievements == PackedStringArray(["tutorial"]), "tutorial: and it is saved")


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
