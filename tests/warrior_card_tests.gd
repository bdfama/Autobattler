extends RefCounted
## The Warrior's own cards, Lone Wolf as damage reduction and HP texts about the Player.
## Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_cards()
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
	sim.start()
	return sim


func _play(sim: BattleSim, id: String, focus: BattleUnit = null, level: int = 1) -> void:
	t.check(sim.play_spell(CardInstance.new(t.card(id), level), focus), "%s can be played" % id)


func _test_cards() -> void:
	for id in ["fire_strike", "water_strike", "berserk", "tidal_guard"]:
		var data: CardData = t.card(id)
		t.check(data.cost == 1 and data.max_uses == 0 and data.for_class == &"warrior"
			and data.combo_type == CardData.ComboType.CHAIN and data.art != null, "warrior card %s" % id)
		t.check(not data.needs_target(), "%s asks for no unit" % id)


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
	t.check(effect.get_stats(0)["speed"] == 40.0 and effect.get_stats(1)["speed"] == 50.0
		and effect.get_seconds(1) == 6.0, "Berserk: 40%% then 50%% for 6 s")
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
	t.check(hero.block == 170 and sim.commander.block == 140, "Tidal Guard block: %d / %d" % [hero.block, sim.commander.block])


func _test_lone_wolf() -> void:
	var sim: BattleSim = t._solo(t._you([]))
	var you := sim.commander
	var toughness: float = 1.0 + 4 * t.lib.rules.lone_wolf_hp
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	you.hp = 50
	sim.lose_hp(you, 32, "Burn", foe)
	t.check(you.max_hp == 50 and you.hp == 50 - int(round(32 / toughness)), "Lone Wolf softens damage: %d" % you.hp)
	you.hp = 50
	sim.lose_hp(you, 10, "Sacrifice")
	t.check(you.hp == 40, "a cost You pay is paid in full: %d" % you.hp)
	you.hp = 50
	foe.element = CardData.Element.NEUTRAL
	sim.deal_damage(foe, you, 40)
	var soft := 50 - you.hp
	var plain: BattleSim = t._solo(null)
	plain.commander.hp = 50
	plain.deal_damage(plain.living(BattleSim.Team.ENEMY)[0], plain.commander, 40)
	t.check(soft > 0 and soft < 50 - plain.commander.hp, "hits are softer: %d, plain %d" % [soft, 50 - plain.commander.hp])


func _test_texts() -> void:
	t.check(t.card("barrier").build_description().contains("Gain %d block" % PlayerHp.to_hp(150)), "Barrier shows HP")
	var guard: String = t.card("tidal_guard").build_description()
	t.check(guard.contains("120 block") and guard.contains("You gain 15 block"), "Tidal Guard text: " + guard)
	var block := BlockEffect.new()
	t.check(block.describe(0) == "Gain 50 block", "a hero's own block stays in points")
