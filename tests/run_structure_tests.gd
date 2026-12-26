extends RefCounted
## Player HP, fixed decks, hero and skill picks, slots, the line of each world and old saves. Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var run_state: Node
var save: Node
var db: Node
var warrior: PlayerClassData
var mage: PlayerClassData


func _init(p_tests) -> void:
	t = p_tests
	run_state = t.root.get_node("RunState")
	save = t.root.get_node("SaveManager")
	db = t.root.get_node("CardDB")
	warrior = db.library.classes[&"warrior"]
	mage = db.library.classes[&"mage"]


func run() -> void:
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var decks: Dictionary = save.saved_decks.duplicate()
	save.saved_decks.clear()
	_test_decks()
	_test_start()
	_test_picks()
	_test_full_pick()
	_test_death()
	_test_one_hero_pick()
	_test_map()
	_test_slots()
	_test_boss_rewards()
	_test_eternal_world()
	_test_eternal_fallen()
	_test_eternal_old_saves()
	_test_mage_rewards()
	_test_boss_heals()
	_test_buy_heal()
	_test_worlds()
	_test_late_content()
	_test_old_saves()
	_test_run_plans()
	_test_grown_saves()
	_test_four_world_saves()
	_test_old_routes()
	_test_offers()
	_test_hp()
	_test_saves()
	_test_upgrades()
	_test_every_level_grows()
	save.saved_decks = decks
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)


func _win(type := MapNode.Type.FIGHT, floor_index := 1) -> String:
	run_state.current_node = run_state.map.filter(func(n: MapNode) -> bool: return n.floor_index == floor_index)[0].index
	var node: MapNode = run_state.map[run_state.current_node]
	node.type = type
	node.encounter = db.library.encounters[&"golem_pair"]
	return run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))


func _kinds() -> Array:
	return run_state.pending_picks.map(func(p: Dictionary) -> StringName: return p["kind"])


func _heroes_of(cards: Array) -> Array:
	return cards.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO and not c.is_totem())


## A run of David with five heroes waiting in the reserve and none on the bench, for the rules of
## a team (slots, deaths, wounds).
func _roster(p_seed: int) -> void:
	run_state.start_run(warrior, p_seed)
	for hero: CardInstance in run_state.heroes():
		run_state.deck.erase(hero)
	run_state.pending_level_ups.clear()
	for id: String in ["wildspark", "cryo_frame", "bloom_engine", "nullwing", "briarwyn"]:
		var card: CardData = db.library.cards[StringName(id)]
		if not run_state.reserve.has(card):
			run_state.reserve.append(card)


func _test_decks() -> void:
	for player: PlayerClassData in [warrior, mage]:
		var deck: Array[CardData] = save.starting_deck(player)
		var problem: String = db.library.validate_deck(deck, player)
		t.check(problem == "", "%s starting deck is valid: %s" % [player.id, problem])
		t.check(deck.size() == player.deck_size(), "%s deck size" % player.id)
		t.check(save.get_deck(player) == deck, "%s gets it" % player.id)
		var without: Array[CardData] = deck.duplicate()
		var own: CardData = player.own_cards[0]
		without[without.find(own)] = t.card("poison_cloud")
		t.check(db.library.validate_deck(without, player).contains("always have"), "own cards can't be taken out")
		var more: Array[CardData] = deck.duplicate()
		more[more.rfind(t.card("war_cry" if player == warrior else "focus"))] = own
		t.check(db.library.validate_deck(more, player).contains("Max"), "nor added")
		var short: Array[CardData] = deck.slice(1)
		t.check(db.library.validate_deck(short, player).contains("exactly %d cards" % player.deck_size()), "a card too few")
	save.saved_decks["warrior"] = PackedStringArray(["war_cry", "wildspark"])
	var short_deck: Array[CardData] = save.get_deck(warrior)
	t.check(db.library.validate_deck(short_deck, warrior) == "" and short_deck.has(t.card("war_cry")), "a short saved deck is filled up")
	var older := PackedStringArray()
	for id: String in ["fire_strike", "fire_strike", "fire_strike", "fire_strike", "flashover", "water_strike", "water_strike", "water_strike",
			"berserk", "berserk", "cryo_frame", "nullwing"]:
		older.append(id)
	save.saved_decks["warrior"] = older
	var moved: Array[CardData] = save.get_deck(warrior)
	t.check(db.library.validate_deck(moved, warrior) == "" and moved.has(t.card("flashover")) and moved.count(t.card("strike")) == 4,
		"a deck from before the Strikes keeps its other cards")
	t.check(moved.has(t.card("cryo_frame")) and not moved.has(t.card("nullwing")), "and its first hero")
	save.saved_decks.clear()
	t.check(warrior.max_hp == 100 and mage.max_hp == 90 and warrior.deck_cards == 11 and mage.deck_cards == 25
		and warrior.deck_heroes == 1 and warrior.hero_limit == 1 and warrior.deck_skills == 1 and warrior.item_limit == 1 and mage.item_limit == 0 and mage.deck_heroes == 3 and mage.hero_limit == 0, "the class numbers")


func _test_start() -> void:
	for player: PlayerClassData in [warrior, mage]:
		run_state.start_run(player, 7)
		var joined: int = player.hero_limit
		t.check(run_state.draw_pile().size() == player.deck_cards and run_state.heroes().size() == joined and run_state.bag().size() == player.item_limit
			and _heroes_of(run_state.reserve).size() == player.deck_heroes - joined, "%s: all combat cards, the rest waits" % player.id)
		var own: Array = run_state.deck.filter(func(c: CardInstance) -> bool: return player.own_cards.has(c.data))
		t.check(own.size() == player.own_cards.size() and own.all(
			func(c: CardInstance) -> bool: return c.own_card), "%s: own cards are marked" % player.id)
		var picks: Array = [] if joined > 0 else [&"deck_hero", &"deck_skill"]
		t.check(_kinds() == picks, "%s: the start picks: %s" % [player.id, _kinds()])
	t.check(run_state.hand_size() == 5, "five cards")
	run_state.act = 3
	run_state.floor_offset = 30
	t.check(run_state.hand_size() == 5, "in every world")


func _test_picks() -> void:
	run_state.start_run(mage, 7)
	var pick: Dictionary = run_state.next_pick()
	var options: Array[CardData] = pick["options"]
	t.check(options.size() == 3 and options.all(func(c: CardData) -> bool: return run_state.reserve.has(c))
		and _heroes_of(options).size() == 3, "three of your heroes")
	t.check(run_state.next_pick()["options"] == options and not run_state.skip_pick() and run_state.take_pick(5) == "",
		"rolled once, can't be skipped")
	var taken: CardData = options[1]
	t.check(run_state.take_pick(1) != "" and run_state.heroes()[0].data == taken and not run_state.reserve.has(taken), "it joins you")
	run_state.start_run(warrior, 7)
	t.check(run_state.heroes().size() == 1 and run_state.heroes()[0].data == db.library.cards[&"wildspark"]
		and run_state.pending_level_ups.size() == 1, "David's hero joins at once, with a choice")
	run_state.choose_perk(3) # The CARD.
	t.check(run_state.draw_pile().size() + run_state.granted_cards(false).size() == 12, "one hero to start with, with its card: 12 cards")
	t.check(run_state.next_pick().is_empty() and run_state.bag().size() == 1
		and run_state.bag()[0].data == db.library.cards[&"flame_edge"], "the deck's item is in the bag, no pick")
	run_state.reserve.clear()
	run_state._queue_pick(&"deck_skill")
	t.check(run_state.next_pick().is_empty() and run_state.pending_picks.is_empty(), "a pick without options disappears")


## A hero pick shows three heroes, one of them for your build, also with an empty reserve.
func _test_full_pick() -> void:
	for p_seed in range(1, 11):
		run_state.start_run(warrior, p_seed)
		run_state.pending_picks.clear()
		run_state._queue_pick(&"deck_hero", &"boss")
		var options: Array = run_state.next_pick()["options"]
		t.check(options.size() == 3 and _heroes_of(options).size() == 3 and options.all(
			func(c: CardData) -> bool: return run_state.find_instance(c) == null), "three new heroes")
		t.check(options.any(run_state.fits_build), "one of them fits your build")
	var own: CardData = run_state.next_pick()["options"][0]
	run_state.pending_picks[0]["options"] = [own] as Array[CardData]
	t.check(run_state.next_pick()["options"].size() == 3, "a saved short pick too")


func _test_death() -> void:
	_roster(13)
	run_state.pending_picks.clear()
	var cards: Array = _heroes_of(run_state.reserve)
	for i in 3:
		run_state.acquire(cards[i])
	var heroes: Array = run_state.heroes()
	var dead: CardInstance = heroes[0]
	var revived: CardInstance = heroes[1]
	var alive: CardInstance = heroes[2]
	dead.level = 4
	dead.part = cards[3]
	revived.level = 3
	alive.level = 2
	run_state.pending_level_ups.clear()
	run_state.pending_level_ups.append({"card": dead, "options": []})
	var skill := CardInstance.new(db.library.cards[&"fire_attack"])
	run_state.deck.append(skill)
	run_state.equip(skill, dead)
	skill.locked = true
	run_state.act = 2
	run_state.place_hero(dead, Vector2i(0, 6))
	run_state.place_hero(revived, Vector2i(1, 6))
	run_state.current_node = run_state.map.filter(func(n: MapNode) -> bool: return n.floor_index == 1)[0].index
	run_state.map[run_state.current_node].type = MapNode.Type.FIGHT
	run_state.map[run_state.current_node].encounter = db.library.encounters[&"golem_pair"]
	var fallen: Array[CardInstance] = [dead, revived]
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp), fallen, {revived: 0.5})
	t.check(not run_state.deck.has(dead) and not run_state.board.values().has(dead)
		and run_state.pending_level_ups.is_empty(), "a fallen hero is gone")
	t.check(run_state.bag().has(skill) and not skill.locked, "its gear is back in the bag")
	t.check(run_state.is_on_board(revived) and revived.wound == 0.5, "a revived hero stays")
	t.check(_kinds() == [&"deck_hero"], "one pick for one death: %s" % [_kinds()])
	var options: Array = run_state.next_pick()["options"]
	t.check(options.size() == 3 and not options.has(dead.data) and not options.has(cards[3]), "three others")
	var fresh: Array = options.filter(func(c: CardData) -> bool: return run_state.find_instance(c) == null)
	var picked: CardData = fresh[0]
	t.check(run_state.pick_level(picked) == 2, "at the level of your weakest")
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	save_script.checkpoint("map")
	run_state.pending_picks.clear()
	t.check(save_script.resume() == "map" and run_state.pick_level(picked) == 2
		and run_state.next_pick()["exclude"].size() == 2, "the replacement is saved")
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false
	run_state.take_pick(run_state.next_pick()["options"].find(picked))
	t.check(run_state.heroes().back().level == 2 and run_state.pending_level_ups.is_empty() and run_state.heroes().back().perks.size() == 2,
			"its choices for both levels are made: %d" % run_state.heroes().back().perks.size())
	t.check(run_state.replacement_level(0, 3) == 1 and run_state.replacement_level(4, 3) == 2
		and run_state.replacement_level(2, 1) == 1, "replacement levels")


## However many heroes fall against the boss: one choice out of three; the boss itself gives no hero.
func _test_one_hero_pick() -> void:
	_roster(21)
	run_state.pending_picks.clear()
	run_state.current_node = run_state.map.filter(func(n: MapNode) -> bool: return n.type == MapNode.Type.BOSS)[0].index
	run_state.map[run_state.current_node].encounter = db.library.encounters[&"golem_pair"]
	var team: Array[CardInstance] = []
	for card: CardData in run_state.reserve.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO).slice(0, 2):
		run_state.acquire(card)
		team.append(run_state.heroes().back())
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp), team, {})
	t.check(team.size() == 2 and _kinds() == [&"deck_hero"] and run_state.next_pick()["why"] == &"fallen"
		and run_state.next_pick()["options"].size() == 3, "two fell against the boss: one pick of three: %s" % [_kinds()])
	run_state.take_pick(0)
	t.check(run_state.next_pick().is_empty(), "and that is all")


func _test_map() -> void:
	run_state.start_run(warrior, 5)
	var rules: GameRules = run_state.rules
	t.check(rules.map_floors == 3 and rules.act_names.size() == rules.worlds_per_run, "worlds of three places")
	var bad := {}
	var repeats := 0
	for p_seed in range(1, 41):
		run_state.start_run(warrior if p_seed % 2 == 0 else mage, p_seed)
		var bosses := {}
		var met := {}
		for world in rules.worlds_per_run:
			var types: Array = run_state.map.map(func(n: MapNode) -> MapNode.Type: return n.type)
			if types != [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
				bad["types"] = types
			for i in 3:
				var node: MapNode = run_state.map[i]
				var next: Array = [] if i == 2 else [i + 1]
				if node.floor_index != i or Array(node.next) != next or node.encounter == null or not is_equal_approx(node.x, (i + 0.5) / 3.0):
					bad["node"] = i
			if world == 0 and run_state.map[0].encounter.fight > 1:
				bad["gentle first world"] = p_seed
			for i in 2:
				var id: StringName = run_state.map[i].encounter.id
				var kind: EncounterData.Kind = run_state.map[i].encounter.kind
				var fitting: Array = db.encounters_for(kind, run_state.floor_offset + i + 1,
						rules.content_world(run_state.act, i + 1))
				repeats += int(met.has(id) and fitting.any(func(e: EncounterData) -> bool: return not met.has(e.id)))
				met[id] = true
			bosses[run_state.boss_encounter().id] = true
			run_state.start_next_act()
		if bosses.size() != rules.worlds_per_run:
			bad["bosses"] = p_seed
	t.check(bad.is_empty(), "every world is one line: %s" % [bad])
	t.check(repeats == 0, "no fight twice while another is left (%d)" % repeats)
	t.check(run_state.is_eternal() and run_state.map.size() == 3, "Eternal has the same shape")
	t.check(MapNode.TYPE_NAMES[MapNode.Type.ELITE] == "Epic", "the elite is called Epic")


## The slots at the start and after each boss; no hero comes with them.
func _test_slots() -> void:
	run_state.start_run(warrior, 21)
	run_state.pending_picks.clear()
	var slots: Array = [run_state.board_limit()]
	for world in 6:
		t.check(run_state.places_to_hero_pick() == (3 if world < 1 else 0), "world %d: fights to the next slot" % (world + 1))
		_win(MapNode.Type.FIGHT, 0)
		_win(MapNode.Type.ELITE, 1)
		t.check(_kinds().is_empty() and run_state.places_to_hero_pick() == (1 if world < 1 else 0), "nothing to pick before the boss")
		_win(MapNode.Type.BOSS, 2)
		slots.append(run_state.board_limit())
		t.check(_kinds().is_empty(), "no hero with the new slot: %s" % [_kinds()])
		run_state.pending_picks.clear()
		run_state.start_next_act()
	t.check(slots == [1, 3, 3, 3, 3, 3, 3], "the hero slots: %s" % [slots])


## After a world's boss: David gets the slot, a relic and one raise; Gwyn keeps her spell and cards.
func _test_boss_rewards() -> void:
	var ids := func(node: int) -> Array:
		return run_state.choices_ahead().get(node, []).map(func(c: Dictionary) -> StringName: return c["id"])
	var kinds := func() -> Array:
		return run_state.open_rewards().map(func(o: Dictionary) -> StringName: return o["kind"])
	for player: PlayerClassData in [warrior, mage]:
		var david := player == warrior
		run_state.start_run(player, 31)
		run_state.pending_picks.clear()
		var boss: Array = ids.call(2)
		t.check(boss == [&"slot", &"relic", &"raise"] if david else boss == [&"spells", &"totem", &"relic", &"reward"],
			"%s: the boss announces %s" % [player.id, boss])
		var slots: int = run_state.board_limit()
		_win(MapNode.Type.BOSS, 2)
		var free: Array = kinds.call()
		t.check(free.count(&"relic") == 1 and free.has(&"card") != david, "%s: the free offers %s" % [player.id, free])
		t.check(run_state.card_raise and _kinds() == ([] if david else [&"deck_spell"]),
			"%s: one raise, picks %s" % [player.id, _kinds()])
		if david:
			t.check(run_state.board_limit() == slots + db.library.rules.boss_slots[0], "and the slots")
	run_state.pending_picks.clear()


## A run that is past its last world, on the map of Eternal 1.
func _enter_eternal(player: PlayerClassData, p_seed: int) -> void:
	run_state.start_run(player, p_seed)
	run_state.pending_picks.clear()
	for i in db.library.rules.worlds_per_run:
		run_state.start_next_act()
	run_state.cleared_all_acts = true


## Everything a win could hand out.
func _holdings() -> Array:
	return [run_state.deck.map(func(c: CardInstance) -> Array: return [c.data.id, c.level]), run_state.relics.duplicate(),
		run_state.fallen.size(), run_state.pending_picks.size(), run_state.totem_offer.size(), run_state.board_limit(),
		run_state.boss_chest, run_state.card_raise, run_state.pending_relic_choice, run_state.has_pending_level_up(),
		run_state.chest_turns, run_state.chest_par_turns, run_state.chest_seconds]


func _test_eternal_world() -> void:
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	var types := [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]
	for player: PlayerClassData in [warrior, mage]:
		_enter_eternal(player, 41)
		var held := _holdings()
		var screens: Array = []
		var bad := 0
		t.check(run_state.is_eternal() and run_state.choices_ahead().is_empty() and run_state.places_to_hero_pick() == 0,
				"%s: nothing announced in Eternal" % player.id)
		for i in 3:
			var gold: int = run_state.gold
			run_state.hp = 50
			_stand_on(i + 1)
			run_state.note_pace(3, 20.0)
			screens.append(_win(types[i], i))
			bad += int(run_state.gold <= gold or _holdings() != held or not run_state.open_rewards().is_empty()
					or not run_state.rewards_done or (i == 2 and run_state.hp != run_state.max_hp))
			save_script.checkpoint(screens[i])
			bad += int(save_script.resume() != screens[i])
			held = _holdings() # A reload makes new objects.
		t.check(screens == ["map", "map", "shop"] and bad == 0, "%s: only gold in Eternal: %s, %d bad" % [player.id, screens, bad])
		run_state.leave_shop()
		t.check(run_state.act_name() == "Eternal 2" and run_state.board_limit() == held[5], "%s: and on" % player.id)
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


func _test_eternal_fallen() -> void:
	_enter_eternal(warrior, 42)
	run_state.acquire(db.library.cards[&"briarwyn"])
	var hero: CardInstance = run_state.heroes()[0]
	run_state.place_hero(hero, Vector2i(3, 6))
	run_state.current_node = 0
	var screen: String = run_state.finish_battle("player", PlayerHp.to_points(run_state.hp), [hero] as Array[CardInstance])
	t.check(screen == "map" and run_state.fallen.has(hero) and not run_state.heroes().has(hero) and run_state.pending_picks.is_empty(),
			"a hero that falls in Eternal brings no new one")
	run_state.gold = 999
	t.check(run_state.open_shop()["fallen"].has(hero) and run_state.buy_back(hero) and run_state.heroes().has(hero),
			"but can be bought back")


## Saves from before Eternal gave only gold: waiting at the rewards, mid-world and after the boss.
func _test_eternal_old_saves() -> void:
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	var cases := [["rewards", 0, "rewards"], ["rewards", 2, "rewards"], ["shop", 2, "rewards"], ["map", 0, "map"]]
	for case: Array in cases:
		_enter_eternal(warrior, 43)
		_stand_on(case[1] + 1)
		run_state.rewards_done = false
		run_state.pending_next_act = case[1] == 2
		run_state.pending_relic_choice = case[0] != "map"
		save_script.checkpoint(case[0])
		t.check(save_script.resume() == case[2] and run_state.is_eternal() and run_state.open_rewards().is_empty(),
				"old Eternal save at %s loads" % case[0])
		run_state.leave_rewards()
		run_state.leave_shop()
		t.check(run_state.act_name() == ("Eternal 2" if case[1] == 2 else "Eternal 1") and not run_state.map.is_empty(),
				"and goes on")
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


func _merge_two() -> String:
	run_state.merges_left = 1
	for a: CardInstance in run_state.deck:
		for b: CardInstance in run_state.deck:
			if run_state.are_mergeable_spells(a, b):
				return run_state.merge_spells(a, b)
	return ""


func _test_mage_rewards() -> void:
	run_state.start_run(mage, 21)
	run_state.pending_picks.clear()
	var boss: Array = run_state.choices_ahead()[2].map(func(c: Dictionary) -> StringName: return c["id"])
	t.check(boss[0] == &"spells" and not boss.has(&"hero") and run_state.places_to_hero_pick() == 3, "the map says spells: %s" % [boss])
	t.check(run_state.spell_merge_limit() == 2 and run_state.merged_spells().is_empty(), "room for two merged spells")
	_merge_two()
	_merge_two()
	t.check(run_state.merged_spells().size() == 2 and _merge_two() == run_state.NO_SPELL_ROOM
		and run_state.merged_spells().size() == 2, "no third one")
	var strikes: Array = run_state.deck.filter(func(c: CardInstance) -> bool: return not c.own_card and not c.data.is_merged_spell() and c.data.is_castable())
	t.check(not run_state.can_merge_spells(strikes[0], strikes[1]) and run_state.spell_merge_preview(strikes[0], strikes[1]) == null, "full")
	_win(MapNode.Type.BOSS, 2)
	t.check(_kinds() == [&"deck_spell"] and run_state.pending_picks[0]["why"] == &"boss" and run_state.spell_merge_limit() == 3,
		"a spell and more room after the boss: %s" % [_kinds()])
	var options: Array[CardData] = run_state.next_pick()["options"]
	t.check(options.size() == 3 and options.all(func(c: CardData) -> bool: return c.is_castable()), "three spells to choose from")
	t.check(run_state.skip_pick() and run_state.pending_picks.is_empty(), "a spell can be turned down")
	t.check(_merge_two() != run_state.NO_SPELL_ROOM and run_state.merged_spells().size() == 3, "so a third merge")
	var limits: Array = []
	for world in 5:
		run_state.start_next_act()
		limits.append(run_state.spell_merge_limit())
	t.check(limits == [3, 4, 5, 6, 6], "room per world: %s" % [limits])
	run_state.pending_picks.clear()
	for id: StringName in [&"stone_totem", &"thorn_totem", &"bomb_totem"]:
		if run_state.find_instance(db.library.cards[id]) == null:
			run_state.acquire(db.library.cards[id])
	var fourth: CardData = db.library.cards[&"echo_totem"]
	t.check(run_state.totems().size() == 3 and not run_state.can_acquire(fourth) and run_state.acquire(fourth).contains("3 totems")
		and run_state.totems().size() == 3 and run_state.can_acquire(db.library.cards[&"stone_totem"]), "three totems, then only levels")


func _test_boss_heals() -> void:
	run_state.start_run(warrior, 9)
	run_state.acquire(db.library.cards[&"briarwyn"])
	var hero: CardInstance = run_state.heroes()[0]
	run_state.place_hero(hero, Vector2i(0, 6))
	run_state.current_node = 0
	run_state.finish_battle("player", PlayerHp.to_points(30), [] as Array[CardInstance], {hero: 0.5})
	t.check(run_state.hp == 30 and hero.wound == 0.5, "damage stays after a fight")
	run_state.current_node = 2
	run_state.finish_battle("player", PlayerHp.to_points(20), [] as Array[CardInstance], {hero: 0.6})
	t.check(run_state.hp == run_state.max_hp and hero.wound == 0.0, "the boss falls and everyone is whole")


func _test_buy_heal() -> void:
	run_state.start_run(warrior, 4)
	run_state.acquire(db.library.cards[&"briarwyn"])
	var hero: CardInstance = run_state.heroes()[0]
	run_state.gold = 70
	t.check(not run_state.needs_healing() and not run_state.buy_heal() and run_state.gold == 70, "nobody is hurt")
	hero.wound = 0.9
	t.check(run_state.needs_healing() and run_state.buy_heal() and is_equal_approx(hero.wound, 0.4) and run_state.gold == 40, "a hero")
	run_state.hp = 10
	t.check(run_state.buy_heal() and run_state.hp == 60 and hero.wound == 0.0 and run_state.gold == 10, "as often as you like")
	t.check(not run_state.buy_heal() and run_state.hp == 60 and run_state.gold == 10, "short of gold")


## Sets the number of worlds of a run, as the rules do on load.
func _set_worlds(worlds: int) -> void:
	db.library.rules.use_worlds(mini(worlds, 3))
	db.library.rules.worlds_per_run = worlds # 4: an old game without a plan of its own.
	BossRuleData.worlds = worlds


func _stand_on(floor_in_world: int) -> void:
	run_state.current_node = run_state.map.filter(
		func(n: MapNode) -> bool: return n.floor_index == floor_in_world - 1)[0].index


func _test_worlds() -> void:
	var normal: int = db.library.rules.worlds_per_run
	for worlds: int in [2, 3]:
		_set_worlds(worlds)
		run_state.start_run(warrior, 21)
		for world in range(1, worlds + 1):
			t.check(not run_state.is_eternal() and not run_state.cleared_all_acts, "world %d of %d" % [world, worlds])
			t.check((world > 1 and world < worlds) or BossRuleData.form_of(world) == (0 if world == 1 else 2),
				"%d worlds: boss form in world %d" % [worlds, world])
			_stand_on(run_state.act_floors())
			t.check(run_state.is_final_boss() == (world == worlds), "the final boss is in the last world")
			run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
			run_state.start_next_act()
		t.check(run_state.cleared_all_acts and run_state.is_eternal() and run_state.act_name() == "Eternal 1"
			and run_state.eternal_score() == 0 and run_state.total_floor() == worlds * db.library.rules.map_floors + 1,
			"%d worlds, then Eternal" % worlds)
		t.check(BossRuleData.form_of(run_state.act) == 2, "Eternal has the ultimate form")
	_set_worlds(normal)


## Cards and enemies of world 3 still turn up in a run of two worlds.
func _test_late_content() -> void:
	var rules: GameRules = db.library.rules
	var normal := rules.worlds_per_run
	_set_worlds(2)
	t.check(rules.content_world(1, 4) == 1 and rules.content_world(2, 1) == 2 and rules.content_world(2, 2) == 3
		and rules.content_world(3, 1) == 3 and rules.content_world(5, 1) == 5, "world 3 content from the Epic of world 2")
	var met := {}
	var early := {}
	for p_seed in range(1, 61):
		run_state.start_run(warrior, p_seed)
		run_state.start_next_act()
		for node: MapNode in run_state.map:
			if node.encounter != null and node.encounter.min_act == 3:
				(met if node.floor_index >= 1 else early)[node.encounter] = true
		# The Epic of world 2 is the Elite Healer (HealerSpots), so Eternal counts too.
		run_state.start_next_act()
		for node: MapNode in run_state.map:
			if node.encounter != null and node.encounter.min_act == 3:
				met[node.encounter] = true
	t.check(not met.is_empty() and early.is_empty(), "late enemies: %d, early %d" % [met.size(), early.size()])
	var totem: CardData = db.library.cards[&"prism_totem"]
	run_state.start_run(mage, 22)
	run_state.start_next_act()
	_stand_on(1)
	t.check(not run_state._suits(totem), "no Prism Totem before the Epic")
	_stand_on(2)
	t.check(run_state._suits(totem), "from the Epic on")
	_set_worlds(3)
	t.check(not run_state._suits(totem) and rules.content_world(2, 4) == 2 and rules.content_world(3, 1) == 3,
		"three worlds change nothing")
	_set_worlds(normal)


## Both run lengths from their plans, played through.
func _test_run_plans() -> void:
	var rules: GameRules = db.library.rules
	var normal := rules.worlds_per_run
	for worlds: int in [3, 2]:
		_set_worlds(worlds)
		var sizes := {}
		for field: StringName in RunPlan.FIELDS:
			var value: Variant = rules.get(field)
			if value is Array and value.size() != worlds:
				sizes[field] = value.size()
		t.check(sizes.is_empty(), "%d worlds: one entry per world %s" % [worlds, sizes])
		run_state.start_run(warrior, 27)
		var names := {}
		for world in range(1, worlds + 1):
			names[run_state.act_name()] = true
			t.check(run_state.act_name() == rules.act_names[world - 1] and run_state.bans.size() == rules.bans_per_world[world - 1]
				and run_state.board_limit() == ([1, 3] if worlds == 2 else [1, 2, 3])[world - 1]
				and BossRuleData.form_of(world) == (2 if world == worlds else world - 1), "%d worlds: world %d" % [worlds, world])
			_stand_on(run_state.act_floors())
			run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
			run_state.start_next_act()
		t.check(names.size() == worlds and run_state.is_eternal(), "%d worlds: each its own name, then Eternal" % worlds)
		var floors := {}
		for p_seed in range(1, 61):
			run_state.start_run(warrior, p_seed)
			floors[PackRules.legendary_floor(run_state)] = true
		var window: Array = floors.keys()
		window.sort()
		t.check(window == range(3, 6) if worlds == 2 else window == range(4, 9), "%d worlds: Legendary pack %s" % [worlds, window])
	_set_worlds(normal)


## Saves of a run of two worlds in a game with three.
func _test_grown_saves() -> void:
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	var normal: int = db.library.rules.worlds_per_run
	var floors: int = db.library.rules.map_floors
	var gems_before: int = save.gems
	# Unfinished, in world 2: the boss it showed stays, and one more world follows.
	_set_worlds(2)
	run_state.start_run(warrior, 28)
	run_state.start_next_act()
	var boss: EncounterData = run_state.boss_encounter()
	save_script.checkpoint("map")
	_set_worlds(3)
	var gems: int = save.gems
	t.check(save_script.resume() == "map" and run_state.act == 2 and not run_state.cleared_all_acts
		and run_state.boss_ids.size() == 2 and not run_state.final_boss_id in run_state.boss_ids
		and run_state.boss_encounter() == boss, "a run of two worlds keeps its world 2 boss")
	_stand_on(run_state.act_floors())
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
	run_state.start_next_act()
	t.check(run_state.act == 3 and not run_state.cleared_all_acts and save.gems == gems
		and run_state.boss_encounter().id == run_state.final_boss_id, "and goes on into world 3")
	# Won, in Eternal 2.
	_set_worlds(2)
	run_state.start_run(warrior, 29)
	for i in 3:
		_stand_on(run_state.act_floors())
		run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
		run_state.start_next_act()
	_stand_on(2)
	var score: int = run_state.eternal_score()
	save_script.checkpoint("map")
	_set_worlds(3)
	gems = save.gems
	t.check(save_script.resume() == "map" and run_state.act_name() == "Eternal 2" and run_state.eternal_score() == score
		and score == floors + 1 and save.gems == gems, "a won run stays in Eternal 2 with its score: %d" % run_state.eternal_score())
	_set_worlds(normal)
	save.gems = gems_before
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


## Saves of the game with three worlds, and one that still waits with a hero pick from a boss.
func _test_old_saves() -> void:
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	var normal: int = db.library.rules.worlds_per_run
	var gems_before: int = save.gems
	# In world 3, floor 6.
	_set_worlds(3)
	run_state.start_run(warrior, 23)
	run_state.start_next_act()
	run_state.start_next_act()
	_stand_on(3)
	var boss: EncounterData = run_state.boss_encounter()
	save_script.checkpoint("map")
	_set_worlds(2)
	var gems: int = save.gems
	var victory: int = db.library.rules.victory_gems
	t.check(save_script.resume() == "map" and run_state.cleared_all_acts and run_state.is_eternal()
		and run_state.act_name() == "Eternal 1" and run_state.boss_encounter() == boss, "a run in world 3 goes on as Eternal")
	t.check(save.gems == gems + victory, "the win is paid: %d" % (save.gems - gems))
	t.check(save_script.resume() == "map" and save.gems == gems + victory, "only once")
	_stand_on(run_state.act_floors())
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
	t.check(run_state.pending_next_act and save.gems == gems + victory, "its boss gives no second win")
	run_state.start_next_act()
	t.check(run_state.act_name() == "Eternal 2" and not run_state.map.is_empty(), "and on")
	# In world 2, with the old boss on the map.
	_set_worlds(3)
	run_state.start_run(warrior, 24)
	run_state.start_next_act()
	var first: StringName = run_state.boss_ids[0]
	boss = run_state.boss_encounter()
	var kept: Array[StringName] = [first]
	save_script.checkpoint("map")
	_set_worlds(2)
	gems = save.gems
	t.check(save_script.resume() == "map" and not run_state.cleared_all_acts and save.gems == gems
		and run_state.final_boss_id == boss.id and run_state.boss_ids == kept
		and run_state.boss_encounter() == boss, "a run in world 2 keeps its boss as the final one")
	_stand_on(run_state.act_floors())
	t.check(run_state.is_final_boss(), "which ends the run")
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
	t.check(run_state.cleared_all_acts and save.gems == gems + victory, "won")
	run_state.start_run(warrior, 26)
	run_state.pending_picks.clear()
	run_state._queue_pick(&"deck_hero", &"boss")["world"] = 1
	save_script.checkpoint("map")
	run_state.pending_picks.clear()
	t.check(save_script.resume() == "map" and _kinds() == [&"deck_hero"] and run_state.next_pick()["options"].size() == 3
		and run_state.take_pick(0) != "" and run_state.pending_picks.is_empty(), "an old boss hero pick can still be taken")
	_set_worlds(normal)
	save.gems = gems_before
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


## A run of the four-world game, `beaten` worlds into it, standing on `floor_in_world` of the next.
func _four_world_run(beaten: int, floor_in_world: int) -> void:
	_set_worlds(4)
	run_state.start_run(warrior, 25)
	for i in beaten:
		_stand_on(run_state.act_floors())
		run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
		run_state.start_next_act()
	_stand_on(floor_in_world)


func _test_four_world_saves() -> void:
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	var normal: int = db.library.rules.worlds_per_run
	var floors: int = db.library.rules.map_floors
	var victory: int = db.library.rules.victory_gems
	var gems_before: int = save.gems
	# In world 2: it ends there, with the boss it showed.
	_four_world_run(1, 2)
	var boss: EncounterData = run_state.boss_encounter()
	save_script.checkpoint("map")
	_set_worlds(2)
	var gems: int = save.gems
	t.check(save_script.resume() == "map" and run_state.act == 2 and not run_state.cleared_all_acts and save.gems == gems
		and run_state.final_boss_id == boss.id and run_state.boss_encounter() == boss and run_state.boss_ids.size() == 1,
		"old save in world 2: the finale now")
	# In world 3: won.
	_four_world_run(2, 2)
	save_script.checkpoint("map")
	_set_worlds(2)
	gems = save.gems
	t.check(save_script.resume() == "map" and run_state.cleared_all_acts and run_state.act_name() == "Eternal 1"
		and run_state.eternal_score() == 1 and save.gems == gems + victory, "old save in world 3: won, its floor counts as Eternal")
	# In world 4: won as well, further into Eternal.
	_four_world_run(3, 2)
	save_script.checkpoint("map")
	_set_worlds(2)
	gems = save.gems
	t.check(save_script.resume() == "map" and run_state.cleared_all_acts and run_state.act_name() == "Eternal 2"
		and run_state.eternal_score() == floors + 1 and save.gems == gems + victory, "old save in world 4: won, in Eternal 2")
	# Won at the world 4 boss, still in the shop.
	_four_world_run(3, floors)
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))
	save_script.checkpoint("shop")
	_set_worlds(2)
	gems = save.gems
	t.check(save_script.resume() == "rewards" and run_state.act == 2 and run_state.pending_next_act
		and run_state.total_floor() == 2 * floors and save.gems == gems, "old save won, back at its rewards")
	run_state.leave_shop()
	t.check(run_state.act_name() == "Eternal 1" and run_state.eternal_score() == 0 and not run_state.map.is_empty()
		and run_state.total_floor() == 2 * floors + 1, "on to Eternal 1")
	# In Eternal 2.
	_four_world_run(5, 2)
	var score: int = run_state.eternal_score()
	t.check(run_state.act_name() == "Eternal 2" and score > 0, "four worlds: in Eternal 2")
	save_script.checkpoint("map")
	_set_worlds(2)
	gems = save.gems
	for i in 2:
		t.check(save_script.resume() == "map" and run_state.act_name() == "Eternal 2" and run_state.eternal_score() == score
			and save.gems == gems, "old Eternal save keeps its number and score: %d" % run_state.eternal_score())
	_set_worlds(normal)
	save.gems = gems_before
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


## A map of the game with branches: more floors and other places.
func _old_map() -> void:
	run_state.map.clear()
	for i in 10:
		var node := MapNode.new()
		node.index = i
		node.floor_index = i
		node.type = MapNode.Type.REST if i == 8 else (MapNode.Type.BOSS if i == 9 else MapNode.Type.FIGHT)
		if i < 9:
			node.next.append(i + 1)
		run_state.map.append(node)


func _test_old_routes() -> void:
	var normal: int = db.library.rules.worlds_per_run
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	var gems_before: int = save.gems
	# Halfway world 2 of a game with two worlds.
	_set_worlds(2)
	run_state.start_run(warrior, 31)
	run_state.start_next_act()
	var first: StringName = run_state.boss_ids[0]
	_old_map()
	run_state.floor_offset = 10
	run_state.current_node = 8
	run_state.gold = 123
	var deck: int = run_state.deck.size()
	_set_worlds(3)
	save_script.checkpoint("rest")
	t.check(save_script.resume() == "map" and run_state.act == 2 and run_state.current_node == -1 and run_state.map.size() == 3
		and run_state.floor_offset == 3 and run_state.gold == 123 and run_state.deck.size() == deck, "the world starts again")
	var bosses := {run_state.final_boss_id: true}
	for id: StringName in run_state.boss_ids:
		bosses[id] = true
	t.check(run_state.boss_ids.size() == 2 and run_state.boss_ids[0] == first and bosses.size() == 3
		and run_state.boss_encounter().id == run_state.boss_ids[1], "two different bosses before the last")
	t.check(save_script.resume() == "map", "and saves as usual")
	# Boss of world 1 beaten, in the shop.
	run_state.start_run(warrior, 32)
	_old_map()
	run_state.current_node = 9
	run_state.pending_next_act = true
	save_script.checkpoint("shop")
	t.check(save_script.resume() == "map" and run_state.act == 2 and not run_state.pending_next_act
		and run_state.current_node == -1 and run_state.map.size() == 3 and run_state.total_floor() == 4, "the next world")
	# More heroes on the board than fit, with fewer slots than an old run had.
	_roster(33)
	var heroes: Array = _heroes_of(run_state.reserve)
	for i in 3:
		run_state.acquire(heroes[i])
		run_state.board[Vector2i(i, 6)] = run_state.heroes().back()
	_old_map()
	save_script.checkpoint("map")
	t.check(save_script.resume() == "map" and run_state.board.size() == 1 and run_state.bench().size() == 2, "the rest to the bench")
	# Won before, in the old Eternal.
	run_state.start_run(warrior, 34)
	run_state.act = 3
	run_state.cleared_all_acts = true
	_old_map()
	run_state.current_node = 4
	save_script.checkpoint("map")
	var gems: int = save.gems
	t.check(save_script.resume() == "map" and run_state.act == 4 and run_state.is_eternal() and run_state.cleared_all_acts
		and run_state.map.size() == 3 and run_state.eternal_score() == 0 and save.gems == gems, "it goes on as Eternal")
	_set_worlds(normal)
	save.gems = gems_before
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


func _test_offers() -> void:
	run_state.start_run(warrior, 10)
	for i in 20:
		t.check(_heroes_of(run_state.reward_cards(4)).is_empty(), "no heroes after a fight")
		t.check(run_state.shop_offers()["heroes"].all(
			func(c: CardData) -> bool: return not run_state.reserve.has(c)), "shop heroes are recruits")
	t.check(run_state.shop_offers()["gear"].size() == run_state.rules.shop_gear, "the shop fills its items with an empty reserve")


func _test_hp() -> void:
	run_state.start_run(warrior, 11)
	_win()
	t.check(run_state.hp == 100, "points come back as HP")
	run_state.current_node = 0
	run_state.map[0].encounter = db.library.encounters[&"golem_pair"]
	run_state.finish_battle("player", PlayerHp.to_points(40) - 1)
	t.check(run_state.hp == 40, "rounded up: %d" % run_state.hp)
	run_state.finish_battle("player", 5000)
	t.check(run_state.hp == 100, "never over the maximum")
	t.check(run_state.preview_unit(run_state.you).max_hp >= PlayerHp.to_points(100), "fights count points")


func _test_saves() -> void:
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	run_state.start_run(mage, 12)
	var options: Array[CardData] = run_state.next_pick()["options"]
	save_script.checkpoint("map")
	run_state.pending_picks.clear()
	t.check(save_script.resume() == "map", "resumes")
	t.check(_kinds() == [&"deck_hero", &"deck_skill"] and run_state.next_pick()["options"] == options
		and run_state.draw_pile().any(func(c: CardInstance) -> bool: return c.own_card), "picks are saved")
	# A save from when cards had uses: a spent card returns, a perk that no longer exists is dropped.
	run_state.start_run(warrior, 12)
	var size: int = run_state.deck.size()
	var marked: CardInstance = run_state.deck.filter(func(c: CardInstance) -> bool: return c.own_card)[0]
	marked.perks.append(db.library.perks[&"spell_insight"])
	run_state.deck.erase(marked)
	run_state.fallen.append(marked)
	save_script.checkpoint("map")
	var text := FileAccess.get_file_as_string(save_script.file_path)
	text = text.replace("\"own_card\"", "\"unlimited\"").replace("\"fallen\"", "\"spent\"").replace("perks/spell_insight.tres", "perks/spell_deep_reserves.tres")
	var old := FileAccess.open(save_script.file_path, FileAccess.WRITE)
	old.store_string(text)
	old.close()
	t.check(save_script.resume() == "map", "an old save resumes")
	var back: CardInstance = run_state.deck.back()
	t.check(run_state.deck.size() == size and back.data == marked.data and back.own_card and back.perks.is_empty(), "its spent card is in the deck again")
	run_state.max_hp = 700
	run_state.hp = 351
	save_script.checkpoint("map")
	t.check(save_script.resume() == "map" and run_state.max_hp == 100 and run_state.hp == 51, "old HP is converted")
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


## An old save of David with a perk choice waiting for a spell: the choice goes, a hero's stays.
func _test_old_perk_choices(strike: CardData) -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_perk_run.json"
	var hero: CardInstance = run_state.heroes()[0]
	var options: Array[PerkData] = [t.lib.perks[&"spell_insight"]]
	run_state.pending_level_ups.assign([{"card": run_state.find_instance(strike), "options": options},
		{"card": hero, "options": options}])
	saver.checkpoint("map")
	t.check(saver.resume() == "map" and run_state.pending_level_ups.size() == 1
		and run_state.pending_level_ups[0]["card"].data.kind == CardData.Kind.HERO, "a waiting spell perk is dropped on resume")
	t.check(run_state.find_instance(strike).perks.size() == 1, "picked perks stay")
	run_state.pending_level_ups.clear()
	saver.clear()
	saver.file_path = file
	run_state.owns_save = false


## No castable card David can own gets a level without a number going up.
func _test_every_level_grows() -> void:
	for data: CardData in db.library.active_cards():
		if not data.is_castable() or not data.fits_class(&"warrior"):
			continue
		for level in range(2, db.rules.max_level + 1):
			t.check(data.build_description(level) != data.build_description(level - 1), "%s grows at level %d" % [data.id, level])


func _test_upgrades() -> void:
	run_state.start_run(warrior, 6)
	var strike: CardData = t.card("strike")
	run_state.pending_level_ups.clear()
	run_state.upgrade_spell(strike)
	var copies: Array = run_state.copies_of(strike)
	t.check(copies.size() == 4 and copies.all(func(c: CardInstance) -> bool: return c.level == 2), "an upgrade counts for every copy")
	t.check(run_state.pending_level_ups.is_empty(), "David picks no perk for it")
	run_state.card_raise = true
	t.check(run_state.raise_card(run_state.find_instance(t.card("fire_strike"))) != "" and run_state.pending_level_ups.is_empty(),
		"nor for the free level after a boss")
	var perks: Array[PerkData] = [t.lib.perks[&"spell_insight"]] # From an old save.
	for c: CardInstance in copies:
		c.perks.assign(perks)
	_test_old_perk_choices(strike)
	copies = run_state.copies_of(strike)
	var grip: RelicData = db.library.relics[&"stone_grip"]
	t.check(RunOffers.relic_useful(run_state, grip, run_state.heroes()), "the grip fits the Warrior")
	t.check(not RunOffers.relic_useful(run_state, db.library.relics[&"dawn_prism"], run_state.heroes()), "the prism does not")
	run_state.add_relic(grip)
	copies = run_state.copies_of(t.card("earth_strike"))
	t.check(run_state.copies_of(strike).is_empty() and copies.size() == 4, "a relic changes the element of a basic attack")
	t.check(copies.all(func(c: CardInstance) -> bool: return c.level == 2 and c.perks == perks),
		"and it keeps its level and upgrades")
	run_state.start_run(mage, 6)
	run_state.upgrade_spell(t.card("dark_strike"))
	run_state.choose_perk(0)
	run_state.add_relic(db.library.relics[&"dawn_prism"])
	copies = run_state.copies_of(t.card("light_strike"))
	t.check(copies.size() == 8 and copies.all(func(c: CardInstance) -> bool: return c.level == 2), "two sorts become one, at the best level")
