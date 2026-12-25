extends RefCounted
## Reach of the back heroes, no needless walking, heals for all heroes reach You. Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_class_reach()
	_test_hits_instead_of_walking()
	_test_heal_all()
	_test_texts()
	_test_hero_skill()
	_test_relic_mend()


func _test_class_reach() -> void:
	var expected := {UnitData.UnitClass.RANGER: [9, 11.0], UnitData.UnitClass.MAGE: [7, 7.5], UnitData.UnitClass.CLERIC: [5, 5.0]}
	for card: CardData in t._class_heroes():
		var want: Array = expected.get(card.unit.unit_class, [])
		if not want.is_empty():
			t.check(card.unit.attack_range == want[0] and is_equal_approx(card.unit.hero_class.cast_range, want[1]),
				"%s has reach %d, skills %.1f" % [card.id, want[0], want[1]])


## A hero of `unit_class` on the front row against stunned, harmless enemies; You are hurt.
func _sim(unit_class: UnitData.UnitClass, relics: Array[RelicData] = []) -> BattleSim:
	var found: CardData = null
	for card: CardData in t._class_heroes():
		if found == null and card.unit.unit_class == unit_class:
			found = card
	var sim: BattleSim = t._sim([{"card": CardInstance.new(found, 2), "cell": Vector2i(3, 5)}], "imp_legion", 3, relics)
	sim.hold_skills = true
	sim.start()
	for unit in sim.units:
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
		if unit.team == BattleSim.Team.ENEMY:
			unit.attack = 0
			unit.stun_ticks = HIGH_HP
	sim.commander.max_hp = HIGH_HP
	sim.commander.hp = HIGH_HP / 2
	sim.take_events()
	return sim


func _test_hits_instead_of_walking() -> void:
	var sim := _sim(UnitData.UnitClass.WARRIOR)
	var hero := sim.units[0]
	var foes := sim.living(BattleSim.Team.ENEMY)
	for i in foes.size():
		sim.place_unit(foes[i], Vector2i(i, 0))
	sim.place_unit(foes[0], Vector2i(3, 4))
	hero.target = foes[1]
	var from := hero.cell
	for i in 3:
		sim.run_turn()
	t.check(hero.cell == from and hero.target == foes[0], "a hero hits the enemy in reach instead of walking to its target")


func _test_heal_all() -> void:
	var sim := _sim(UnitData.UnitClass.WARRIOR)
	var hero := sim.units[0]
	var heal := HealEffect.new()
	heal.amount = 10
	heal.per_level = 0
	for target: Effect.Target in [Effect.Target.ALL_ALLIES, Effect.Target.WEAKEST_ALLY]:
		heal.target = target
		hero.hp = HIGH_HP / 2
		sim.commander.hp = HIGH_HP / 2
		heal.apply(sim, hero, 0)
		var all := target == Effect.Target.ALL_ALLIES
		t.check(hero.hp == HIGH_HP / 2 + 10, "the hero is healed")
		t.check(sim.commander.hp == HIGH_HP / 2 + (10 if all else 0), "a heal for all heroes reaches You once, else not (%s)" % all)
	var regen := ApplyStatusEffect.new()
	regen.status = BattleUnit.Status.REGEN
	regen.stacks = 3
	regen.per_level = 0
	regen.target = Effect.Target.ALL_ALLIES
	regen.apply(sim, hero, 0)
	t.check(sim.commander.get_status(BattleUnit.Status.REGEN) == 3, "Regen for all heroes reaches You")


func _test_texts() -> void:
	var heal := HealEffect.new()
	heal.target = Effect.Target.ALL_ALLIES
	var you := HealRules.and_you()
	t.check(heal.describe(0).ends_with("to all heroes" + you), "a heal for all heroes names You: " + heal.describe(0))
	t.check(not heal.describe_in(0, true).contains(you), "a heal for heroes in the circle stays")
	var soothing: PerkData = load("res://data/perks/spell_soothing.tres")
	t.check((soothing.cast_effects[0] as Effect).describe(0).contains(you), "Soothing names You")


## A Cleric's skill heal is for all heroes (in range), so for You too.
func _test_hero_skill() -> void:
	var sim := _sim(UnitData.UnitClass.CLERIC)
	var hero := sim.units[0]
	var entry: Dictionary = hero.hero_skills[0].duplicate()
	entry["index"] = 5 # heal and mana
	var before := sim.commander.hp
	sim.cast_hero_skill(hero, entry)
	t.check(sim.commander.hp > before, "a Cleric's heal reaches You")


func _test_relic_mend() -> void:
	for id: StringName in [&"living_chassis", &"second_wind_engine", &"endless_circuit"]:
		var relics: Array[RelicData] = [t.lib.relics[id]]
		var sim := _sim(UnitData.UnitClass.WARRIOR, relics)
		var before := sim.commander.hp
		for i in 5:
			sim.run_turn()
		t.check(sim.commander.hp > before, "%s heals You too" % id)
