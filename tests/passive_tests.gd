extends RefCounted
## Passives of enemies (UnitPassives). Part of tests/run_tests.gd.

const BURN := BattleUnit.Status.BURN
const POISON := BattleUnit.Status.POISON
const THORNS := BattleUnit.Status.THORNS
const STRENGTH := BattleUnit.Status.STRENGTH
const STUN := BattleUnit.Status.STUN
const SILENCE := BattleUnit.Status.SILENCE
const SLOW := BattleUnit.Status.SLOW
const BLIND := BattleUnit.Status.BLIND
const WEAK := BattleUnit.Status.WEAK
const POOL: Array[StringName] = [&"fireproof", &"timeless", &"clear_mind", &"sharp_eyes", &"unshaken", &"sealed_wounds",
	&"thornproof", &"rooted", &"watchful", &"spirit_ward", &"thick_hide", &"second_wind", &"grudge", &"hungry"]

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_data()
	_test_draw()
	_test_given()
	_test_second_round()
	_test_refusals()
	_test_burn()
	_test_timeless()
	_test_hits()
	_test_thick_hide()
	_test_second_wind()
	_test_grudge_and_hungry()
	_test_thorns_and_rooted()


func _build(id: StringName = &"goblins") -> BattleSim:
	var none: Array[RelicData] = []
	var heroes := [{"card": CardInstance.new(t.lib.cards[&"thorn_archer"]), "cell": Vector2i(3, 5)}]
	return BattleSim.new(t.lib.rules, 100000, 100000, heroes, t.lib.encounters[id], 10, none, 5, 1)


## A started fight with `ids` on the first enemy, which has plenty of HP and nothing of its own.
func _sim(ids: Array = []) -> BattleSim:
	var sim := _build()
	sim.use_passives({0: ids})
	sim.start()
	for unit in sim.units:
		unit.statuses.clear()
		unit.strength = 0
		unit.shield = 0
		unit.block = 0
		unit.crit_chance = 0
		unit.max_hp = 1000
		unit.hp = 1000
	sim._take_events()
	return sim


func _foe(sim: BattleSim) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[0]


func _said(events: Array, id: StringName) -> int:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == "passive" and e["id"] == id).size()


func _run_turn(sim: BattleSim) -> void:
	sim.end_turn()
	while not sim.finished and not sim.planning:
		sim.step()


func _test_data() -> void:
	t.check(t.lib.passives.size() == POOL.size() and POOL.all(func(id: StringName) -> bool: return t.lib.passives.has(id)),
		"the pool holds the 14 passives")
	for id: StringName in POOL:
		var data: PassiveData = t.lib.passives[id]
		t.check(data.id == id and data.display_name != "" and data.text() != "" and not "{" in data.text(), "%s has a text" % id)
	for pair: Array in [[&"worldeater", [&"fireproof"]], [&"hollow_queen", [&"clear_mind"]],
			[&"first_champion", [&"timeless", &"sharp_eyes"]], [&"moth_empress", [&"unshaken"]]]:
		var fixed: Array[StringName] = []
		fixed.assign(pair[1])
		t.check(t.lib.units[pair[0]].passives == fixed, "%s has its fixed passives" % pair[0])


func _test_draw() -> void:
	var unit: UnitData = t.lib.units[&"first_champion"]
	var rng := RandomNumberGenerator.new()
	var fine := true
	for seed_value in 100:
		rng.seed = seed_value
		var drawn := UnitPassives.draw(unit, 2, rng)
		fine = fine and drawn.size() == 2 and drawn[0] != drawn[1] \
			and drawn.all(func(id: StringName) -> bool: return POOL.has(id) and not unit.passives.has(id))
	t.check(fine, "two different ones, never a fixed one")
	rng.seed = 3
	var all := UnitPassives.draw(unit, 99, rng)
	t.check(all.size() == POOL.size() - unit.passives.size(), "no more than there are")
	rng.seed = 3
	t.check(UnitPassives.draw(unit, 99, rng) == all, "the same seed draws the same")


func _test_given() -> void:
	var sim := _build()
	var foes := sim.living(BattleSim.Team.ENEMY)
	sim.use_passives({0: [&"rooted", &"watchful", &"grudge"], 1: [&"hungry"]})
	t.check(foes[0].passives == ([&"rooted", &"watchful", &"grudge"] as Array[StringName])
		and foes[1].passives == ([&"hungry"] as Array[StringName]), "two units have their own lists")
	var rows := UnitPassives.rows(foes[1])
	t.check(rows.size() == 1 and rows[0]["id"] == &"hungry" and rows[0]["name"] == "Hungry" and "4%" in rows[0]["text"],
		"rows for the screen")


func _test_second_round() -> void:
	var sim := _build()
	sim.use_next_round(t.lib.encounters[&"goblins"])
	sim.use_passives({0: [&"rooted"]})
	sim.use_passives({1: [&"watchful"]}, 2)
	sim.start()
	var first := sim.living(BattleSim.Team.ENEMY)
	t.check(first[0].passives == ([&"rooted"] as Array[StringName]) and first[1].passives.is_empty(), "round 1 has its own")
	for unit in first:
		unit.hp = 0
	sim.take_events()
	var second := sim.living(BattleSim.Team.ENEMY)
	t.check(sim.round == 2 and second[0].passives.is_empty() and second[1].passives == ([&"watchful"] as Array[StringName]),
		"round 2 has its own")


func _test_refusals() -> void:
	for pair: Array in [[&"timeless", STUN], [&"clear_mind", SILENCE], [&"sharp_eyes", BLIND], [&"unshaken", SLOW],
			[&"sealed_wounds", POISON]]:
		var sim := _sim([pair[0]])
		var foe := _foe(sim)
		foe.block = 1
		sim._caster = sim.commander
		var skill := sim.begin_skill()
		sim.add_status(foe, pair[1], 2)
		sim.end_skill(skill)
		t.check(foe.get_status(pair[1]) == 0 and foe.block == 1 and _said(sim.take_events(), pair[0]) == 1,
			"%s refuses before Block" % pair[0])
		sim.add_status(foe, WEAK, 1)
		t.check(foe.get_status(WEAK) == 1, "%s lets the rest land" % pair[0])
		var data := CardData.new()
		var effect := ApplyStatusEffect.new()
		effect.status = pair[1]
		var effects: Array[Effect] = [effect]
		data.effects = effects
		t.check(not UnitPassives.wasted(sim, data), "%s: others can still take it" % pair[0])
		for unit in sim.living(BattleSim.Team.ENEMY):
			unit.passives.append(pair[0])
		t.check(UnitPassives.wasted(sim, data), "%s: a wasted card for the bot" % pair[0])
	var sim := _sim([&"timeless"])
	sim.stun(_foe(sim), 1)
	sim.stun(_foe(sim), sim.turn_ticks())
	t.check(_foe(sim).stun_ticks == 0, "Timeless takes no half or whole Stun")


func _test_burn() -> void:
	var sim := _sim([&"fireproof"])
	var foe := _foe(sim)
	var other := sim.living(BattleSim.Team.ENEMY)[1]
	foe.change_status(BURN, 5)
	other.change_status(BURN, 5)
	sim.end_turn()
	var burnt: Array[String] = []
	while not sim.finished and not sim.planning:
		for event in sim.step():
			if event["type"] == "lose_hp" and event["cause"] == "Burn":
				burnt.append(event["target"])
	t.check(foe.get_status(BURN) == 5 and not burnt.has(foe.id), "Burn stays on the Fireproof one and never ticks")
	t.check(other.get_status(BURN) == 0 and burnt.has(other.id), "the other one burns as ever")


func _test_timeless() -> void:
	var sim := _sim([&"timeless"])
	var foe := _foe(sim)
	var other := sim.living(BattleSim.Team.ENEMY)[1]
	sim.legends.stolen.play(sim)
	t.check(not sim.legends.stolen.misses_turn(foe) and sim.legends.stolen.misses_turn(other), "Stolen Hour does not skip him")
	var plans := EnemyPlans.all(sim)
	var plain := _sim([&"timeless"])
	var expected: Dictionary = EnemyPlans.all(plain)[_foe(plain).id]
	t.check(plans[foe.id]["hits"] == expected["hits"], "and his plan shows")
	t.check(_said(sim.take_events(), &"timeless") == 1, "it says so")


func _hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float, options: Dictionary = {}) -> int:
	var before := target.hp
	sim.deal_damage(source, target, amount, false, options)
	return before - target.hp


func _test_hits() -> void:
	var sim := _sim([&"watchful"])
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var foe := _foe(sim)
	var plain := _hit(sim, hero, foe, 100)
	t.check(plain > 0 and _hit(sim, hero, foe, 100, {"crit": 100}) == plain, "Watchful: no crits")
	sim = _sim([&"spirit_ward"])
	hero = sim.living(BattleSim.Team.PLAYER)[0]
	foe = _foe(sim)
	plain = _hit(sim, hero, foe, 100)
	hero.flags[UnitPassives.SUMMON_HIT] = true
	t.check(absi(_hit(sim, hero, foe, 100) * 2 - plain) <= 1, "Spirit Ward: a summon's hit is halved")
	hero.flags.erase(UnitPassives.SUMMON_HIT)
	var spirit := sim.wisp_cards.ensure_summons(sim).summon(sim, "Spirit", CardData.Element.EARTH, Vector2(3, 3), 10, 100)
	t.check(absi(_hit(sim, spirit, foe, 100) * 2 - plain) <= 2, "and a Spirit's own")


func _test_thick_hide() -> void:
	var sim := _sim([&"thick_hide"])
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var foe := _foe(sim)
	var data := CardData.new()
	data.kind = CardData.Kind.SPELL
	data.element = CardData.Element.FIRE
	var effect := DamageEffect.new()
	effect.amount = 40
	effect.hits = 2
	var effects: Array[Effect] = [effect]
	data.effects = effects
	var card := CardInstance.new(data)
	var seen := DamagePreview.card(sim, card, BattleSim.NO_AIM, foe)
	t.check(not foe.flags.has(UnitPassives.HIDE) and sim.take_events().is_empty(), "a preview changes nothing")
	var first := _hit(sim, hero, foe, 40)
	var second := _hit(sim, hero, foe, 40)
	t.check(first == 0 and second > 0, "the first hit of a turn does nothing")
	t.check(not seen.is_empty() and seen.values()[0]["lost"] > 0, "one hit of the card, not all of them")
	_run_turn(sim)
	foe.flags[UnitPassives.HIDE] = sim.turn - 1
	t.check(_hit(sim, hero, foe, 40) == 0, "and again the next turn")


func _test_second_wind() -> void:
	var sim := _sim([&"second_wind"])
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var foe := _foe(sim)
	for status: BattleUnit.Status in [BURN, POISON, WEAK, SLOW, BLIND, SILENCE, STRENGTH, THORNS]:
		foe.change_status(status, 2)
	sim.stun(foe, sim.turn_ticks())
	foe.hp = 501
	sim.lose_hp(foe, 1, "Burn", hero, false)
	t.check([BURN, POISON, WEAK, SLOW, BLIND, SILENCE, STUN].all(func(s: BattleUnit.Status) -> bool: return foe.get_status(s) == 0)
		and foe.stun_ticks == 0, "Second Wind throws off what harms")
	t.check(foe.get_status(STRENGTH) == 2 and foe.get_status(THORNS) == 2, "the good ones stay")
	foe.change_status(WEAK, 2)
	sim.lose_hp(foe, 1, "Burn", hero, false)
	t.check(foe.get_status(WEAK) == 2 and _said(sim.take_events(), &"second_wind") == 1, "only once")


func _test_grudge_and_hungry() -> void:
	var sim := _sim([&"grudge", &"hungry"])
	var foe := _foe(sim)
	var others := sim.living(BattleSim.Team.ENEMY)
	var data := CardData.new()
	data.kind = CardData.Kind.SPELL
	data.element = CardData.Element.FIRE
	data.combo_type = CardData.ComboType.DETONATE
	sim.play_spell(CardInstance.new(data))
	t.check(foe.get_status(STRENGTH) == 2, "Grudge after a Detonate")
	foe.hp = 500
	sim.lose_hp(others[1], others[1].hp, "Burn", sim.commander, false)
	t.check(foe.hp == 540, "Hungry heals 4% on a death")
	var spirit := sim.wisp_cards.ensure_summons(sim).summon(sim, "Spirit", CardData.Element.EARTH, Vector2(3, 3), 10, 10)
	sim.lose_hp(spirit, 100, "Burn")
	t.check(foe.hp == 540, "a Spirit does not count")
	foe.change_status(POISON, 2)
	sim.lose_hp(sim.living(BattleSim.Team.PLAYER)[0], 100000, "Burn")
	t.check(foe.hp == 540, "Poison stops it")


func _test_thorns_and_rooted() -> void:
	var sim := _sim([&"thornproof", &"rooted"])
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var foe := _foe(sim)
	hero.change_status(THORNS, 5)
	sim.deal_damage(foe, hero, 1, true)
	t.check(foe.hp == foe.max_hp, "Thornproof: Thorns do nothing")
	var other := sim.living(BattleSim.Team.ENEMY)[1]
	sim.deal_damage(other, hero, 1, true)
	t.check(other.hp < other.max_hp, "others are still hurt")
	foe.cell = Vector2i(0, 0)
	other.cell = Vector2i(6, 0)
	sim._aim = Vector2(3, 2)
	sim.pull([foe, other] as Array[BattleUnit])
	t.check(foe.cell == Vector2i(0, 0) and other.cell != Vector2i(6, 0), "Rooted is not pulled")
