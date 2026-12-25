extends RefCounted
## Heroes that arrive above level 1, the Retrain service and level-ups of merged heroes. Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var run_state: Node
var library: ContentLibrary


func _init(p_tests) -> void:
	t = p_tests
	run_state = t.root.get_node("RunState")
	library = t.root.get_node("CardDB").library


func run() -> void:
	var was := HeroMoveData.enabled
	HeroMoveData.enabled = true
	_test_arrival()
	_test_retrain()
	_test_merged()
	HeroMoveData.enabled = was


func _fresh(ids: Array) -> Array[CardInstance]:
	run_state.start_run(library.classes[&"warrior"], 7)
	for hero: CardInstance in run_state.heroes():
		run_state.deck.erase(hero)
	run_state.pending_level_ups.clear()
	run_state.pending_picks.clear()
	var made: Array[CardInstance] = []
	for id: String in ids:
		var hero := CardInstance.new(library.cards[StringName(id)], 1)
		run_state.deck.append(hero)
		made.append(hero)
	return made


func _test_arrival() -> void:
	_fresh([])
	var data: CardData = library.cards[&"wildspark"]
	run_state.pending_picks.append({"kind": &"deck_hero", "options": [data] as Array[CardData], "why": &"fallen",
			"place": Vector2i.ZERO, "level": 3})
	run_state.next_pick()
	run_state.take_pick(run_state.next_pick()["options"].find(data))
	var hero: CardInstance = run_state.find_instance(data)
	t.check(hero.level == 3 and run_state.pending_level_ups.is_empty(), "a new hero above level 1 has no menu")
	t.check(hero.perks.size() == 2 and hero.hero_moves().any(func(m: HeroMoveData) -> bool: return m.is_ultimate()),
			"a choice for every level and the ULTIMATE: %d" % hero.perks.size())

	_fresh([])
	run_state.acquire(data)
	hero = run_state.find_instance(data)
	t.check(hero.level == 1 and hero.perks.size() == 1 and run_state.pending_level_ups.is_empty(), "a bought level 1 hero has no menu")


func _test_retrain() -> void:
	var hero := _fresh(["wildspark"])[0]
	t.check(Retrain.refusal(run_state) != "" and Retrain.heroes(run_state).is_empty(), "nothing to retrain")
	var passive: PerkData = LevelChoice.pool(hero, library).filter(func(p: PerkData) -> bool: return p.skill == &"")[0]
	var card: PerkData = library.perks[StringName("card_%s" % HeroMoveData.cards_of(hero.data.unit, 1)[0].id)]
	hero.perks.append_array([passive, card])
	t.check(Retrain.swappable(hero) == [passive], "a CARD can't be swapped")
	run_state.retrained = false
	run_state.gold = 19
	t.check(Retrain.refusal(run_state) != "", "costs 20 gold")
	run_state.gold = 50
	var offered := Retrain.options(run_state, hero, passive)
	t.check(offered.size() == 3 and offered == Retrain.options(run_state, hero, passive)
			and offered.all(func(p: PerkData) -> bool: return p.passive and p != passive), "the same 3 PASSIVEs")
	t.check(Retrain.take(run_state, hero, passive, offered[1]) != "" and run_state.gold == 30
			and hero.perks == [offered[1], card], "swapped and paid")
	t.check(Retrain.take(run_state, hero, offered[1], Retrain.options(run_state, hero, offered[1])[0]) == ""
			and run_state.gold == 30, "once per shop")


func _test_merged() -> void:
	var made := _fresh(["wildspark", "cryo_frame"])
	var hero := made[0]
	hero.part = made[1].data
	run_state.deck.erase(made[1])
	run_state.level_hero(hero)
	var entry: Dictionary = run_state.pending_level_ups[0]
	var offered: Array = entry["options"]
	t.check(entry["passive"].passive and hero.perks == [entry["passive"]], "a PASSIVE by itself")
	t.check(offered.size() == 3 and offered[0].card == HeroMoveData.cards_of(hero.data.unit, 2)[1].id
			and offered[1].card == HeroMoveData.cards_of(hero.part.unit, 2)[1].id and offered[2].skill != &"",
			"CARD of each half or a SKILL")
	run_state.level_hero(hero)
	var last: Dictionary = run_state.pending_level_ups[1]
	t.check(last.has("ultimate") and last["passive"] != entry["passive"] and hero.perks.size() == 2, "level 3: PASSIVE and ULTIMATE")
	run_state.choose_perk(2)
	t.check(hero.perks.size() == 3, "the chosen SKILL is added")
	run_state.pending_level_ups.clear()
