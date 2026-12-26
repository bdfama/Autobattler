extends RefCounted
## The Warrior's own cards, the Lone Wolf skills, the damage You take and HP texts about the Player.
## Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_cards()
	_test_strike()
	_test_strikes()
	_test_berserk()
	_test_tidal_guard()
	_test_lone_wolf()
	_test_texts()


func _fight() -> BattleSim:
	var sim: BattleSim = t._sim([{"card": CardInstance.new(t._class_heroes()[0]), "cell": Vector2i(3, 5)}], "slimes")
	for unit in sim.units:
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		unit.start_block = 0.0
	sim.start()
	return sim


func _play(sim: BattleSim, id: String, focus: BattleUnit = null, level: int = 1) -> void:
	t.check(sim.play_spell(CardInstance.new(t.card(id), level), focus), "%s can be played" % id)


func _test_cards() -> void:
	for id in ["fire_strike", "water_strike", "berserk", "tidal_guard"]:
		var data: CardData = t.card(id)
		t.check(data.cost == 1 and data.for_class == &"warrior"
			and data.combo_type == CardData.ComboType.CHAIN and data.art != null, "warrior card %s" % id)
		t.check(not data.needs_target(), "%s asks for no unit" % id)


## The only card every Warrior deck has: a plain hit that keeps the combo and opens every element.
func _test_strike() -> void:
	var player: PlayerClassData = t.lib.classes[&"warrior"]
	t.check(player.own_cards.size() == 4 and player.own_cards.all(func(c: CardData) -> bool: return c.id == &"strike"), "4 Strikes, nothing else is fixed")
	var sim := _fight()
	_play(sim, "fire_strike")
	_play(sim, "fire_strike")
	var before := sim.mult.value()
	_play(sim, "strike")
	t.check(sim.mult.value() >= before and sim.mult.bridged, "Strike keeps the Mult and is a Bridge")
	_play(sim, "thorn_prick", sim.living(BattleSim.Team.ENEMY)[0])
	t.check(not sim.mult.broke, "any element fits behind it")


func _test_strikes() -> void:
	for id in ["fire_strike", "water_strike"]:
		var effect := t.card(id).effects[0] as DamageEffect
		var dark := t.card("dark_strike").effects[0] as DamageEffect
		t.check(effect.amount == dark.amount and effect.per_level == dark.per_level and effect.target == dark.target,
			"%s hits like Dark Strike" % id)
		var sim := _fight()
		_play(sim, id)
		t.check(sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.hp < HIGH_HP).size() == 1,
			"%s hits one enemy" % id)


func _test_berserk() -> void:
	var effect := t.card("berserk").effects[0] as StatModEffect
	t.check(effect.get_stats(0)["speed"] == 1.0 and effect.get_stats(1)["speed"] == 1.5
		and effect.get_turns(1) >= 1.0, "Berserk: 1 then 1.5 attacks a turn")
	var sim := _fight()
	var hero := sim.units[0]
	var before := hero.attack_interval_ticks()
	_play(sim, "berserk")
	t.check(hero.attack_interval_ticks() < before, "Berserk speeds up heroes")


func _test_tidal_guard() -> void:
	var sim := _fight()
	var hero := sim.units[0]
	hero.block = 0
	sim.commander.block = 0
	_play(sim, "tidal_guard", null, 2)
	t.check(hero.block == 1 and sim.commander.block == 1, "Tidal Guard block: %d / %d" % [hero.block, sim.commander.block])


## Nothing waits for an empty board any more: a fixed share of each hit, and the two forms of the Mage.
func _test_lone_wolf() -> void:
	var shares := {&"warrior": 0.25, &"mage": 0.56}
	for id: StringName in shares:
		var sim: BattleSim = t._solo(t._you([]))
		var you := sim.commander
		var foe := sim.living(BattleSim.Team.ENEMY)[0]
		foe.element = CardData.Element.NEUTRAL
		sim.damage_taken = t.lib.classes[id].damage_taken
		you.max_hp = 1000
		you.hp = 1000
		sim.deal_damage(foe, you, 400, true)
		t.check(1000 - you.hp == roundi(400 * shares[id]), "%s takes a fixed share: %d" % [id, 1000 - you.hp])
	var hunt: CardData = t.lib.player_skills[&"lone_wolf_dark"]
	var guard: CardData = t.lib.player_skills[&"lone_wolf_light"]
	t.check(hunt.element == CardData.Element.DARK and guard.element == CardData.Element.LIGHT
		and t.lib.classes[&"mage"].skill_pool.has(t.lib.player_skills[&"eclipse_form"]) and t.lib.player_skills[&"eclipse_form"].choices.map(func(c: CardData) -> StringName: return c.id) == [guard.id, hunt.id]
		and not t.lib.classes[&"mage"].skill_pool.has(hunt), "one per element, the two forms of Eclipse Form in the pool of the Mage")
	t.check(hunt.build_description().contains("DAVID ") and not hunt.build_description().contains("hero"), "it is for DAVID: " + hunt.build_description())
	var sim: BattleSim = t._solo(t._you([]))
	hunt.effects[0].apply(sim, sim.commander, 0)
	t.check(sim.commander.strength_total() == 22, "Moon Form gives Strength: %d" % sim.commander.strength_total())
	sim = t._solo(t._you([]))
	guard.effects[0].apply(sim, sim.commander, 0)
	t.check(sim.commander.mod_of("taken") == -50.0, "Sun Form softens hits")


func _test_texts() -> void:
	t.check(t.card("barrier").build_description().contains("Shield"), "Barrier gives Shield: " + t.card("barrier").build_description())
	var guard: String = t.card("tidal_guard").build_description()
	t.check(guard.contains("Give 1 Block") and guard.contains("DAVID gains 1 Block"), "Tidal Guard text: " + guard)
	var block := BlockEffect.new()
	t.check(block.describe(0) == "Gain 1 Block" and block.describe(2) == "Gain 1 Block", "always 1 Block")
