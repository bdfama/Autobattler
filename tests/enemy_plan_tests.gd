extends RefCounted
## What enemies announce while you plan (EnemyPlans) and how big their attacks and skills are.
## Part of tests/run_tests.gd. UI scripts need the autoloads, so they are not named by class here.

var t ## The test run: check(), lib, _sim(), _hero(), _battle_screen().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Enemy plans")
	_test_everyone_has_a_skill()
	_test_sizes()
	_test_plan_comes_true()
	_test_stopped()
	await _test_screen()


func _test_everyone_has_a_skill() -> void:
	for encounter: EncounterData in t.lib.encounters.values():
		var casters := encounter.enemies.filter(func(e: EncounterSlot) -> bool: return not e.unit.ability_effects.is_empty())
		t.check(not casters.is_empty(), "%s has an enemy with a skill" % encounter.id)


## A basic attack takes a small part of a hero, a skill a big one.
func _test_sizes() -> void:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 1)], "slimes")
	var hero := sim.units[0]
	for foe in sim.living(BattleSim.Team.ENEMY):
		var basic := EnemyPlans.hit(sim, foe, hero, foe.attack, true) / float(hero.max_hp)
		t.check(basic > 0.01 and basic <= 0.12, "%s: basic attack %.2f" % [foe.id, basic])
		var damage: DamageEffect = null
		for effect in foe.ability_effects:
			if effect is DamageEffect:
				damage = effect
		var skill := EnemyPlans.hit(sim, foe, hero, damage.amount, false) / float(hero.max_hp)
		t.check(skill >= 0.25 and skill <= 0.85, "%s: skill %.2f" % [foe.id, skill])


## What is announced is what happens, also with random targets.
func _test_plan_comes_true() -> void:
	for encounter: StringName in [&"slimes", &"moth_empress"]:
		var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 4), t._hero("aegis_01", Vector2i(2, 6), 4),
			t._hero("solpetal", Vector2i(5, 7), 4)], encounter)
		for unit in sim.units:
			unit.crit_chance = 0
			unit.start_block = 0.0
			if unit.team == BattleSim.Team.PLAYER:
				unit.attack = 0
			else: # Nobody falls before its skill.
				unit.max_hp = 1000000000
				unit.hp = unit.max_hp
		sim.start()
		var skills := 0
		for turn in 3:
			sim.take_events()
			for unit in sim.living(BattleSim.Team.PLAYER):
				unit.block = 0
				unit.max_hp = 1000000
				unit.hp = 1000000
			var plans := {}
			for id: String in EnemyPlans.all(sim):
				var foe := _unit(sim, id)
				if EnemyPlans.casts_now(sim, foe):
					plans[id] = EnemyPlans.of(sim, foe)["skills"][0]
			var events := sim.run_turn()
			for id: String in plans:
				var hit := {}
				for event: Dictionary in events:
					if event["type"] == "damage" and event["source"] == id and not event.get("basic", true):
						hit[event["target"]] = int(hit.get(event["target"], 0)) + event["amount"]
				for entry: Dictionary in plans[id]["targets"]:
					if entry["damage"] == 0:
						continue
					skills += 1
					var real: int = hit.get(entry["unit"].id, 0)
					t.check(absf(real - entry["damage"]) <= maxf(entry["damage"] * 0.35, 3.0),
						"%s: %s on %s announced %d, did %d" % [encounter, id, entry["unit"].id, entry["damage"], real])
		t.check(skills > 0, "%s casts within three turns" % encounter)


func _unit(sim: BattleSim, id: String) -> BattleUnit:
	for unit in sim.units:
		if unit.id == id:
			return unit
	return null


## Block goes to the first skill, the second one hurts; looking changes nothing.
func _test_stopped() -> void:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 1)], "slimes")
	sim.start()
	var hero := sim.units[0]
	hero.block = 1
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.mana = foe.max_mana
	var hp := hero.hp
	var plans := EnemyPlans.all(sim)
	var coming: Dictionary = EnemyPlans.skills_on(plans)[hero.id]
	t.check(coming["count"] >= 2 and coming["stopped"] == 1 and coming["damage"] > 0, "one of the skills is stopped: %s" % coming)
	t.check(hero.block == 1 and hero.hp == hp, "looking changes nothing")


func _test_screen() -> void:
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen._start_fight()
	screen.set_process(false)
	for foe: BattleUnit in screen.sim.living(BattleSim.Team.ENEMY):
		foe.mana = foe.max_mana
	screen._look._show_intents()
	var plans: Dictionary = screen._plans
	t.check(not plans.is_empty(), "plans are there while you plan")
	var hero: BattleUnit = screen.sim.units[0]
	for id: String in plans:
		var parts: Array = screen._tokens[id].intent_parts()
		t.check(parts.size() == int(plans[id]["hits"] > 0) + plans[id]["skills"].size(), "%s shows its plan" % id)
	t.check(not screen._tokens[hero.id].intent_parts().is_empty(), "the hero shows the skills that come")
	screen._look._show_arrows({"token": screen._tokens[hero.id]})
	t.check(not screen._intent_lines.arrows.is_empty(), "arrows from who goes for this hero")
	screen._look._show_arrows({})
	t.check(screen._intent_lines.arrows.is_empty(), "no arrows without a mouse on somebody")
	var first: String = plans.keys()[0]
	screen._look.show_enemy(first)
	t.check(screen._team.details.enemy_info().find_child("ThisTurn", true, false) != null, "the enemy panel says what it does this turn")
	screen._look.close_enemy()
	screen.queue_free()
	await t.process_frame
