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
	_test_hero_about_to_hold()
	_test_target_taken_before_heroes_move()
	_test_strike_after_broken_combo()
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


## A marked walker next to a hero that has no target yet is announced as going for that hero, not You.
func _test_hero_about_to_hold() -> void:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 1)], "slimes")
	sim.use_marks(10)
	sim.start()
	var hero := sim.units[0]
	var walker: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if walker == null and foe in sim.marks.marked and MarkRules.kind_of(foe) == MarkRules.Kind.WALKER:
			walker = foe
		else:
			foe.hp = 0
	t.check(walker != null and hero.target == null, "a marked walker and a hero without a target")
	_sturdy([hero, walker])
	sim.place_unit(walker, hero.cell + Vector2i.UP)
	t.check(EnemyPlans.of(sim, walker)["target"] == hero, "the plan names the hero that will hold it")
	var hit := _first_attack(sim.run_turn(), walker.id)
	t.check(hit == hero.id, "and it hits that hero: %s" % hit)


## An enemy without a target goes for the hero it announced, also when another one steps closer first.
func _test_target_taken_before_heroes_move() -> void:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 1), t._hero("mosswarden", Vector2i(5, 5), 1)], "slimes")
	sim.start()
	var stays := sim.units[0]
	var steps := sim.units[1]
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	for other in sim.living(BattleSim.Team.ENEMY):
		if other != foe:
			other.hp = 0
	_sturdy([stays, steps, foe])
	sim.place_unit(foe, Vector2i(3, 1))
	stays.attack_range = 20 # Shoots from where it stands.
	steps.attack_cooldown = 0.0
	steps.move_cooldown = 0
	t.check(foe.target == null and EnemyPlans.of(sim, foe)["target"] == stays, "the hero in front is announced")
	var events: Array[Dictionary] = []
	for turn in 3:
		if _first_attack(events, foe.id) == "":
			events.append_array(sim.run_turn())
	var hit := _first_attack(events, foe.id)
	t.check(hit == stays.id, "it hits the announced hero: %s" % hit)


## World 3 First Champion: a broken combo sets off Thousand Blades, so the plan shows it with its targets.
func _test_strike_after_broken_combo() -> void:
	var none: Array[RelicData] = []
	var heroes := [t._hero("mosswarden", Vector2i(2, 6), 4), t._hero("aegis_01", Vector2i(4, 6), 4)]
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, heroes, t.lib.encounters[&"first_champion"], 10, none, 5, 3)
	sim.start()
	var boss := sim.boss_rules.boss
	_sturdy(sim.living(BattleSim.Team.PLAYER) + sim.living(BattleSim.Team.ENEMY))
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.mana = 0
	sim.play_spell(CardInstance.new(t.card("fire_strike")))
	t.check(_own_skills(sim, boss).is_empty(), "no skill of his own before the combo breaks")
	sim.play_spell(CardInstance.new(t.card("dark_strike")))
	var skills := _own_skills(sim, boss)
	t.check(skills.size() == 1 and skills[0]["name"] == "Thousand Blades", "the plan shows the strike: %s" % [skills])
	var planned := {}
	for skill: Dictionary in skills:
		for entry: Dictionary in skill["targets"]:
			if entry["damage"] > 0:
				planned[entry["unit"].id] = entry["damage"]
	t.check(not planned.is_empty(), "with whom it hits")
	sim.take_events()
	var real := {}
	for event in sim.run_turn():
		if event["type"] == "damage" and event["source"] == boss.id and not event.get("basic", true):
			real[event["target"]] = int(real.get(event["target"], 0)) + event["amount"]
	t.check(real.keys().all(func(id: String) -> bool: return planned.has(id)) and real.size() == planned.size(),
		"the announced targets are hit: %s, %s" % [planned, real])
	for id: String in planned:
		var done: int = real.get(id, 0)
		t.check(absf(done - planned[id]) <= maxf(planned[id] * 0.35, 3.0), "%s announced %d, did %d" % [id, planned[id], done])


## The planned skills of `foe` without the extra ones of a boss.
func _own_skills(sim: BattleSim, foe: BattleUnit) -> Array:
	return EnemyPlans.of(sim, foe)["skills"].filter(func(s: Dictionary) -> bool: return not s["boss"])


## Nobody falls, nothing crits or blocks and heroes do no damage.
func _sturdy(units: Array) -> void:
	for unit: BattleUnit in units:
		unit.crit_chance = 0
		unit.block = 0
		unit.max_hp = 1000000
		unit.hp = unit.max_hp
		if unit.team == BattleSim.Team.PLAYER:
			unit.attack = 0


## Whom the first basic attack of `source` hit; "" without one.
func _first_attack(events: Array[Dictionary], source: String) -> String:
	for event in events:
		if event["type"] == "damage" and event["source"] == source and event.get("basic", false):
			return event["target"]
	return ""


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
