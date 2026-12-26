extends RefCounted
## The Mult on damage and how it grows. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_bridge_card_mult() -> void:
	var fire := CardData.Element.FIRE
	var bridge := CardData.ComboType.BRIDGE
	var emit := func(_type: String, _data: Dictionary) -> void: pass
	var small := t.lib.rules.mult_bridge_card
	var mult := TeamMult.new(t.lib.rules, emit)
	t.check(small > 0.0 and is_equal_approx(mult.preview(fire, 1, bridge), 1.0 + small) and mult.value() == 1.0, "the preview shows the Bridge gain")
	mult.count_card(fire, 1, bridge)
	t.check(is_equal_approx(mult.value(), 1.0 + small), "a Bridge gives a little, also without a combo")
	mult.scale_gains(2.0)
	t.check(is_equal_approx(mult.preview(fire, 1, bridge), 1.0 + small * 3.0), "it grows with the world")
	mult.muted_element = fire
	t.check(is_equal_approx(mult.preview(fire, 1, bridge), mult.value()), "a muted element gives nothing")
	mult.bridge_pays = true
	t.check(is_equal_approx(mult.preview(fire, 1, bridge), mult.value()), "also with Halo Bridge")
	mult.muted_element = -1
	t.check(mult.preview(fire, 1, bridge) - mult.value() > small * 2.0, "Halo Bridge still gives the most")


## One list per world for enemy HP and attack (GameRules.enemy_hp_start and on).
func test_enemy_lists() -> void:
	var rules: GameRules = t.lib.rules
	for worlds: int in [2, 3]:
		var three: GameRules = rules.duplicate()
		three.use_worlds(worlds)
		for curve: Callable in [BattleSim.enemy_hp_curve, BattleSim.enemy_attack_curve]:
			var last := 0.0
			var rising := true
			for act in range(1, worlds + 3):
				var floors: int = three.map_floors
				if act == worlds + 1:
					last *= three.eternal_start # Eternal starts with a small step back.
				for floor_no in range(1, floors + 1):
					var value: float = curve.call(three, floor_no, act)
					rising = rising and value >= last - 0.0001
					last = value
			t.check(rising, "enemy numbers only go up with %d worlds (%s)" % [worlds, curve.get_method()])
	var last: int = rules.map_floors
	var end: float = rules.enemy_hp_end[rules.worlds_per_run - 1]
	t.check(is_equal_approx(BattleSim.enemy_hp_curve(rules, 1, 1), rules.enemy_hp_start[0])
		and is_equal_approx(BattleSim.enemy_hp_curve(rules, last, 1), rules.enemy_hp_end[0])
		and is_equal_approx(BattleSim.enemy_attack_curve(rules, 1, 2), rules.enemy_attack_start[1])
		and is_equal_approx(BattleSim.enemy_attack_curve(rules, last, 2), rules.enemy_attack_end[1]), "a world runs from its start to its end")
	t.check(BattleSim.enemy_attack_curve(rules, 1, 2) >= BattleSim.enemy_attack_curve(rules, last, 1) - 0.0001, "attack does not drop into world 2")
	var eternal: float = end * rules.eternal_start
	t.check(is_equal_approx(BattleSim.enemy_hp_curve(rules, 2, rules.worlds_per_run + 1), eternal * pow(rules.eternal_hp_growth, 2))
		and is_equal_approx(BattleSim.enemy_hp_curve(rules, 1, rules.worlds_per_run + 2), eternal * pow(rules.eternal_hp_growth, last + 1)),
		"Eternal starts a bit below the end of the last world and grows per floor")


func test_mult_damage() -> void:
	var sim := t._spell_sim()
	var foe := sim.units[2]
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 1000
	sim.mult.multiply(2.0, &"test")
	sim.take_events()
	sim._current_element = CardData.Element.NEUTRAL
	foe.block = 1
	sim.deal_damage(sim.commander, foe, 10)
	t.check(foe.hp == 1000 and foe.block == 0 and foe.stats["blocked"] == 20, "Block stops the whole multiplied hit")
	sim.deal_damage(sim.commander, foe, 10)
	t.check(foe.hp == 1000 - 20, "a hit is multiplied once")
	for cause: String in ["Burn", "Thorns", "Overcharge"]:
		foe.hp = 1000
		sim.lose_hp(foe, 10, cause)
		t.check(foe.hp == 980, cause + " on enemies is multiplied")
	for cause: String in ["Ember", "Execute"]:
		foe.hp = 1000
		sim.lose_hp(foe, 10, cause)
		t.check(foe.hp == 990, cause + " is not multiplied")
	foe.hp = 1000
	sim.lose_hp(foe, 10, "Burn", null, false)
	t.check(foe.hp == 990, "percent of max HP is not multiplied")
	var hero := sim.units[0]
	sim.lose_hp(hero, 10, "Burn")
	t.check(hero.hp == 990, "your side takes no Mult")
	sim.heal(hero, 4)
	hero.block = 0
	sim.gain_block(hero)
	t.check(hero.hp == 994 and hero.block == 1, "healing and block are not multiplied")
	for i in 5:
		sim.gain_block(hero)
		sim.gain_block(foe)
	t.check(hero.block == 3 and foe.block == 3, "everybody holds at most 3 Block")
	# Healing per hit is a fixed number, whatever the Mult.
	sim.add_mod(hero, "test", {"leech": 7.0}, 60.0)
	hero.hp = 900
	foe.hp = 1000
	foe.block = 0
	t._clear_defenses(foe)
	sim.deal_damage(hero, foe, 20)
	t.check(hero.hp == 907, "healing per hit ignores the Mult: %d" % hero.hp)
	test_enemy_lists()
	# Davy, 2026-12-24: no wall at the start of world 2.
	var last := t._sim([], "slimes", 1, [], 9).units[0].max_hp
	var next_world := _world_two([], "slimes").units[0].max_hp
	t.check(next_world > last and next_world < last * 2, "enemy HP grows gently into world 2: %d -> %d" % [last, next_world])
	# Davy, 2026-12-24: a level 4 hero does not die at the start of world 2, even when no card is played.
	for id: String in ["swamp", "goblins", "graveyard"]:
		var fight := _world_two([t._hero("bloom_engine", Vector2i(3, 5), 4)], id)
		fight.start()
		while not fight.finished and fight.turn <= 3:
			if fight.planning:
				fight.end_turn()
			fight.step()
		t.check(fight.units[0].is_alive(), "a level 4 hero stands after 3 turns of %s in world 2 (fell in %d)" % [id, fight.turn])
	# Davy, 2026-12-24: the first card takes 10 to 20% of an enemy.
	var first := t._sim([], "goblins")
	var strike: DamageEffect = t.card("fire_strike").effects[0]
	var bite: float = 100.0 * strike.get_amount(0) * strike.hits * (t.lib.classes[&"warrior"] as PlayerClassData).card_power(1) / first.units[0].max_hp
	t.check(bite >= 10.0 and bite <= 20.0, "the first Flame Strike takes %.1f%% of a goblin" % bite)


## The first fight of world 2.
func _world_two(heroes: Array, encounter_id: String) -> BattleSim:
	return BattleSim.new(t.lib.rules, 700, 700, heroes, t.lib.encounters[StringName(encounter_id)], 1, [], 1, 2)


func test_mult_gain() -> void:
	var sim := t._spell_sim()
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 1000
	var bolt := t._spell_of([t.make_effect(DamageEffect.new(), {"amount": 5, "target": Effect.Target.ALL_ENEMIES})])
	bolt.data.element = CardData.Element.EARTH
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.mark = CardData.Element.FIRE
	var expected := sim.mult_gain(bolt)
	var state := sim.rng.state
	var hp := sim.units[2].hp
	t.check(is_equal_approx(expected, t.lib.rules.mult_same) and sim.rng.state == state and sim.units[2].hp == hp
		and sim.units[2].mark == CardData.Element.FIRE and sim.mult.value() == 1.0, "mult_gain changes nothing")
	sim.take_events()
	sim.play_spell(bolt)
	t.check(is_equal_approx(sim.mult.value() - 1.0, expected), "mult_gain is what happens, reactions add nothing")
	var events := sim.take_events()
	var types := events.map(func(e: Dictionary) -> String: return e["type"])
	t.check(types.find("mult") < types.find("damage"), "a card counts before its effects")


func test_mult_view() -> void:
	var script: GDScript = load("res://scripts/ui/mult_view.gd")
	t.check(script.text_of(1.0) == "x1.0" and script.text_of(1.4) == "x1.4" and script.text_of(2.35) == "x2.35"
			and script.gain_text(0.2) == "+0.2", "Mult numbers")
	t.check(script.RULE.split(" ", false).size() <= 25, "the rule is short")
	t.check(script.font_size_for(1.2) < script.font_size_for(3.0) and script.font_size_for(40.0) == script.FONT_MAX, "it grows, capped")
	var sim := t._spell_sim()
	var view: Control = script.new()
	t.root.add_child(view)
	view.refresh(sim.mult)
	var fits := func(element: int) -> bool: return script.fitting(sim.mult).has(element)
	t.check(view.visible and view.get("_number").text == "x1.0" and fits.call(CardData.Element.WATER) and fits.call(CardData.Element.EARTH)
			and view.find_child("Element_Water", true, false) == null,
			"shown at x1, anything fits at the start")
	sim.start()
	sim.take_events()
	sim.mult.count_card(CardData.Element.FIRE, 1)
	sim.mult.add(0.05, &"scroll", 0)
	for event in t._events_of(sim.take_events(), "mult"):
		view.on_event(event, sim.mult)
	await t.process_frame
	t.check(view.value == sim.mult.value() and fits.call(CardData.Element.FIRE) and not fits.call(CardData.Element.EARTH)
			and view.tooltip_text.contains("Next Water: +") and view.tooltip_text.contains("Next Earth: -"),
			"the tooltip shows what each element does")
	t.check(view.find_children("Gain*", "HBoxContainer", true, false).size() == 1 and view.tooltip_text.contains("Combo +0.2")
			and view.tooltip_text.contains("Scroll +0.05"), "a card's gain floats here; the tooltip breaks it down")
	sim.mult.count_card(CardData.Element.EARTH, 1)
	for event in t._events_of(sim.take_events(), "mult"):
		view.on_event(event, sim.mult)
	var texts := view.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	t.check(texts.has("Broken -0.25") and is_equal_approx(view.value, 1.0), "a break is shown: %s" % [texts])
	view.free()
