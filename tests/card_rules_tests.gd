extends RefCounted
## Rage, Slow, Blind, the cross, clicked heroes and David, card heals. Part of tests/run_tests.gd.

var t ## The test run: check(), _sim(), _hero(), _spell_of().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Card rules")
	_test_statuses()
	_test_rage_skill()
	_test_blind()
	_test_cross()
	_test_clicks()
	_test_david_and_heals()
	_test_team_protection()
	_test_texts()


func _fight(heroes: int = 2) -> BattleSim:
	var entries := [t._hero("mosswarden", Vector2i(3, 5)), t._hero("aegis_01", Vector2i(2, 6))].slice(0, heroes)
	var sim: BattleSim = t._sim(entries, "slimes")
	sim.start()
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 500
	sim.commander.max_hp = 500
	sim.commander.hp = 300
	return sim


func _effect(script: GDScript, target: Effect.Target, values: Dictionary = {}) -> Effect:
	var effect: Effect = script.new()
	effect.target = target
	for key: String in values:
		effect.set(key, values[key])
	return effect


func _status(status: BattleUnit.Status, turns: int, target: Effect.Target = Effect.Target.ALLY) -> Effect:
	return _effect(ApplyStatusEffect, target, {"status": status, "turns": turns, "turns_per_level": 0.0})


func _heal(amount: int, target: Effect.Target) -> Effect:
	return _effect(HealEffect, target, {"amount": amount, "per_level": 0.0})


func _test_statuses() -> void:
	var sim := _fight()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	var hits := hero.hits_per_turn()
	var strength := hero.strength_total()
	sim.add_status(hero, BattleUnit.Status.RAGE, 2)
	sim.add_status(hero, BattleUnit.Status.RAGE, 1)
	t.check(hero.get_status(BattleUnit.Status.RAGE) == 2, "Rage does not add up")
	t.check(is_equal_approx(hero.hits_per_turn(), minf(hits + 5.0, BattleUnit.MAX_HITS)) and hero.strength_total() == strength + 1, "Rage hits")
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	foe.bonus_hits = 4.0
	hits = foe.hits_per_turn()
	sim.add_status(foe, BattleUnit.Status.SLOW, 1)
	t.check(is_equal_approx(foe.hits_per_turn(), hits - 2.0), "Slow takes 2 attacks")
	foe.is_boss = true
	t.check(is_equal_approx(foe.hits_per_turn(), hits - 1.0), "a boss loses 1")
	sim.add_status(foe, BattleUnit.Status.BLIND, 2)
	StatusRules._count_down_statuses(sim)
	t.check(foe.get_status(BattleUnit.Status.SLOW) == 0 and foe.get_status(BattleUnit.Status.BLIND) == 1 \
		and hero.get_status(BattleUnit.Status.RAGE) == 1, "they count down per turn")
	sim.cleanse(foe)
	t.check(foe.get_status(BattleUnit.Status.BLIND) == 0, "Blind can be cleansed")
	sim.cleanse(hero)
	t.check(hero.get_status(BattleUnit.Status.RAGE) == 1, "Rage is no debuff")


func _test_rage_skill() -> void:
	var sim := _fight()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	sim.hold_skills = true
	hero.mana = 0
	sim.add_mana(hero, hero.max_mana)
	t.check(sim._held.has(hero), "the bar gives a card")
	sim.add_status(hero, BattleUnit.Status.RAGE, 1)
	t.check(sim.skill_refusal(hero) != "" and not sim.play_skill(hero), "an enraged hero casts no SKILL")
	t.check(sim.ready_skills().any(func(row: Dictionary) -> bool: return row["unit"] == hero and not row["playable"]), "shown as not playable")


func _test_blind() -> void:
	var sim := _fight()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	sim.add_status(foe, BattleUnit.Status.BLIND, 1)
	var missed := 0
	for i in 400:
		missed += int(HitRules.misses(sim, foe, hero))
	t.check(missed > 140 and missed < 260, "Blind misses half: %d" % missed)


func _test_cross() -> void:
	var units: Array[BattleUnit] = []
	for y in 10:
		for x in 7:
			var unit := BattleUnit.new()
			unit.cell = Vector2i(x, y)
			units.append(unit)
	var hit := TargetRules.in_area(units, Vector2(3, 4), 2.0, CardData.AimShape.CROSS)
	t.check(hit.size() == 9 and hit.all(func(u: BattleUnit) -> bool: return u.cell.x == 3 or u.cell.y == 4), "a cross: %d" % hit.size())


func _test_clicks() -> void:
	var sim := _fight()
	var heroes := sim.living(BattleSim.Team.PLAYER)
	var rage: CardInstance = t._spell_of([_status(BattleUnit.Status.RAGE, 1)])
	t.check(sim.card_picks(rage) == heroes, "Rage asks for a hero, never David")
	t.check(BattleBot.pick_focus(sim, rage) == TargetRules.ranked(heroes, Effect.Target.STRONGEST_ALLY), "the bot enrages the strongest")
	var block: CardInstance = t._spell_of([_effect(BlockEffect, Effect.Target.ALLY)])
	t.check(sim.card_picks(block).has(sim.commander), "Block can go on David")
	block.data.not_on_player = true
	t.check(sim.card_picks(block) == heroes, "but not with not_on_player")
	var guard: CardInstance = t._spell_of([_effect(BlockEffect, Effect.Target.WEAKEST_ALLY), _effect(BlockEffect, Effect.Target.YOU)])
	t.check(sim.card_picks(guard).is_empty(), "a team card with a weakest hero plays at once")
	var strike: CardInstance = t._spell_of([DamageEffect.new(), _effect(BlockEffect, Effect.Target.ALLY)])
	t.check(not sim.card_picks(strike).any(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER), "so does an attack")


func _test_david_and_heals() -> void:
	var card_effects := [_heal(10, Effect.Target.ALLY), _effect(ShieldEffect, Effect.Target.ALLY, {"amount": 10.0, "per_level": 0.0}),
		_status(BattleUnit.Status.RAGE, 1)]
	var sim := _fight()
	sim.card_power = 2.0
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	sim.play_spell(t._spell_of(card_effects), sim.commander)
	t.check(sim.commander.hp == 300 + PlayerHp.to_points(10), "David heals 10 HP, never more: %d" % sim.commander.hp)
	t.check(sim.commander.shield == PlayerHp.to_points(20), "his Shield in points: %d" % sim.commander.shield)
	t.check(sim.living(BattleSim.Team.PLAYER).all(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.RAGE) == 0 and u.hp == 500),
		"Rage is skipped, heroes get nothing")
	sim.play_spell(t._spell_of(card_effects), hero)
	t.check(hero.hp == 520 and hero.get_status(BattleUnit.Status.RAGE) == 1, "a hero heal grows with the world: %d" % hero.hp)
	hero.hp = 0
	t.check(sim.play_spell(t._spell_of(card_effects), hero), "a fallen hero does not crash")
	sim = _fight(0)
	sim.play_spell(t._spell_of(card_effects))
	t.check(sim.commander.hp > 300, "alone, David gets it")


func _test_team_protection() -> void:
	for radius: float in [0.0, 1.0]:
		var sim := _fight()
		var card: CardInstance = t._spell_of([_heal(10, Effect.Target.ALL_ALLIES), _effect(BlockEffect, Effect.Target.ALL_ALLIES),
			_effect(ShieldEffect, Effect.Target.ALL_ALLIES, {"amount": 5.0, "per_level": 0.0}),
			_status(BattleUnit.Status.THORNS, 1, Effect.Target.ALL_ALLIES)], 0, 1, radius)
		sim.play_spell(card, null, Vector2(3, 5) if radius > 0.0 else BattleSim.NO_AIM)
		var you := sim.commander
		t.check(you.hp == 300 + PlayerHp.to_points(10) and you.block == 1 and you.shield == PlayerHp.to_points(5) \
			and you.get_status(BattleUnit.Status.THORNS) > 0, "radius %s reaches David: %d %d" % [radius, you.hp, you.shield])


func _test_texts() -> void:
	var name := PlayerClassData.card_name()
	var text := func(effects: Array, radius: float = 0.0, shape: CardData.AimShape = CardData.AimShape.CIRCLE) -> String:
		var data: CardData = t._spell_of(effects, 0, 1, radius).data
		data.aim_shape = shape
		return data.build_description()
	var shown: String = text.call([_effect(BlockEffect, Effect.Target.ALL_ALLIES)], 1.0)
	t.check(shown.contains("heroes in the circle and %s" % name), shown)
	shown = text.call([_status(BattleUnit.Status.RAGE, 1)])
	t.check(shown == "A hero gets Rage for 1 turn.", shown)
	shown = text.call([_effect(BlockEffect, Effect.Target.STRONGEST_ALLY)])
	t.check(shown == "Give 1 Block to %s or a hero." % name, shown)
	shown = text.call([_effect(DamageEffect, Effect.Target.ALL_ENEMIES)], 2.0, CardData.AimShape.CROSS)
	t.check(shown.contains("in a cross"), shown)
	shown = text.call([_effect(DamageEffect, Effect.Target.ALL_ENEMIES)], 2.0)
	t.check(shown.contains("in a large circle"), shown)
	for term: String in ["Rage", "Slow", "Blind"]:
		t.check(Terms.text_of(term) != "", term)
