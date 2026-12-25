extends RefCounted
## The money PASSIVEs (MoneyRules): bench gold, War Chest and Golden Edge.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_bench_pay()
	_test_no_pay()
	_test_war_chest()
	_test_golden_edge()


func _hero(rules: Array, level: int = 1) -> CardInstance:
	var card := CardInstance.new(t.card("tide_guardian"), level)
	for rule: String in rules:
		card.perks.append(load("res://data/perks/%s.tres" % rule))
	return card


func _sim(field: Array = []) -> BattleSim:
	var card := CardInstance.new(t.card("tide_guardian"))
	for rule: String in field:
		card.perks.append(load("res://data/perks/%s.tres" % rule))
	var sim := BattleSim.new(t.lib.rules, 200, 200, [{"card": card, "cell": Vector2i(1, 6)}],
		t.lib.encounters[&"slimes"], 1, [], 1)
	return sim


## Kills every enemy, so the fight is won.
func _win(sim: BattleSim) -> int:
	var foes := sim.living(BattleSim.Team.ENEMY)
	for foe in foes:
		sim.lose_hp(foe, 100000, "test", null, false)
	sim.run_to_end()
	return foes.size()


func _bench_gold(sim: BattleSim) -> int:
	var total := 0
	for row in sim.gold_rows():
		if row["kind"] == GoldRules.BENCH:
			total += row["amount"]
			t.check(row["name"] != "", "a bench row has a name")
	return total


func _test_bench_pay() -> void:
	var sim := _sim()
	sim.use_purse(75)
	var bench: Array[CardInstance] = [_hero(["side_job"], 2), _hero(["moneylender"]), _hero(["side_job"], 3)]
	sim.set_bench(bench)
	sim.set_bench(bench)
	sim.start()
	_win(sim)
	t.check(sim.winner == "player" and _bench_gold(sim) == 36 + 9,
		"Side Job and Moneylender pay, only the bench places: %d" % _bench_gold(sim))
	sim = _sim()
	sim.use_purse(900)
	sim.set_bench([_hero(["moneylender"], 2), _hero(["bookmaker"], 3)] as Array[CardInstance])
	sim.start()
	var dead := _win(sim)
	t.check(_bench_gold(sim) == 30 + 9 * dead, "Moneylender's cap and Bookmaker: %d, %d dead" % [_bench_gold(sim), dead])
	t.check(sim.gold_earned() >= _bench_gold(sim), "bench gold counts as earned")


func _test_no_pay() -> void:
	var sim := _sim()
	sim.set_bench([_hero(["side_job"])] as Array[CardInstance])
	sim.set_bench([] as Array[CardInstance])
	sim.start()
	_win(sim)
	t.check(_bench_gold(sim) == 0, "a new bench replaces the old one")
	sim = _sim()
	sim.set_bench([_hero(["side_job"])] as Array[CardInstance])
	sim.start()
	sim.lose_hp(sim.commander, 100000, "test", null, false)
	sim.run_to_end()
	t.check(sim.winner != "player" and _bench_gold(sim) == 0, "a lost fight pays nothing")
	sim = _sim(["side_job"])
	sim.start()
	_win(sim)
	t.check(_bench_gold(sim) == 0, "a hero on the field gets nothing from a bench rule")


func _strength(sim: BattleSim) -> int:
	return sim.living(BattleSim.Team.PLAYER)[0].strength_total()


func _test_war_chest() -> void:
	var bench: Array[CardInstance] = [_hero(["war_chest"])]
	var sim := _sim()
	var base := _strength(sim)
	sim.use_purse(60)
	sim.set_bench(bench)
	t.check(_strength(sim) == base + 2, "War Chest, purse first")
	sim.set_bench(bench)
	t.check(_strength(sim) == base + 2, "it does not stack with itself")
	sim.use_purse(500)
	t.check(_strength(sim) == base + 4, "War Chest follows a later purse, capped")
	sim.set_bench([] as Array[CardInstance])
	t.check(_strength(sim) == base, "an empty bench takes it back")
	sim = _sim()
	sim.set_bench(bench)
	sim.use_purse(60)
	t.check(_strength(sim) == base + 2, "War Chest, bench first")


func _test_golden_edge() -> void:
	var sim := _sim(["golden_edge"])
	sim.start()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	hero.crit_chance = 0
	var hit := func(purse: int) -> int:
		sim.use_purse(purse)
		foe.max_hp = 100000
		foe.hp = 100000
		foe.block = 0
		sim.deal_damage(hero, foe, 50.0, true)
		return 100000 - foe.hp
	var plain: int = hit.call(0)
	var some: int = hit.call(45)
	var most: int = hit.call(5000)
	t.check(some == plain + 2 and most == plain + 6, "Golden Edge follows the purse: %d, %d, %d" % [plain, some, most])
