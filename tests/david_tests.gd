extends RefCounted
## David's economy and one-hero deck: gold, fast wins, the hero limit, old decks and ready decks.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var run_state: Node
var save: Node
var db: Node
var warrior: PlayerClassData


func _init(p_tests) -> void:
	t = p_tests
	run_state = t.root.get_node("RunState")
	save = t.root.get_node("SaveManager")
	db = t.root.get_node("CardDB")
	warrior = db.library.classes[&"warrior"]


func run() -> void:
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var decks: Dictionary = save.saved_decks.duplicate()
	var named: Dictionary = save.named_decks.duplicate()
	save.saved_decks.clear()
	_test_prices()
	_test_no_pair_skills()
	_test_gold()
	_test_old_decks()
	_test_codes()
	_test_ready_decks()
	_test_wisp_cards()
	save.saved_decks = decks
	save.named_decks = named
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)


func _test_no_pair_skills() -> void:
	for id: StringName in [&"warrior", &"mage"]:
		run_state.start_run(db.library.classes[id], 3)
		var sim := BattleSim.new(db.rules, 500, 500, [], db.library.encounters[&"slimes"], 1, [] as Array[RelicData], 3, 1, run_state.you)
		sim.start()
		sim.mult.count_card(CardData.Element.FIRE, 1)
		var outlook: Dictionary = sim.outlook(CardInstance.new(t.card("earth_strike")))
		t.check(outlook["breaks"] and (outlook["skill"] == &"") == (id == &"warrior"), "%s: pair skill on a break: '%s'" % [id, outlook["skill"]])


func _test_prices() -> void:
	var rules: GameRules = db.rules
	t.check(warrior.starting_gold == 100 and rules.pack_price == 60 and rules.remove_price == 40 and rules.heal_price == 30
		and rules.reroll_price == 15 and rules.reroll_price_step == 5, "David's gold and the shop prices")
	var prices: Array = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE, CardData.Rarity.EPIC,
		CardData.Rarity.LEGENDARY].map(func(r: int) -> int: return CardData.DEFAULT_PRICES[r])
	t.check(prices == [45, 55, 70, 100, 130], "card prices: %s" % [prices])


func _test_gold() -> void:
	run_state.start_run(warrior, 3)
	run_state.current_node = 0
	var encounter: EncounterData = db.library.encounters[&"golem_pair"]
	run_state.map[0].encounter = encounter
	var rolled: int = run_state.roll_battle_gold()
	t.check(rolled >= encounter.gold_min and rolled <= encounter.gold_max, "encounter gold x1: %d" % rolled)
	var limit: int = run_state.rules.fast_win_turns[encounter.kind]
	t.check(run_state.fast_gold(limit - 2) == 14 and run_state.fast_gold(limit) == 0 and run_state.fast_gold(limit + 3) == 0
		and run_state.fast_gold(0) == 0, "7 gold per turn under the limit")
	var gold: int = run_state.gold
	run_state.note_pace(limit - 3, 30.0)
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
	t.check(run_state.last_fast_gold == 21 and run_state.gold == gold + run_state.last_gold_reward + run_state.last_interest + 21,
		"a fast win pays once, on top")
	run_state.current_node = 0
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
	t.check(run_state.last_fast_gold == 0, "nothing without noted turns")


func _test_old_decks() -> void:
	var old := PackedStringArray(["strike", "strike", "strike", "strike", "fire_strike", "fire_strike", "water_strike", "water_strike",
		"berserk", "tidal_guard", "war_cry", "fire_attack", "concussion", "flame_edge", "cryo_frame", "wildspark", "bloom_engine",
		"nullwing", "briarwyn"])
	save.saved_decks["warrior"] = old
	var deck: Array[CardData] = save.get_deck(warrior)
	t.check(db.library.validate_deck(deck, warrior) == "" and deck.has(t.card("cryo_frame")) and ContentLibrary.hero_count(deck) == 1
		and deck.has(t.card("war_cry")) and save.saved_decks["warrior"] == old, "an old deck keeps its first hero, the save stays")
	save.named_decks = {"warrior": [{"name": "Old", "cards": Array(old)}]}
	var kept: Array[CardData] = save.kept_deck(warrior, "Old")
	t.check(ContentLibrary.hero_count(kept) == 1 and kept.has(t.card("cryo_frame")) and kept.size() == warrior.deck_size() - 3
		and save.named_decks["warrior"][0]["cards"].size() == old.size(), "a named deck too, with free places for the extra Strikes")
	var two: Array[CardData] = save.starting_deck(warrior)
	two[two.find(t.card("war_cry"))] = t.card("cryo_frame")
	t.check(db.library.validate_deck(two, warrior).contains("exactly 1 hero"), "two heroes are refused")
	t.check(ContentLibrary.item_count(deck) == 1 and ContentLibrary.item_count(kept) == 1, "and its first item")
	var items: Array[CardData] = save.starting_deck(warrior)
	items[items.find(t.card("war_cry"))] = t.card("iron_body")
	t.check(db.library.validate_deck(items, warrior).contains("exactly 1 item"), "two items are refused")


func _test_codes() -> void:
	var deck: Array[CardData] = save.starting_deck(warrior)
	deck[deck.find(t.card("war_cry"))] = t.card("cryo_frame")
	var read := DeckCode.decode(DeckCode.encode(deck, warrior), db.library)
	t.check(read["extra"] == 1 and ContentLibrary.hero_count(read["deck"]) == 1, "a code with two heroes drops one")


func _test_ready_decks() -> void:
	save.saved_decks.clear()
	var list: Array = save.ready_decks(warrior)
	t.check(list.size() == 8 and save.ready_decks(db.library.classes[&"mage"]).is_empty(), "eight ready decks for David")
	for entry: Dictionary in list:
		var deck: Array[CardData] = save.ready_deck(warrior, entry["name"])
		t.check(db.library.validate_deck(deck, warrior) == "" and entry["text"] != "" and entry["cards"].size() == 12,
			"%s is valid: %s" % [entry["name"], db.library.validate_deck(deck, warrior)])
		t.check(deck.all(func(c: CardData) -> bool: return not c.shelved and c.fits_class(&"warrior") and c.unlocked_by_default),
			"%s: only cards you have" % entry["name"])
	t.check(save.ready_deck(warrior, "Nothing").is_empty() and save.saved_decks.is_empty(), "never written into the save")


## The HaloWisp Legendaries in a run: they never level or merge, and the run says what HaloWisp picks from.
func _test_wisp_cards() -> void:
	run_state.start_run(warrior, 3, save.ready_deck(warrior, "HaloWisp Party"))
	var ids: Array[StringName] = [&"drunk_halowisp", &"adhd_halowisp", &"saint_halowisp", &"charming_halowisp"]
	var wisps: Array = run_state.deck.filter(func(c: CardInstance) -> bool: return ids.has(c.data.id))
	t.check(wisps.size() == 4 and wisps.all(func(c: CardInstance) -> bool:
		return c.data.rarity == CardData.Rarity.LEGENDARY and c.data.combo_type == CardData.ComboType.BRIDGE and c.get_cost() <= 3 \
			and run_state.max_level_of(c.data) == 1 and not run_state.upgradable_spells().has(c) \
			and not run_state.can_acquire(c.data)), "HaloWisp cards: Legendary Bridges that never level")
	t.check(run_state.upgrade_spell(wisps[0].data).contains("max level") and wisps[0].level == 1, "no other way to level one")
	run_state.current_node = 0
	run_state.map[0].encounter = db.library.encounters[&"golem_pair"]
	var sim := BattleSim.new(run_state.rules, 100, 100, [], run_state.current_encounter(), 1, [] as Array[RelicData], 3)
	run_state.prepare_sim(sim)
	t.check(sim.wisp_cards.pool.size() > 30 and not sim.wisp_cards.has_doubles, "a pool, and no doubles in the ready deck")
	run_state.deck.append(CardInstance.new(t.card("solar_beam")))
	t.check(RunMap.has_double_spells(run_state.deck), "a second copy is a double; the four Strikes are none")
