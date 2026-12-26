extends RefCounted
## The rules of the bosses (BossRules) in their weakest and ultimate form, champion elites and
## floor spots. Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const WATER := CardData.Element.WATER
const EARTH := CardData.Element.EARTH
const DARK := CardData.Element.DARK
const CHAIN := CardData.ComboType.CHAIN
const BRIDGE := CardData.ComboType.BRIDGE
const DETONATE := CardData.ComboType.DETONATE

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_data()
	_test_forms()
	_test_devour()
	_test_six_hands()
	_test_fair_duel()
	_test_dizzying_dust()
	_test_floor_spots()
	_test_champions()


func _sim(id: StringName, act: int, layout: BoardLayout = null) -> BattleSim:
	var none: Array[RelicData] = []
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, [], t.lib.encounters[id], 10, none, 5, act, null, {}, layout)
	sim.start()
	return sim


func _steps(sim: BattleSim, step: StringName) -> Array:
	return sim._take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "boss_rule" and e["step"] == step)


func _play(sim: BattleSim, element: int, type: int = CHAIN) -> void:
	sim._count_card(element, 1, type)


## Only the tick of the rule: nobody moves or attacks.
func _to_tick(sim: BattleSim, tick: int) -> void:
	sim.tick = tick
	sim.boss_rules.on_tick(sim)


func _test_data() -> void:
	for id: StringName in [&"worldeater", &"hollow_queen", &"first_champion", &"moth_empress"]:
		var rule: BossRuleData = t.lib.encounters[id].rule
		t.check(rule != null and rule.texts.size() == 3, "%s has a rule with three forms" % id)
		for act in [1, 2, 3, 4]:
			var text := rule.text(act)
			t.check(text != "" and not text.contains("{"), "%s: every number is filled in (%s)" % [id, text])
		t.check(rule.text(4) == rule.text(3), "Eternal has the ultimate form")


func _test_forms() -> void:
	for id: StringName in [&"worldeater", &"hollow_queen", &"first_champion", &"moth_empress"]:
		var hp: Array[int] = []
		for act in [1, 2, 3, 4]:
			var sim := _sim(id, act)
			t.check(sim.boss_rules.boss.is_boss, "%s is the boss in world %d" % [id, act])
			t.check(sim.units.all(func(u: BattleUnit) -> bool: return u.level <= act), "its company grows with the worlds")
			hp.append(sim.boss_rules.boss.max_hp)
		t.check(hp[0] < hp[1] and hp[1] < hp[2], "%s grows: %s" % [id, str(hp)])
	t.check(_sim(&"goblins", 1).boss_rules == null, "no rule in a normal fight")


func _test_devour() -> void:
	var sim := _sim(&"worldeater", 1)
	var boss := sim.boss_rules.boss
	for i in 5:
		_play(sim, FIRE)
	sim.mult.add(1.0, &"spark")
	boss.hp = boss.max_hp / 2
	var before := sim.mult.value()
	var gain := sim.mult.order_gain()
	t.check(is_equal_approx(gain, 1.0), "only the order of the cards counts as combo Mult")
	sim._take_events()
	_to_tick(sim, 300)
	t.check(is_equal_approx(sim.mult.value(), before - gain / 2.0), "world 1: he eats half")
	t.check(_steps(sim, &"bite").size() == 1 and boss.hp > boss.max_hp / 2, "and heals")
	t.check(sim.mult.streak == 5 and sim.mult.last_element == FIRE, "the combo goes on")
	sim = _sim(&"worldeater", 3)
	boss = sim.boss_rules.boss
	for i in 5:
		_play(sim, FIRE)
	_to_tick(sim, 200)
	t.check(is_equal_approx(sim.mult.value(), 1.0), "world 3: he eats everything")
	t.check(is_equal_approx(sim.boss_rules.damage_factor(sim, boss, true), 1.15), "and grows stronger")
	_play(sim, FIRE)
	sim._take_events()
	_to_tick(sim, 400)
	t.check(_steps(sim, &"choke").size() == 1 and boss.stun_ticks == 50, "with nothing to eat he chokes for a turn")


func _test_six_hands() -> void:
	var sim := _sim(&"hollow_queen", 1)
	var rules := sim.boss_rules
	var boss := rules.boss
	t.check(rules.incoming(boss, 1000) == 700, "three closed hands block 30%")
	_play(sim, FIRE)
	_play(sim, FIRE)
	t.check(rules.incoming(boss, 1000) == 800, "an element opens one hand once")
	_play(sim, FIRE, DETONATE)
	_play(sim, WATER, BRIDGE)
	t.check(rules.incoming(boss, 1000) == 1000, "a Detonate and a new element open one each")
	rules.on_cast(sim, boss)
	t.check(rules.incoming(boss, 1000) == 1000, "in world 1 they stay open")
	sim = _sim(&"hollow_queen", 3)
	rules = sim.boss_rules
	boss = rules.boss
	_play(sim, FIRE)
	_play(sim, WATER)
	rules.on_cast(sim, boss)
	t.check(rules.incoming(boss, 1000) == 500 and rules.status(sim)["elements"] == [WATER], "her skill closes the oldest hand")
	_play(sim, FIRE)
	t.check(rules.incoming(boss, 1000) == 600, "its element counts as new again")


func _test_fair_duel() -> void:
	var sim := _sim(&"first_champion", 1)
	sim.mult.add(2.0, &"spark")
	t.check(is_equal_approx(sim.boss_rules.duel_factor(sim), 1.2), "world 1: 10% of the Mult bonus")
	sim.mult.add(50.0, &"spark")
	t.check(is_equal_approx(sim.boss_rules.duel_factor(sim), 1.5), "with a cap")
	sim = _sim(&"first_champion", 3)
	_play(sim, FIRE)
	_play(sim, DARK)
	sim._take_events()
	_to_tick(sim, 1)
	t.check(_steps(sim, &"strike").size() == 1, "world 3: a break makes him strike at once")
	_play(sim, DARK, DETONATE)
	sim.mult.end_detonate()
	sim._take_events()
	_to_tick(sim, 2)
	t.check(_steps(sim, &"strike").is_empty(), "a Detonate does not")


func _test_dizzying_dust() -> void:
	var sim := _sim(&"moth_empress", 3)
	for i in 5:
		_play(sim, FIRE)
	var before := sim.mult.value()
	var same: float = t.lib.rules.mult_same * t.lib.rules.mult_gain_factor(4)
	t.check(is_equal_approx(before, 1.0 + 5 * same), "five cards count")
	t.check(is_equal_approx(sim.mult.preview(FIRE, 1), before), "the preview of the next one shows no gain")
	_play(sim, FIRE)
	t.check(is_equal_approx(sim.mult.value(), before), "the sixth adds nothing")
	t.check(sim.commander.get_status(BattleUnit.Status.POISON) == 1, "and Poisons DAVID")
	_play(sim, DARK)
	t.check(is_equal_approx(sim.mult.value(), 1.0 + 2.5 * same) and sim.mult.streak == 1, "a break keeps half and starts over: %s" % sim.mult.value())
	_play(sim, DARK)
	t.check(is_equal_approx(sim.mult.value(), 1.0 + 3.5 * same), "then cards count again")
	sim = _sim(&"moth_empress", 1)
	for i in 8:
		_play(sim, FIRE)
	t.check(is_equal_approx(sim.mult.value(), 2.4) and sim.commander.get_status(BattleUnit.Status.POISON) == 0,
		"world 1: seven cards count, no poison")


func _test_floor_spots() -> void:
	var layout := BoardLayout.plain()
	for x in BattleSim.BOARD_WIDTH:
		for y in BattleSim.PLAYER_FIRST_ROW:
			layout.spots[Vector2i(x, y)] = BoardLayout.Spot.EMBER
	var sim := _sim(&"worldeater", 3, layout)
	var other: BattleUnit = sim.units.filter(func(u: BattleUnit) -> bool: return not u.is_boss)[0]
	sim._tick_spot(sim.boss_rules.boss)
	sim._tick_spot(other)
	t.check(sim.boss_rules.boss.hp == sim.boss_rules.boss.max_hp and other.hp < other.max_hp, "the floor only hurts the others")


func _test_champions() -> void:
	var found := 0
	for encounter: EncounterData in t.lib.encounters.values():
		if not encounter.champion:
			continue
		found += 1
		var sim := _sim(encounter.id, maxi(encounter.min_act, 2))
		var first: BattleUnit = sim.trick_rules.leader
		var plain := sim._make_unit(first.data, first.level, BattleSim.Team.ENEMY, first.cell)
		t.check(encounter.kind == EncounterData.Kind.ELITE and first.data == encounter.enemies[0].unit and first.max_hp == plain.max_hp
			and first.ability_name == first.data.ability_name, "%s: the former boss does the trick, with its own HP and skill" % encounter.id)
		t.check(sim.units.filter(func(u: BattleUnit) -> bool: return u.data == encounter.enemies[0].unit).size() == 1,
			"%s stands there once" % encounter.id)
	t.check(found == 16, "six former bosses, the Ophan, the Archmage, the Storm Warden, the Grave Caller and six Elite Healers are elites")
