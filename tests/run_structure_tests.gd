extends RefCounted
## Player HP, fixed decks, hero and skill picks, slots, the line of each world, skips and old saves. Part of tests/run_tests.gd.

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
	_test_gear_level()
	_test_map()
	_test_slots()
	_test_mage_rewards()
	_test_boss_heals()
	_test_skip()
	_test_buy_heal()
	_test_worlds()
	_test_late_content()
	_test_old_saves()
	_test_old_routes()
	_test_offers()
	_test_hp()
	_test_saves()
	_test_upgrades()
	save.saved_decks = decks
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)


func _win(type := MapNode.Type.FIGHT, floor_index := 1) -> void:
	run_state.current_node = run_state.map.filter(func(n: MapNode) -> bool: return n.floor_index == floor_index)[0].index
	var node: MapNode = run_state.map[run_state.current_node]
	node.type = type
	node.encounter = db.library.encounters[&"golem_pair"]
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))


func _kinds() -> Array:
	return run_state.pending_picks.map(func(p: Dictionary) -> StringName: return p["kind"])


func _heroes_of(cards: Array) -> Array:
	return cards.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO and not c.is_totem())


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
	t.check(save.get_deck(warrior) == save.starting_deck(warrior), "an old saved deck falls back")
	var older := PackedStringArray()
	for id: String in ["fire_strike", "fire_strike", "fire_strike", "fire_strike", "water_strike", "water_strike", "water_strike", "water_strike",
			"berserk", "berserk", "berserk", "tidal_guard", "tidal_guard", "tidal_guard"]:
		older.append(id)
	for card: CardData in save.starting_deck(warrior).slice(14):
		older.append(String(card.id))
	older[14] = "flashover"
	save.saved_decks["warrior"] = older
	var moved: Array[CardData] = save.get_deck(warrior)
	t.check(db.library.validate_deck(moved, warrior) == "" and moved.has(t.card("flashover")) and moved.count(t.card("strike")) == 4,
		"a deck from before the Strikes keeps its other cards")
	save.saved_decks.clear()
	t.check(warrior.max_hp == 100 and mage.max_hp == 90 and warrior.deck_cards == 20 and mage.deck_cards == 25
		and warrior.deck_heroes == 5 and mage.deck_heroes == 3, "the class numbers")


func _test_start() -> void:
	for player: PlayerClassData in [warrior, mage]:
		run_state.start_run(player, 7)
		t.check(run_state.draw_pile().size() == player.deck_cards and run_state.heroes().is_empty() and run_state.bag().is_empty()
			and _heroes_of(run_state.reserve).size() == player.deck_heroes, "%s: all combat cards, the rest waits" % player.id)
		var own: Array = run_state.deck.filter(func(c: CardInstance) -> bool: return player.own_cards.has(c.data))
		t.check(own.size() == player.own_cards.size() and own.all(
			func(c: CardInstance) -> bool: return c.own_card), "%s: own cards are marked" % player.id)
		var picks: Array = [&"deck_hero", &"deck_hero", &"deck_skill"] if player.places_heroes else [&"deck_hero", &"deck_skill"]
		t.check(_kinds() == picks, "%s: heroes and then a skill to pick: %s" % [player.id, _kinds()])
	t.check(run_state.hand_size() == 5, "five cards")
	run_state.act = 3
	run_state.floor_offset = 30
	t.check(run_state.hand_size() == 5, "in every world")


func _test_picks() -> void:
	run_state.start_run(warrior, 7)
	var pick: Dictionary = run_state.next_pick()
	var options: Array[CardData] = pick["options"]
	t.check(options.size() == 3 and options.all(func(c: CardData) -> bool: return run_state.reserve.has(c))
		and _heroes_of(options).size() == 3, "three of your heroes")
	t.check(run_state.next_pick()["options"] == options and not run_state.skip_pick() and run_state.take_pick(5) == "",
		"rolled once, can't be skipped")
	var taken: CardData = options[1]
	t.check(run_state.take_pick(1) != "" and run_state.heroes()[0].data == taken and not run_state.reserve.has(taken), "it joins you")
	options = run_state.next_pick()["options"]
	t.check(run_state.next_pick()["kind"] == &"deck_hero" and options.size() == 3 and not options.has(taken), "a second, another hero")
	run_state.take_pick(0)
	t.check(run_state.heroes().size() == 2, "two heroes to start with")
	options = run_state.next_pick()["options"]
	t.check(run_state.next_pick()["kind"] == &"deck_skill" and options.all(func(c: CardData) -> bool: return c.is_gear()), "then a skill")
	run_state.take_pick(0)
	t.check(run_state.next_pick().is_empty() and run_state.bag().size() == 1, "done")
	run_state.reserve.clear()
	run_state._queue_pick(&"deck_skill")
	t.check(run_state.next_pick().is_empty() and run_state.pending_picks.is_empty(), "a pick without options disappears")


## A hero pick shows three, however few heroes the reserve (or an old saved pick) holds.
func _test_full_pick() -> void:
	run_state.start_run(warrior, 1798097718)
	var own: CardData = _heroes_of(run_state.reserve)[0]
	run_state.reserve.assign([own])
	var options: Array = run_state.next_pick()["options"]
	t.check(options.size() == 3 and options[0] == own and options.all(
		func(c: CardData) -> bool: return warrior.starting_deck.has(c)), "filled up from the class deck")
	run_state.pending_picks[0]["options"] = [own] as Array[CardData]
	t.check(run_state.next_pick()["options"].size() == 3, "a saved short pick too")


func _test_death() -> void:
	run_state.start_run(warrior, 13)
	run_state.pending_picks.clear()
	var cards: Array = _heroes_of(run_state.reserve)
	for i in 3:
		run_state.acquire(cards[i])
	var heroes: Array = run_state.heroes()
	var dead: CardInstance = heroes[0]
	var revived: CardInstance = heroes[1]
	var alive: CardInstance = heroes[2]
	dead.level = 4
	dead.bond = BondData.LOVE
	dead.part = cards[3]
	revived.level = 3
	alive.level = 2
	run_state.pending_level_ups.clear()
	run_state.pending_level_ups.append({"card": dead, "options": []})
	var skill := CardInstance.new(db.library.cards[&"fire_attack"])
	run_state.deck.append(skill)
	run_state.equip(skill, dead)
	skill.locked = true
	run_state.place_hero(dead, Vector2i(0, 6))
	run_state.place_hero(revived, Vector2i(1, 6))
	run_state.current_node = run_state.map.filter(func(n: MapNode) -> bool: return n.floor_index == 1)[0].index
	run_state.map[run_state.current_node].type = MapNode.Type.FIGHT
	run_state.map[run_state.current_node].encounter = db.library.encounters[&"golem_pair"]
	var fallen: Array[CardInstance] = [dead, revived]
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp), fallen, {revived: 0.5})
	t.check(not run_state.deck.has(dead) and not run_state.board.values().has(dead) and run_state.beloved() == null
		and run_state.pending_level_ups.is_empty(), "a fallen hero is gone, with its love")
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
	t.check(run_state.heroes().back().level == 2 and run_state.pending_level_ups.size() == 1, "with its perk")
	t.check(run_state.replacement_level(0, 3) == 1 and run_state.replacement_level(4, 3) == 2
		and run_state.replacement_level(2, 1) == 1, "replacement levels")


## However many heroes fall against the boss: one choice out of three.
func _test_one_hero_pick() -> void:
	run_state.start_run(warrior, 21)
	run_state.pending_picks.clear()
	run_state.current_node = run_state.map.filter(func(n: MapNode) -> bool: return n.type == MapNode.Type.BOSS)[0].index
	run_state.map[run_state.current_node].encounter = db.library.encounters[&"golem_pair"]
	var team: Array[CardInstance] = []
	for card: CardData in run_state.reserve.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO).slice(0, 2):
		run_state.acquire(card)
		team.append(run_state.heroes().back())
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp), team, {})
	t.check(team.size() == 2 and _kinds() == [&"deck_hero"] and run_state.next_pick()["why"] == &"boss"
		and run_state.next_pick()["options"].size() == 3, "two fell and the boss pays a hero: one pick of three: %s" % [_kinds()])
	run_state.take_pick(0)
	t.check(run_state.next_pick().is_empty(), "and that is all")


func _test_gear_level() -> void:
	run_state.start_run(warrior, 14)
	var skill: CardData = db.library.cards[&"fire_attack"]
	t.check(run_state.level_after_acquire(skill) == 1, "new while it waits in the reserve")
	run_state.acquire(skill)
	t.check(run_state.level_after_acquire(skill) == 2, "then a level up")
	run_state.acquire(skill)
	t.check(run_state.bag().size() == 1 and run_state.bag()[0].level == 2, "one skill, level 2")


func _test_map() -> void:
	run_state.start_run(warrior, 5)
	var rules: GameRules = run_state.rules
	t.check(rules.worlds_per_run == 4 and rules.map_floors == 4 and rules.act_names.size() == 4, "four worlds of four places")
	var bad := {}
	var twins := 0
	var repeats := 0
	for p_seed in range(1, 41):
		run_state.start_run(warrior if p_seed % 2 == 0 else mage, p_seed)
		var bosses := {}
		var met := {}
		for world in 4:
			var types: Array = run_state.map.map(func(n: MapNode) -> MapNode.Type: return n.type)
			if types != [MapNode.Type.FIGHT, MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
				bad["types"] = types
			for i in 4:
				var node: MapNode = run_state.map[i]
				var next: Array = [] if i == 3 else [i + 1]
				if node.floor_index != i or Array(node.next) != next or node.encounter == null or not is_equal_approx(node.x, (i + 0.5) / 4.0):
					bad["node"] = i
			twins += int(run_state.map[0].encounter.main_element() == run_state.map[1].encounter.main_element())
			for i in 3:
				var id: StringName = run_state.map[i].encounter.id
				var kind: EncounterData.Kind = run_state.map[i].encounter.kind
				var fitting: Array = db.encounters_for(kind, run_state.floor_offset + i + 1,
						rules.content_world(run_state.act, i + 1))
				repeats += int(met.has(id) and fitting.any(func(e: EncounterData) -> bool: return not met.has(e.id)))
				met[id] = true
			bosses[run_state.boss_encounter().id] = true
			run_state.start_next_act()
		if bosses.size() != 4:
			bad["bosses"] = p_seed
	t.check(bad.is_empty(), "every world is one line: %s" % [bad])
	t.check(twins == 0, "the two normal fights have different elements (%d)" % twins)
	t.check(repeats == 0, "no fight twice while another is left (%d)" % repeats)
	t.check(run_state.is_eternal() and run_state.map.size() == 4, "Eternal has the same shape")
	t.check(MapNode.TYPE_NAMES[MapNode.Type.ELITE] == "Epic", "the elite is called Epic")


## The slots at the start and after each boss; the hero pick that comes with each.
func _test_slots() -> void:
	run_state.start_run(warrior, 21)
	run_state.pending_picks.clear()
	var slots: Array = [run_state.board_limit()]
	for world in 6:
		t.check(run_state.places_to_hero_pick() == (4 if world < 4 else 0), "world %d: fights to the next hero" % (world + 1))
		_win(MapNode.Type.FIGHT, 0)
		_win(MapNode.Type.FIGHT, 1)
		_win(MapNode.Type.ELITE, 2)
		t.check(_kinds().is_empty() and run_state.places_to_hero_pick() == (1 if world < 4 else 0), "no hero before the boss")
		_win(MapNode.Type.BOSS, 3)
		slots.append(run_state.board_limit())
		t.check(_kinds() == ([&"deck_hero"] if world < 4 else []), "a hero with every new slot: %s" % [_kinds()])
		if world < 4:
			t.check(run_state.pending_picks[0]["why"] == &"boss" and run_state.pending_picks[0]["world"] == world + 1, "from the boss")
		run_state.pending_picks.clear()
		run_state.start_next_act()
	t.check(slots == [2, 3, 4, 5, 6, 6, 6], "the hero slots: %s" % [slots])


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
	var boss: Array = run_state.choices_ahead()[3].map(func(c: Dictionary) -> StringName: return c["id"])
	t.check(boss[0] == &"spells" and not boss.has(&"hero") and run_state.places_to_hero_pick() == 4, "the map says spells: %s" % [boss])
	t.check(run_state.spell_merge_limit() == 2 and run_state.merged_spells().is_empty(), "room for two merged spells")
	_merge_two()
	_merge_two()
	t.check(run_state.merged_spells().size() == 2 and _merge_two() == run_state.NO_SPELL_ROOM
		and run_state.merged_spells().size() == 2, "no third one")
	var strikes: Array = run_state.deck.filter(func(c: CardInstance) -> bool: return not c.own_card and not c.data.is_merged_spell() and c.data.is_castable())
	t.check(not run_state.can_merge_spells(strikes[0], strikes[1]) and run_state.spell_merge_preview(strikes[0], strikes[1]) == null, "full")
	_win(MapNode.Type.BOSS, 3)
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
	run_state.current_node = 3
	run_state.finish_battle("player", PlayerHp.to_points(20), [] as Array[CardInstance], {hero: 0.6})
	t.check(run_state.hp == run_state.max_hp and hero.wound == 0.0, "the boss falls and everyone is whole")


func _skip_to_second(player: PlayerClassData, p_seed: int) -> void:
	run_state.start_run(player, p_seed)
	run_state.pending_picks.clear()
	t.check(not run_state.can_skip() and not run_state.skip_fight(), "the first fight can't be skipped")
	run_state.current_node = 0
	run_state.map[0].encounter = db.library.encounters[&"golem_pair"]
	run_state.finish_battle("player", PlayerHp.to_points(run_state.hp))


func _test_skip() -> void:
	var save_script: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = save_script.file_path
	save_script.file_path = "user://run_structure_test.json"
	for player: PlayerClassData in [warrior, mage]:
		var seen := {}
		var last: StringName = &""
		var again := 0
		for p_seed in range(1, 21):
			run_state.start_run(player, p_seed)
			last = run_state.skip_bonus["id"]
			for world in 5:
				run_state.start_next_act()
				seen[run_state.skip_bonus["id"]] = true
				again += int(run_state.skip_bonus["id"] == last)
				last = run_state.skip_bonus["id"]
		t.check(seen.size() == 3 and again == 0, "%s: three bonuses, never twice in a row (%d)" % [player.id, again])
		var bonuses: Array = [{"id": &"gold"}, {"id": &"relic"}]
		for kind: StringName in [&"heroes", &"cards", &"recipes"]:
			bonuses.append({"id": &"pack", "pack": kind})
		for bonus: Dictionary in bonuses:
			var label := "%s skip %s" % [player.id, bonus]
			_skip_to_second(player, 3)
			if bonus["id"] == &"pack" and run_state._pack_pool(bonus["pack"]).size() < run_state.rules.pack_options:
				continue
			run_state.skip_bonus = bonus
			run_state.blessings.append({"relic": db.library.relics[&"stone_grip"], "fights": 2})
			run_state.merges_left = 0
			var gold: int = run_state.gold
			var chest: int = run_state.chest_turns
			t.check(run_state.can_skip() and run_state.can_skip(1) and not run_state.can_skip(2), "%s: from here" % label)
			t.check(run_state.skip_fight() and run_state.current_node == 1 and run_state.skipped == ([1] as Array[int])
				and run_state.visited.back() == 1 and run_state.available_nodes() == ([2] as Array[int])
				and not run_state.can_skip(), "%s: passed" % label)
			t.check(run_state.blessings[0]["fights"] == 2 and run_state.merges_left == 0 and run_state.chest_turns == chest,
				"%s: nothing else moves" % label)
			var offer: Dictionary = run_state.skip_offer
			save_script.checkpoint("map")
			run_state.skip_offer = {}
			run_state.skip_bonus = {}
			t.check(save_script.resume() == "map" and run_state.skip_offer == offer and run_state.skip_bonus == bonus
				and run_state.skipped == ([1] as Array[int]) and run_state.current_node == 1, "%s: saved" % label)
			if bonus["id"] == &"gold":
				t.check(run_state.gold == gold + 90 and run_state.skip_offer.is_empty(), "%s: 90 gold" % label)
				continue
			var kind: StringName = bonus.get("pack", bonus["id"])
			t.check(run_state.gold == gold and run_state.skip_offer["kind"] == kind and run_state.skip_offer["options"].size() == 3,
				"%s: three to choose from" % label)
			var relics: int = run_state.relics.size()
			t.check(run_state.take_skip_offer(7) == "" and run_state.take_skip_offer(0) != "" and run_state.skip_offer.is_empty()
				and run_state.take_skip_offer(0) == "", "%s: one is taken" % label)
			if kind == &"relic":
				t.check(run_state.relics.size() == relics + 1, "%s: a relic" % label)
		_skip_to_second(player, 3)
		run_state.skip_bonus = {"id": &"relic"}
		run_state.skip_fight()
		run_state.drop_skip_offer()
		t.check(run_state.skip_offer.is_empty(), "a bonus can be left")
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


func _test_buy_heal() -> void:
	run_state.start_run(warrior, 4)
	run_state.acquire(db.library.cards[&"briarwyn"])
	var hero: CardInstance = run_state.heroes()[0]
	run_state.gold = 100
	t.check(not run_state.needs_healing() and not run_state.buy_heal() and run_state.gold == 100, "nobody is hurt")
	hero.wound = 0.9
	t.check(run_state.needs_healing() and run_state.buy_heal() and is_equal_approx(hero.wound, 0.4) and run_state.gold == 60, "a hero")
	run_state.hp = 10
	t.check(run_state.buy_heal() and run_state.hp == 60 and hero.wound == 0.0 and run_state.gold == 20, "as often as you like")
	t.check(not run_state.buy_heal() and run_state.hp == 60 and run_state.gold == 20, "short of gold")


## Sets the number of worlds of a run, as the rules do on load.
func _set_worlds(worlds: int) -> void:
	db.library.rules.worlds_per_run = worlds
	BossRuleData.worlds = worlds


func _stand_on(floor_in_world: int) -> void:
	run_state.current_node = run_state.map.filter(
		func(n: MapNode) -> bool: return n.floor_index == floor_in_world - 1)[0].index


func _test_worlds() -> void:
	var normal: int = db.library.rules.worlds_per_run
	for worlds: int in [2, 3, 4]:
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
			and run_state.eternal_score() == 0 and run_state.total_floor() == worlds * 4 + 1,
			"%d worlds, then Eternal" % worlds)
		t.check(BossRuleData.form_of(run_state.act) == 2, "Eternal has the ultimate form")
	_set_worlds(normal)


## Cards and enemies of world 3 still turn up in a run of two worlds.
func _test_late_content() -> void:
	var rules: GameRules = db.library.rules
	var normal := rules.worlds_per_run
	_set_worlds(2)
	t.check(rules.content_world(1, 4) == 1 and rules.content_world(2, 2) == 2 and rules.content_world(2, 3) == 3
		and rules.content_world(3, 1) == 3 and rules.content_world(5, 1) == 5, "world 3 content from place 3 of world 2")
	var met := {}
	var early := {}
	for p_seed in range(1, 61):
		run_state.start_run(warrior, p_seed)
		run_state.start_next_act()
		for node: MapNode in run_state.map:
			if node.encounter != null and node.encounter.min_act == 3:
				(met if node.floor_index >= 2 else early)[node.encounter] = true
	t.check(not met.is_empty() and early.is_empty(), "late enemies: %d, early %d" % [met.size(), early.size()])
	var totem: CardData = db.library.cards[&"prism_totem"]
	run_state.start_run(mage, 22)
	run_state.start_next_act()
	_stand_on(2)
	t.check(not run_state._suits(totem), "no Prism Totem before place 3")
	_stand_on(3)
	t.check(run_state._suits(totem), "from place 3 on")
	_set_worlds(4)
	t.check(not run_state._suits(totem) and rules.content_world(2, 4) == 2 and rules.content_world(3, 1) == 3,
		"four worlds change nothing")
	_set_worlds(normal)


## Saves of the game with three worlds.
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
	_set_worlds(4)
	save_script.checkpoint("rest")
	t.check(save_script.resume() == "map" and run_state.act == 2 and run_state.current_node == -1 and run_state.map.size() == 4
		and run_state.floor_offset == 4 and run_state.gold == 123 and run_state.deck.size() == deck, "the world starts again")
	var bosses := {run_state.final_boss_id: true}
	for id: StringName in run_state.boss_ids:
		bosses[id] = true
	t.check(run_state.boss_ids.size() == 3 and run_state.boss_ids[0] == first and bosses.size() == 4
		and run_state.boss_encounter().id == run_state.boss_ids[1], "three different bosses before the last")
	t.check(save_script.resume() == "map", "and saves as usual")
	# Boss of world 1 beaten, in the shop.
	run_state.start_run(warrior, 32)
	_old_map()
	run_state.current_node = 9
	run_state.pending_next_act = true
	save_script.checkpoint("shop")
	t.check(save_script.resume() == "map" and run_state.act == 2 and not run_state.pending_next_act
		and run_state.current_node == -1 and run_state.map.size() == 4 and run_state.total_floor() == 5, "the next world")
	# More heroes on the board than fit, with fewer slots than an old run had.
	run_state.start_run(warrior, 33)
	var heroes: Array = _heroes_of(run_state.reserve)
	for i in 3:
		run_state.acquire(heroes[i])
		run_state.board[Vector2i(i, 6)] = run_state.heroes().back()
	_old_map()
	save_script.checkpoint("map")
	t.check(save_script.resume() == "map" and run_state.board.size() == 2 and run_state.bench().size() == 1, "one to the bench")
	# Won before, in the old Eternal.
	run_state.start_run(warrior, 34)
	run_state.act = 3
	run_state.cleared_all_acts = true
	_old_map()
	run_state.current_node = 4
	save_script.checkpoint("map")
	var gems: int = save.gems
	t.check(save_script.resume() == "map" and run_state.act == 5 and run_state.is_eternal() and run_state.cleared_all_acts
		and run_state.map.size() == 4 and run_state.eternal_score() == 0 and save.gems == gems, "it goes on as Eternal")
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
	t.check(run_state.shop_offers()["gear"].any(func(c: CardData) -> bool: return run_state.reserve.has(c)),
		"your other skills turn up in the shop")
	run_state.current_node = 0
	var rest: Array[StringName] = run_state.rest_options()
	t.check(rest.slice(0, 2) == [&"rest", &"recruit"], "the campfire recruits: %s" % [rest])
	run_state.pending_picks.clear()
	t.check(run_state.rest_recruit() and _kinds() == [&"recruit"], "and queues the pick")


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
	run_state.start_run(warrior, 12)
	var options: Array[CardData] = run_state.next_pick()["options"]
	save_script.checkpoint("map")
	run_state.pending_picks.clear()
	t.check(save_script.resume() == "map", "resumes")
	t.check(_kinds() == [&"deck_hero", &"deck_hero", &"deck_skill"] and run_state.next_pick()["options"] == options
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


func _test_upgrades() -> void:
	run_state.start_run(warrior, 6)
	var strike: CardData = t.card("strike")
	run_state.pending_level_ups.clear()
	run_state.upgrade_spell(strike)
	var copies: Array = run_state.copies_of(strike)
	t.check(copies.size() == 4 and copies.all(func(c: CardInstance) -> bool: return c.level == 2), "an upgrade counts for every copy")
	run_state.choose_perk(0)
	var perks: Array = copies[0].perks.duplicate()
	var grip: RelicData = db.library.relics[&"stone_grip"]
	t.check(run_state._relic_useful(grip, run_state.heroes()), "the grip fits the Warrior")
	t.check(not run_state._relic_useful(db.library.relics[&"dawn_prism"], run_state.heroes()), "the prism does not")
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
