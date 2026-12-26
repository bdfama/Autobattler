extends RefCounted
## The payoff and helper cards of the builds (data/cards/spells/builds): damage that grows with what
## you built up, cards and energy for a kill, more Burn, Mult. Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and _sim().


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_counts()
	_test_cards_this_turn()
	_test_preview()
	_test_kill_bonus()
	_test_helpers()
	_test_texts()


func _fight() -> BattleSim:
	var sim: BattleSim = t._sim([{"card": CardInstance.new(t._class_heroes()[0]), "cell": Vector2i(3, 5)}], "slimes")
	for unit in sim.units:
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		unit.start_block = 0.0
	sim.start()
	for unit in sim.units:
		unit.block = 0
	sim.commander.block = 0
	return sim


func _foe(sim: BattleSim) -> BattleUnit:
	return sim.living(BattleSim.Team.ENEMY)[0]


func _amount(sim: BattleSim, id: String, target: BattleUnit) -> float:
	return (t.card(id).effects[0] as CountDamageEffect).amount_against(sim, target, 0)


func _events(sim: BattleSim, type: String) -> Array:
	return sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == type)


## Every payoff: its damage goes up by its own number when the thing it counts goes up.
func _test_counts() -> void:
	var sim := _fight()
	var foe := _foe(sim)
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	var raise := {
		"flashover": [func() -> void: hero.attacks_made += 5, 5],
		"burn_it_down": [func() -> void: foe.statuses[BattleUnit.Status.BURN] = 4, 4],
		"glacier_slam": [func() -> void: sim.commander.block = 1; hero.block = 2, 3],
		"high_tide": [func() -> void: sim.counts.cards_this_turn = 2, 2],
		"briar_burst": [func() -> void: hero.statuses[BattleUnit.Status.THORNS] = 20, 20],
		"morning_bell": [func() -> void: hero.stats["healing"] += 50, 50],
		"final_ray": [func() -> void: sim.mult.add(2.0, &"cards"), 2],
		"night_harvest": [func() -> void: sim.counts.on_died(foe); sim.counts.on_died(hero), 2],
	}
	for id: String in raise:
		var effect := t.card(id).effects[0] as CountDamageEffect
		var before := _amount(sim, id, foe)
		raise[id][0].call()
		var won := _amount(sim, id, foe) - before
		t.check(is_equal_approx(won, effect.per_count * raise[id][1] / effect.step), "%s grows (%s)" % [id, won])
		t.check(effect.amount > 0.0, "%s also works without its build" % id)
	var lost := _amount(sim, "red_debt", foe)
	sim.lose_hp(sim.commander, PlayerHp.to_points(10), "Test")
	sim.lose_hp(hero, 10, "Test")
	t.check(is_equal_approx(_amount(sim, "red_debt", foe) - lost, 10.0 * (t.card("red_debt").effects[0] as CountDamageEffect).per_count), "Red Debt counts the HP of You only, as the screen shows it")
	var alone := t.card("last_one_standing").effects[0] as CountDamageEffect
	t.check(is_equal_approx(_amount(sim, "last_one_standing", foe), alone.amount + (sim.rules.slots_after(sim.world - 1) - 1) * alone.per_count), "one hero: the other places are empty")
	var grove := t.card("grove_quake").effects[0] as CountDamageEffect
	t.check(is_equal_approx(_amount(sim, "grove_quake", foe), grove.amount + grove.per_count), "one hero stands")


func _test_cards_this_turn() -> void:
	var sim := _fight()
	sim.play_spell(CardInstance.new(t.card("undercurrent")))
	t.check(_events(sim, "draw_request").size() == 1, "Undercurrent draws")
	sim.play_spell(CardInstance.new(t.card("water_strike")))
	t.check(sim.counts.cards_this_turn == 2, "two cards this turn")
	sim.run_turn()
	t.check(sim.counts.cards_this_turn == 0, "a new turn starts at 0")


func _test_preview() -> void:
	var sim := _fight()
	sim.play_spell(CardInstance.new(t.card("water_strike")))
	sim.take_events()
	var card := CardInstance.new(t.card("high_tide"))
	var foe := _foe(sim)
	var aim := Vector2(foe.cell)
	var shown: Dictionary = DamagePreview.card(sim, card, aim)
	var hp := foe.hp
	sim.play_spell(card, null, aim)
	t.check(shown.has(foe.id) and shown[foe.id]["lost"] == hp - foe.hp, "the preview counts the same cards")


func _test_kill_bonus() -> void:
	var sim := _fight()
	var foe := _foe(sim)
	sim.play_spell(CardInstance.new(t.card("fresh_blood")), foe)
	t.check(_events(sim, "draw_request").is_empty(), "no kill, no cards")
	foe.hp = 1
	sim.play_spell(CardInstance.new(t.card("fresh_blood")), foe)
	var events := sim.take_events()
	t.check(not foe.is_alive() and events.any(func(e: Dictionary) -> bool: return e["type"] == "draw_request" and e["count"] == 1)
		and events.any(func(e: Dictionary) -> bool: return e["type"] == "energy_request" and e["amount"] == 1), "a kill gives 1 card and 1 energy")


func _test_helpers() -> void:
	var sim := _fight()
	var foe := _foe(sim)
	sim.add_status(foe, BattleUnit.Status.BURN, 5)
	(t.card("fan_the_flames").effects[1] as MultiplyStatusEffect).apply(sim, sim.commander, 0, foe)
	t.check(foe.get_status(BattleUnit.Status.BURN) == 10, "Fan the Flames doubles Burn")
	(t.card("hold_the_light").effects[1] as ApplyStatusEffect).apply(sim, sim.commander, 0, foe)
	t.check(foe.get_status(BattleUnit.Status.BLIND) == 1, "Hold the Light Blinds")
	var hp := sim.commander.hp
	sim.take_events()
	sim.play_spell(CardInstance.new(t.card("open_vein")))
	t.check(sim.commander.hp < hp and sim.counts.you_lost == hp - sim.commander.hp and _events(sim, "draw_request")[0]["count"] == 2,
		"Open Vein: HP for cards")


func _test_texts() -> void:
	t.check(t.card("open_vein").build_description(1).contains("DAVID loses %d HP" % PlayerHp.to_hp(6)), "a text about You")
	var limited: CountDamageEffect = t.card("burn_it_down").effects[0]
	var burned := BattleUnit.new()
	burned.statuses[BattleUnit.Status.BURN] = 80
	t.check(limited.counted(_fight(), burned) == 50.0 and limited.describe(0).ends_with("(at most 50)"), "Burn It Down counts at most 50 Burn")
	t.check(t.card("burn_it_down").build_description(1).contains(" for each Burn on the target"), "the text names what it counts")
