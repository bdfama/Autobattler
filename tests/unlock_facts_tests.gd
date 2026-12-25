extends RefCounted
## The totals of BattleSim.unlock_facts(). Part of tests/run_tests.gd.

var t ## The test run: check(), _sim(), _hero().


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_hits()
	_test_losses()
	_test_healing()
	_test_detonate()
	_test_same_fight()


func _fight() -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("thorn_archer", Vector2i(2, 8))], "slimes")
	for unit in sim.units:
		t._clear_defenses(unit)
		unit.crit_chance = 0
		unit.max_hp = 1000000
		unit.hp = unit.max_hp
	return sim


func _of(sim: BattleSim, team: BattleSim.Team) -> BattleUnit:
	return sim.units.filter(func(u: BattleUnit) -> bool: return u.team == team)[0]


func _test_hits() -> void:
	var sim := _fight()
	var hero := _of(sim, BattleSim.Team.PLAYER)
	var foe := _of(sim, BattleSim.Team.ENEMY)
	var start := sim.unlock_facts()
	for key: String in ["damage", "taken", "attacks", "magic_damage", "crits", "healing", "thorns_damage",
			"poison_damage", "burn_damage", "detonate_kills", "stopped"]:
		t.check(start[key] is int and start[key] == 0, "a new fight has no %s" % key)
	sim.deal_damage(hero, foe, 100.0, false, {"crit": 100})
	var facts := sim.unlock_facts()
	t.check(facts["damage"] > 0 and facts["crits"] == 1 and facts["magic_damage"] == 0, "a critical hit is counted")
	var before: int = facts["damage"]
	sim.relic_damage(hero, foe, 100, CardData.Element.FIRE)
	facts = sim.unlock_facts()
	t.check(facts["magic_damage"] > 0 and facts["magic_damage"] == facts["damage"] - before, "magic damage is counted")
	hero.shield = 30
	sim.deal_damage(foe, hero, 100.0, true)
	hero.block = 1
	sim.begin_skill()
	sim.deal_damage(foe, hero, 50.0)
	facts = sim.unlock_facts()
	t.check(facts["stopped"] == hero.stats["blocked"] and facts["stopped"] > 30, "Shield and Block count as stopped")
	t.check(facts["taken"] == hero.stats["taken"] and facts["taken"] >= facts["stopped"], "taken counts your side")


func _test_losses() -> void:
	var sim := _fight()
	var hero := _of(sim, BattleSim.Team.PLAYER)
	var foe := _of(sim, BattleSim.Team.ENEMY)
	for cause: String in ["Burn", "Poison", "Thorns"]:
		sim.lose_hp(foe, 10, cause, hero, false)
		sim.lose_hp(hero, 10, cause, foe, false)
	var facts := sim.unlock_facts()
	t.check(facts["burn_damage"] == 10 and facts["poison_damage"] == 10 and facts["thorns_damage"] == 10,
		"only your Burn, Poison and Thorns count")
	t.check(facts["damage"] == 30 and facts["taken"] == 30, "HP loss counts as damage and taken")
	t.check(facts["detonate_kills"] == 0, "no Detonate, no Detonate kills")


func _test_healing() -> void:
	var sim := _fight()
	var hero := _of(sim, BattleSim.Team.PLAYER)
	hero.hp -= 100
	sim.heal(hero, 40, hero)
	t.check(sim.unlock_facts()["healing"] == 40, "healing is counted")


func _test_detonate() -> void:
	var sim := _fight()
	for unit in sim.units:
		unit.hp = 1
	var effect := DamageEffect.new()
	effect.amount = 10
	effect.target = Effect.Target.ALL_ENEMIES
	var blast: CardInstance = t._spell_of([effect])
	blast.data.combo_type = CardData.ComboType.DETONATE
	var foes := sim.living(BattleSim.Team.ENEMY).size()
	sim.play_spell(blast)
	t.check(sim.unlock_facts()["detonate_kills"] == foes, "enemies killed by a Detonate card are counted")


func _test_same_fight() -> void:
	var first := _fight()
	var second := _fight()
	first.run_to_end()
	second.run_to_end()
	var facts := first.unlock_facts()
	t.check(facts == second.unlock_facts(), "the same seed gives the same totals")
	t.check(facts["attacks"] > 0, "basic attacks are counted")
