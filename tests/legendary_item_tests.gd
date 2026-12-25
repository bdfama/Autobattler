extends RefCounted
## The Legendary items: their gear rules in a fight. Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_trinity()
	_test_thornheart()
	_test_mirror_bulwark()
	_test_longwatch_rail()


func _fight(item: String) -> BattleSim:
	var hero := CardInstance.new(t.card("pyroclast"), 2)
	hero.items.append(CardInstance.new(t.card(item)))
	var list: Array = [{"card": hero, "cell": Vector2i(3, 5)}]
	var sim := BattleSim.new(t.lib.rules, HIGH_HP, HIGH_HP, list, t.lib.encounters[&"imp_legion"], 3, [] as Array[RelicData], 5, 1)
	for foe in sim.living(BattleSim.Team.ENEMY):
		t._clear_defenses(foe)
		foe.max_hp = HIGH_HP
		foe.hp = HIGH_HP
	sim.start()
	return sim


func _test_trinity() -> void:
	var sim := _fight("trinity")
	var hero: BattleUnit = sim.units[0]
	t.check(sim.hero_rules.swing(sim, hero) == hero.attack, "Trinity: a plain attack before a SKILL")
	sim.hero_rules.on_skill(sim, hero)
	sim.hero_rules.on_skill(sim, hero)
	t.check(sim.hero_rules.swing(sim, hero) == roundi(hero.attack * HeroRules.TRINITY_FACTOR), "Trinity: 250% after a SKILL")
	t.check(sim.hero_rules.swing(sim, hero) == hero.attack, "Trinity: it does not stack and is used up")


func _test_thornheart() -> void:
	var sim := _fight("thornheart")
	var hero: BattleUnit = sim.units[0]
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	sim.add_status(hero, BattleUnit.Status.THORNS, 7)
	var thorns := hero.get_status(BattleUnit.Status.THORNS)
	t.check(HeroRules.thorns(hero) == thorns * 2, "Thornheart: Thorns count double")
	var before := foe.hp
	sim.deal_damage(foe, hero, 1.0, true)
	t.check(before - foe.hp == thorns * 2 * BattleUnit.THORNS_POWER, "Thornheart: retaliation is double: %d" % (before - foe.hp))
	before = foe.hp
	sim.hero_rules.after_attack(sim, hero, foe, hero.attack)
	t.check(before - foe.hp >= thorns * 2 * BattleUnit.THORNS_POWER, "Thornheart: attacks deal the doubled Thorns")


func _test_mirror_bulwark() -> void:
	var sim := _fight("mirror_bulwark")
	var hero: BattleUnit = sim.units[0]
	ShieldRules.give(sim, hero, 40)
	var before := _total_hp(sim)
	sim.hero_rules.on_turn_end(sim)
	t.check(before - _total_hp(sim) >= hero.shield and hero.shield > 0, "Mirror Bulwark: the Shield hits an enemy")
	hero.shield = 0
	before = _total_hp(sim)
	sim.hero_rules.on_turn_end(sim)
	t.check(before == _total_hp(sim), "Mirror Bulwark: no Shield, no hit")


func _total_hp(sim: BattleSim) -> int:
	var total := 0
	for foe in sim.living(BattleSim.Team.ENEMY):
		total += foe.hp
	return total


func _test_longwatch_rail() -> void:
	var sim := _fight("longwatch_rail")
	var hero: BattleUnit = sim.units[0]
	var foes := sim.living(BattleSim.Team.ENEMY)
	foes[1].cell = Vector2i(foes[0].cell.x + 1, foes[0].cell.y)
	for turn in [3, 4]:
		hero.attacks_made = turn
		var before := foes[1].hp
		sim.hero_rules.after_attack(sim, hero, foes[0], 50)
		t.check((foes[1].hp < before) == (turn == 4), "Longwatch Rail: the row on attack %d" % turn)
