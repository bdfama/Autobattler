extends RefCounted
## Block stops whole skills (Davy, 2026-12-25); Burn, Poison, Regen, Weak and Silence work per turn
## (Davy, 2026-12-24 evening). Part of tests/run_tests.gd.

const NEUTRAL := CardData.Element.NEUTRAL

var t ## The test run: check(), _spell_sim().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Block and turns")
	_test_block()
	_test_block_stops_a_skill()
	_test_block_sources()
	_test_burn_and_poison()
	_test_regen()
	_test_silence()
	_test_weak()
	_test_duration_text()


## A fight without crits and elements, where nobody moves or attacks by itself.
func _fight() -> BattleSim:
	var sim: BattleSim = t._spell_sim()
	for unit in sim.units:
		unit.element = NEUTRAL
		unit.stun_ticks = 100000
		unit.hp_regen = 0.0
	sim.start()
	sim.take_events()
	return sim


func _hit(sim: BattleSim, foe: BattleUnit, amount: int, options: Dictionary = {}) -> int:
	var before := foe.hp
	sim.deal_damage(sim.units[0], foe, amount, false, options)
	return before - foe.hp


func _test_block() -> void:
	var sim := _fight()
	var foe := sim.units[2]
	foe.block = 3
	for i in 3:
		t.check(_hit(sim, foe, 10 + 90 * i) == 0 and foe.block == 2 - i, "Block %d stops a whole hit" % (3 - i))
	t.check(_hit(sim, foe, 50) == 50, "the 4th hit hurts")
	foe.block = 1
	t.check(_hit(sim, foe, 100, {"pierce": 25}) == 25 and foe.block == 0, "a quarter goes through, the Block is used")
	foe.block = 1
	t.check(_hit(sim, foe, 100, {"pierce": 100}) == 100 and foe.block == 1, "ignoring Block leaves it standing")
	sim.lose_hp(foe, 10, "Burn")
	t.check(foe.block == 1, "losing HP does not use Block")


func _test_block_stops_a_skill() -> void:
	var sim := _fight()
	var hero := sim.units[0]
	var foe := sim.units[2]
	hero.max_hp = 1000
	hero.hp = 1000
	hero.block = 2
	sim.deal_damage(foe, hero, 50, true)
	t.check(hero.hp == 950 and hero.block == 2, "a basic attack goes through Block and uses none")
	sim._caster = foe
	var outer := sim.begin_skill()
	for i in 3:
		sim.deal_damage(foe, hero, 50, false)
	sim.add_status(hero, BattleUnit.Status.WEAK, 1)
	sim.end_skill(outer)
	t.check(hero.hp == 950 and hero.block == 1 and hero.get_status(BattleUnit.Status.WEAK) == 0,
		"1 Block stops all hits and debuffs of one skill: %d HP, %d Block" % [hero.hp, hero.block])
	outer = sim.begin_skill()
	sim.add_status(hero, BattleUnit.Status.WEAK, 1)
	sim.end_skill(outer)
	t.check(hero.block == 0 and hero.get_status(BattleUnit.Status.WEAK) == 0, "also a skill that is only a debuff")
	outer = sim.begin_skill()
	sim.deal_damage(foe, hero, 50, false)
	sim.add_status(hero, BattleUnit.Status.WEAK, 1)
	sim.end_skill(outer)
	t.check(hero.hp < 950 and hero.get_status(BattleUnit.Status.WEAK) == 1, "without Block all of it lands")


func _test_block_sources() -> void:
	for card: CardData in t.lib.active_cards():
		for effect in card.effects:
			if effect is BlockEffect:
				var text: String = card.build_description(4)
				t.check(not RegEx.create_from_string("[2-9][0-9]* Block").search(text), "%s gives 1 Block: %s" % [card.id, text])
	for unit: UnitData in t.lib.units.values():
		t.check(unit.block <= 2, "%s starts with little Block" % unit.id)


func _test_burn_and_poison() -> void:
	var sim := _fight()
	var foe := sim.units[2]
	foe.block = 2
	sim.add_status(foe, BattleUnit.Status.BURN, 4)
	sim.run_turn()
	t.check(foe.hp == 1000 - 4 * BattleUnit.BURN_POWER and foe.get_status(BattleUnit.Status.BURN) == 0 and foe.block == 2,
		"Burn hits once at the end of the turn, then it is gone: %d" % foe.hp)
	foe.hp = 1000
	foe.block = 0
	sim.add_status(foe, BattleUnit.Status.POISON, 3)
	t.check(_hit(sim, foe, 100) == roundi(100 * (1.0 + 3 * sim.rules.poison_damage_taken)), "Poison lowers defense")
	foe.hp = 1000
	for left: int in [2, 1, 0]:
		sim.run_turn()
		t.check(foe.get_status(BattleUnit.Status.POISON) == left, "Poison goes down by 1 a turn: %d" % left)
	t.check(foe.hp == 1000 - (3 + 2 + 1) * BattleUnit.POISON_POWER, "Poison hurts every turn: %d" % foe.hp)
	sim.add_status(foe, BattleUnit.Status.POISON, 99)
	t.check(_hit(sim, foe, 100) == roundi(100 * (1.0 + sim.rules.poison_damage_cap)), "with a limit")
	t.check(BattleUnit.POISON_POWER < BattleUnit.BURN_POWER, "Poison does less damage than Burn")


func _test_regen() -> void:
	var sim := _fight()
	var hero := sim.units[0]
	hero.hp = 500
	sim.add_status(hero, BattleUnit.Status.REGEN, 2)
	sim.run_turn()
	t.check(hero.hp == 500 + 2 * BattleUnit.REGEN_POWER and hero.get_status(BattleUnit.Status.REGEN) == 1, "Regen heals at the end of the turn")


func _test_silence() -> void:
	var sim := _fight()
	var foe := sim.units[2]
	for unit in sim.units:
		unit.stun_ticks = 0
		unit.attack_cooldown = 100000.0
		unit.move_cooldown = 100000
	foe.max_mana = 5 * GameRules.CHARGE_PER_TURN
	foe.mana = 0
	sim.run_turn()
	var one := foe.mana
	t.check(one > 0, "a skill makes progress each turn")
	sim.add_status(foe, BattleUnit.Status.SILENCE, 1)
	sim.gain_mana(foe, 10)
	sim.run_turn()
	t.check(foe.mana == one and foe.get_status(BattleUnit.Status.SILENCE) == 0, "Silence stops one turn of progress: %d, %d" % [one, foe.mana])
	sim.run_turn()
	t.check(foe.mana > one, "then it goes on")


func _test_weak() -> void:
	var sim := _fight()
	var foe := sim.units[2]
	var hero := sim.units[0]
	sim.add_status(hero, BattleUnit.Status.WEAK, 1)
	t.check(_hit(sim, foe, 100) == 65, "Weak: 35% less damage")
	sim.run_turn()
	t.check(_hit(sim, foe, 100) == 100, "until the turn ends")


func _test_duration_text() -> void:
	t.check(GameRules.duration_text(0.5) == "half a turn" and GameRules.duration_text(1.0) == "1 turn"
		and GameRules.duration_text(2.0) == "2 turns", "durations in turns")
	var powers := {"Burn": BattleUnit.BURN_POWER, "Poison": BattleUnit.POISON_POWER, "Regen": BattleUnit.REGEN_POWER,
		"Thorns": BattleUnit.THORNS_POWER}
	for term: String in powers:
		t.check(Terms.text_of(term).contains(" %d %s per point" % [powers[term], "damage" if term == "Thorns" else "HP"]),
			"the text of %s has the real number" % term)
