extends RefCounted
## Player HP, fixed decks, hero and skill picks, and places. Part of tests/run_tests.gd.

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
	_test_gear_level()
	_test_wins()
	_test_places()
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
		t.check(deck.size() == player.deck_cards + player.deck_skills + player.deck_heroes, "%s deck size" % player.id)
		t.check(save.get_deck(player) == deck, "%s gets it" % player.id)
		var without: Array[CardData] = deck.duplicate()
		var own: CardData = player.own_cards[0]
		without[without.find(own)] = t.card("poison_cloud")
		t.check(db.library.validate_deck(without, player).contains("always have"), "own cards can't be taken out")
		var more: Array[CardData] = deck.duplicate()
		more[more.rfind(t.card("war_cry" if player == warrior else "focus"))] = own
		t.check(db.library.validate_deck(more, player).contains("Max"), "nor added")
		var short: Array[CardData] = deck.slice(1)
		t.check(db.library.validate_deck(short, player).contains("combat cards"), "groups are counted apart")
	save.saved_decks["warrior"] = PackedStringArray(["war_cry", "wildspark"])
	t.check(save.get_deck(warrior) == save.starting_deck(warrior), "an old saved deck falls back")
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
			func(c: CardInstance) -> bool: return c.uses_left == -1 and c.max_uses_now() == -1), "%s: own cards never run out" % player.id)
		t.check(_kinds() == [&"deck_hero", &"deck_skill"], "a hero and then a skill to pick")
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


func _test_gear_level() -> void:
	run_state.start_run(warrior, 14)
	var skill: CardData = db.library.cards[&"fire_attack"]
	t.check(run_state.level_after_acquire(skill) == 1, "new while it waits in the reserve")
	run_state.acquire(skill)
	t.check(run_state.level_after_acquire(skill) == 2, "then a level up")
	run_state.acquire(skill)
	t.check(run_state.bag().size() == 1 and run_state.bag()[0].level == 2, "one skill, level 2")


func _test_wins() -> void:
	run_state.start_run(warrior, 8)
	run_state.pending_picks.clear()
	t.check(run_state.power == 1.0, "a run starts at Power x1")
	_win()
	_win()
	var rules: GameRules = run_state.rules
	t.check(is_equal_approx(run_state.power, pow(rules.power_per_win, 2)), "every win adds Power")
	t.check(_kinds().is_empty(), "nothing on the second place, however many wins")
	_win(MapNode.Type.BOSS)
	t.check(_kinds().is_empty(), "nor after a boss there")
	t.check(is_equal_approx(run_state.power, pow(rules.power_per_win, 2) * rules.power_per_boss), "a boss more")
	run_state.power = 0.0
	run_state.act = 3
	run_state.settle_power()
	t.check(run_state.power > 1.5, "a save from before the Power gets it: %s" % run_state.power)
	run_state.act = 1
	_win(MapNode.Type.ELITE, 2)
	t.check(_kinds() == [&"deck_hero", &"recruit"], "the third place and the elite: %s" % [_kinds()])
	_win(MapNode.Type.FIGHT, 3)
	t.check(_kinds().size() == 2, "once per world")
	run_state.start_next_act()
	run_state.pending_picks.clear()
	# Any kind of place counts: a shop as the third gives it on arrival, a fight only when won.
	for type: MapNode.Type in [MapNode.Type.SHOP, MapNode.Type.REST, MapNode.Type.WELL, MapNode.Type.TREASURE, MapNode.Type.FIGHT]:
		run_state.world_pick_given = false
		run_state.pending_picks.clear()
		var third: MapNode = run_state.map.filter(func(n: MapNode) -> bool: return n.floor_index == 2)[0]
		third.type = type
		run_state.enter_node(third.index)
		t.check(_kinds() == ([] if type == MapNode.Type.FIGHT else [&"deck_hero"]), "third place, type %d" % type)
	run_state.pending_picks.clear()
	# A save from the old rule: passed the place with too few wins, or with the pick already given.
	run_state.settle_place_pick()
	t.check(not run_state.world_pick_given and run_state.places_to_hero_pick() == 1, "still coming, at the next place")
	run_state.visited.clear()
	for i in 3:
		run_state.map[i].type = MapNode.Type.FIGHT
		run_state.visited.append(i)
	run_state.settle_place_pick()
	t.check(run_state.world_pick_given, "already given after three wins")
	run_state.pending_picks.clear()
	run_state._queue_pick(&"recruit")
	var options: Array[CardData] = run_state.next_pick()["options"]
	t.check(options.size() == 3 and _heroes_of(options).size() == 3
		and options.all(func(c: CardData) -> bool: return not run_state.reserve.has(c)), "recruits are not from your deck")
	t.check(run_state.skip_pick() and run_state.pending_picks.is_empty(), "a recruit can be turned down")


func _test_places() -> void:
	run_state.start_run(warrior, 9)
	var cards: Array[CardData] = _heroes_of(db.cards_for(warrior)).filter(
		func(c: CardData) -> bool: return not run_state.reserve.has(c))
	cards.sort_custom(func(a: CardData, b: CardData) -> bool: return a.id < b.id)
	for i in 7:
		run_state.acquire(cards[i])
	t.check(run_state.heroes().size() == 7 and run_state.roster_limit() == 7, "seven heroes")
	var extra: CardData = cards[7]
	t.check(not run_state.can_acquire(extra) and run_state.acquire(extra).contains("full") and run_state.heroes().size() == 7,
		"no eighth")
	t.check(run_state.can_acquire(cards[0]) and run_state._recruit_pool().all(
		func(c: CardData) -> bool: return run_state.find_instance(c) != null), "only ones you own")
	var limits: Array = []
	for act in [1, 2, 3, 4, 6, 7, 12]:
		run_state.act = act
		limits.append(run_state.board_limit())
	t.check(limits == [3, 4, 5, 5, 5, 6, 6], "board limits: %s" % [limits])
	run_state.act = 1
	var heroes: Array = run_state.heroes()
	for i in 4:
		t.check(run_state.place_hero(heroes[i], Vector2i(i, 6)) == (i < 3), "hero %d" % i)
	var totem := CardInstance.new(db.library.cards[&"stone_totem"])
	run_state.deck.append(totem)
	t.check(run_state.place_hero(totem, Vector2i(5, 6)), "totems don't count")
	t.check(run_state.place_cost(heroes[0]) == 0 and run_state.place_cost(totem) == totem.get_cost() and heroes[0].get_cost() > 0,
		"heroes are free to place")


func _test_offers() -> void:
	run_state.start_run(warrior, 10)
	for i in 20:
		t.check(_heroes_of(run_state.reward_cards(4)).is_empty(), "no heroes after a fight")
		t.check(run_state.shop_offers()["heroes"].all(
			func(c: CardData) -> bool: return not run_state.reserve.has(c)), "shop heroes are recruits")
	t.check(run_state.reward_cards(4).any(func(c: CardData) -> bool: return run_state.reserve.has(c) and c.is_gear()),
		"your other skills turn up")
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
	run_state.finish_battle("player", PlayerHp.to_points(40) - 3)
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
	run_state.world_pick_given = true
	save_script.checkpoint("map")
	run_state.pending_picks.clear()
	run_state.world_pick_given = false
	t.check(save_script.resume() == "map", "resumes")
	t.check(_kinds() == [&"deck_hero", &"deck_skill"] and run_state.next_pick()["options"] == options
		and run_state.world_pick_given and run_state.draw_pile().any(func(c: CardInstance) -> bool: return c.unlimited), "picks are saved")
	run_state.max_hp = 700
	run_state.hp = 351
	save_script.checkpoint("map")
	t.check(save_script.resume() == "map" and run_state.max_hp == 100 and run_state.hp == 51, "old HP is converted")
	save_script.clear()
	save_script.file_path = file
	run_state.owns_save = false


func _test_upgrades() -> void:
	run_state.start_run(warrior, 6)
	var strike: CardData = t.card("fire_strike")
	run_state.pending_level_ups.clear()
	run_state.upgrade_spell(strike)
	var copies: Array = run_state.copies_of(strike)
	t.check(copies.size() == 4 and copies.all(func(c: CardInstance) -> bool: return c.level == 2), "an upgrade counts for every copy")
	t.check(run_state.pending_level_ups[0]["options"].all(func(p: PerkData) -> bool: return p.spell_uses == 0),
		"no extra uses for a card without a limit")
	run_state.choose_perk(0)
	var perks: Array = copies[0].perks.duplicate()
	var grip: RelicData = db.library.relics[&"stone_grip"]
	t.check(run_state._relic_useful(grip, run_state.heroes()), "the grip fits the Warrior")
	t.check(not run_state._relic_useful(db.library.relics[&"dawn_prism"], run_state.heroes()), "the prism does not")
	run_state.add_relic(grip)
	copies = run_state.copies_of(t.card("earth_strike"))
	t.check(run_state.copies_of(strike).is_empty() and copies.size() == 4, "a relic changes the element of a basic attack")
	t.check(copies.all(func(c: CardInstance) -> bool: return c.level == 2 and c.perks == perks and c.max_uses_now() < 0),
		"and it keeps its level and upgrades")
	run_state.start_run(mage, 6)
	run_state.upgrade_spell(t.card("dark_strike"))
	run_state.choose_perk(0)
	run_state.add_relic(db.library.relics[&"dawn_prism"])
	copies = run_state.copies_of(t.card("light_strike"))
	t.check(copies.size() == 8 and copies.all(func(c: CardInstance) -> bool: return c.level == 2), "two sorts become one, at the best level")
