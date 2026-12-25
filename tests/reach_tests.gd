extends RefCounted
## Assassin jumps and the cast range of hero skills. Part of tests/run_tests.gd.

const HIGH_HP := 100000

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_jump()
	_test_rejump()
	_test_anchor_vine()
	_test_in_range()
	_test_walk_to_cast()
	_test_short_cone()
	_test_follows()
	_test_auto_and_lost()
	_test_strips_and_cone()
	_test_support_reach()
	_test_determinism()


## Enemies stand still (stunned) and very tough on `cells`; the rest is stacked out of the way.
func _place_foes(sim: BattleSim, cells: Array) -> Array[BattleUnit]:
	var foes := sim.living(BattleSim.Team.ENEMY)
	for i in foes.size():
		t._clear_defenses(foes[i])
		foes[i].max_hp = HIGH_HP
		foes[i].hp = HIGH_HP
		foes[i].stun_ticks = HIGH_HP
		foes[i].cell = cells[i] if i < cells.size() else Vector2i(-20 - i, -20)
	return foes


## A level 2 hero of `unit_class` on `cell` whose next skill is template `index`, holding cards.
func _caster(unit_class: UnitData.UnitClass, index: int, cell: Vector2i, others: Array = []) -> BattleSim:
	var found: CardData = null
	for entry: CardData in t._class_heroes():
		if found == null and entry.unit.unit_class == unit_class:
			found = entry
	var heroes: Array = [{"card": CardInstance.new(found, 2), "cell": cell}]
	heroes.append_array(others)
	var sim: BattleSim = t._sim(heroes, "imp_legion", 3)
	sim.hold_skills = true
	sim.start()
	var hero := sim.units[0]
	hero.hero_skills[0]["index"] = index
	hero.next_skill = 0
	for unit in sim.living(BattleSim.Team.PLAYER):
		unit.max_hp = HIGH_HP
		unit.hp = HIGH_HP
	return sim


## Steps until `hero` casts; returns the "skill" event, {} when it never does.
func _until_cast(sim: BattleSim, hero: BattleUnit, limit: int = 100) -> Dictionary:
	for i in limit:
		for event in t.step(sim):
			if event["type"] == "skill" and event["unit"] == hero.id:
				return event
	return {}


func _next_to(a: BattleUnit, b: BattleUnit) -> bool:
	return BattleSim.cells_apart(a.cell, b.cell) == 1


func _jumper(cell: Vector2i, relics: Array[RelicData] = []) -> BattleSim:
	return t._sim([t._hero("nullwing", cell)], "imp_legion", 1, relics)


func _test_jump() -> void:
	for row in [5, 7, 9]:
		var sim := _jumper(Vector2i(3, row))
		var foes := sim.living(BattleSim.Team.ENEMY)
		var cells := [Vector2i(0, 0), Vector2i(6, 3), Vector2i(3, 4)]
		for i in foes.size():
			foes[i].hp = 500
			foes[i].cell = cells[i] if i < cells.size() else Vector2i(i % 7, 1)
		foes[1].hp = 10
		var events := sim.start()
		var hero := sim.units[0]
		t.check(hero.cell == Vector2i(3, row), "an assassin waits for the first turn")
		events = t.step(sim)
		t.check(hero.target == foes[1] and _next_to(hero, foes[1]) and t._events_of(events, "jump").size() == 1,
			"an assassin in row %d jumps to the lowest HP enemy" % row)
	# Equal HP: the nearest.
	var tie := _jumper(Vector2i(6, 9))
	var foes := tie.living(BattleSim.Team.ENEMY)
	for i in foes.size():
		foes[i].hp = 50
		foes[i].cell = Vector2i(i % 7, 0 if i < 7 else 1)
	foes[1].cell = Vector2i(6, 4)
	tie.start()
	t.step(tie)
	t.check(tie.units[0].target == foes[1], "equal HP: the nearest enemy")


func _test_rejump() -> void:
	var sim := _jumper(Vector2i(3, 9))
	var foes := _place_foes(sim, [Vector2i(0, 0), Vector2i(6, 3), Vector2i(3, 2)])
	foes[0].hp = 10
	foes[1].hp = 20
	sim.start()
	var hero := sim.units[0]
	t.step(sim)
	# The prey is kept, also when another enemy gets lower.
	foes[2].hp = 1
	t.step(sim)
	t.check(hero.target == foes[0], "keeps its prey until it dies")
	foes[2].hp = 30
	hero.stun_ticks = 10
	sim.lose_hp(foes[0], HIGH_HP * 100, "Test")
	var from := hero.cell
	var jumps: Array = []
	for i in 9:
		jumps.append_array(t._events_of(t.step(sim), "jump"))
	t.check(jumps.is_empty() and hero.cell == from, "a stunned assassin does not jump")
	for i in 3:
		jumps.append_array(t._events_of(t.step(sim), "jump"))
	t.check(jumps.size() == 1 and jumps[0]["target"] == foes[1].id and jumps[0]["from"] == from and jumps[0]["to"] == hero.cell
		and _next_to(hero, foes[1]), "jumps to the next prey once it is free")
	# Without a stun: after the delay.
	sim.lose_hp(foes[1], HIGH_HP * 100, "Test")
	var start := sim.tick
	var landed := -1
	for i in 20:
		if landed < 0 and not t._events_of(t.step(sim), "jump").is_empty():
			landed = sim.tick - start
	t.check(landed == BattleSim.JUMP_DELAY_TICKS and hero.target == foes[2], "re-jumps after a short delay (%d)" % landed)


func _test_anchor_vine() -> void:
	var relic: RelicData = t.lib.relics[&"anchor_vine"].duplicate(true)
	relic.effects[0].values["cost_no_jump"] = 1.0
	var sim := _jumper(Vector2i(3, 7), [relic] as Array[RelicData])
	var events := sim.start()
	t.check(sim.units[0].cell == Vector2i(3, 7) and t._events_of(events, "jump").is_empty()
		and not sim.units[0].flags.has("prey"), "anchor vine cancels jumps")


func _test_in_range() -> void:
	var sim := _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 6))
	var hero := sim.units[0]
	var foes := _place_foes(sim, [Vector2i(3, 3)])
	t._fill(sim, hero)
	var plan := sim.cast_plan(hero, Vector2(3, 3))
	t.check(sim.skill_aim(hero)["range"] == 7.5 and plan["in_range"] and plan["cell"] == hero.cell and plan["steps"] == 0,
		"in range: cast from its own cell")
	sim.take_events()
	t.check(t.cast_skill(sim, hero, Vector2(3, 3)), "plays")
	var events := sim.take_events()
	t.check(t._events_of(events, "cast_walk").is_empty() and t._events_of(events, "skill").size() == 1 and foes[0].hp < HIGH_HP,
		"an aim in range is cast at once")


func _test_walk_to_cast() -> void:
	var sim := _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 9))
	var hero := sim.units[0]
	var foes := _place_foes(sim, [Vector2i(3, 0)])
	t._fill(sim, hero)
	var aim := Vector2(3, 0)
	var plan := sim.cast_plan(hero, aim)
	t.check(not plan["in_range"] and plan["possible"] and plan["cell"] == Vector2i(3, 7) and plan["steps"] == 2,
		"out of range: the nearest cell that reaches (%s)" % str(plan))
	t.check(sim.skill_aim_targets(hero, aim) == [foes[0]] and sim.best_skill_aim(hero) != BattleSim.NO_AIM,
		"the preview counts from the cast cell")
	sim.take_events()
	t.check(t.cast_skill(sim, hero, aim), "an aim out of range is played")
	var events := sim.take_events()
	var mult := sim.mult.value()
	var walk: Array = t._events_of(events, "cast_walk")
	t.check(walk.size() == 1 and walk[0]["cell"] == plan["cell"] and t._events_of(events, "skill").is_empty()
		and not sim.is_holding(hero) and sim.is_walking_to_cast(hero), "the hero walks first")
	sim.gain_mana(hero, hero.max_mana * 2)
	sim.add_mana(hero, 30)
	t.check(hero.mana == 0 and not sim.is_holding(hero), "no new card charges on the way")
	var expected := _dealt_at_once(mult)
	# The Mult changes on the way; the cast keeps the one of the card.
	sim.mult._value = mult + 3.0
	var cast := _until_cast(sim, hero)
	t.check(not cast.is_empty() and hero.cell == plan["cell"] and not sim.is_walking_to_cast(hero), "arrives and casts")
	t.check(HIGH_HP - foes[0].hp > 0 and absi(HIGH_HP - foes[0].hp - expected) <= 1,
		"hits with the stored Mult (%d, at once %d)" % [HIGH_HP - foes[0].hp, expected])
	t.check(sim.tick <= BattleSim.CAST_WALK_MAX_TICKS, "within the time limit")
	# A taken cell: another one is picked.
	sim = _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 9), [t._hero("aegis_01", Vector2i(0, 9))])
	hero = sim.units[0]
	foes = _place_foes(sim, [Vector2i(3, 0)])
	sim.units[1].stun_ticks = HIGH_HP
	t._fill(sim, hero)
	t.cast_skill(sim, hero, Vector2(3, 0))
	sim.units[1].cell = plan["cell"]
	cast = _until_cast(sim, hero)
	t.check(not cast.is_empty() and hero.cell != plan["cell"] and foes[0].hp < HIGH_HP, "replans when the cell is taken")


## A Ranger reaches 6 cells but its cones are shorter: it walks up instead of hitting nobody.
func _test_short_cone() -> void:
	for index in HeroSkill.TEMPLATES.size():
		if not HeroSkill.TEMPLATES[index].has("damage"):
			continue
		for cell: Vector2i in [Vector2i(3, 0), Vector2i(1, 3), Vector2i(3, 4)]:
			for auto: bool in [false, true]:
				var sim := _caster(UnitData.UnitClass.RANGER, index, Vector2i(3, 9))
				var hero := sim.units[0]
				var foe := _place_foes(sim, [cell])[0]
				if auto:
					t.check(sim.skill_aim_targets(hero, sim.best_skill_aim(hero)).has(foe), "ranger skill %d finds %s" % [index, cell])
					sim.hold_skills = false
				t._fill(sim, hero)
				if not auto:
					t.check(t.cast_skill(sim, hero, Vector2(cell)), "ranger skill %d can be aimed at %s" % [index, cell])
				var events := sim.take_events()
				var cast: Array = t._events_of(events, "skill")
				var shown: Dictionary = cast[0] if not cast.is_empty() else _until_cast(sim, hero)
				t.check(shown.get("target", "") == foe.id, "ranger skill %d hits %s" % [index, cell])


func _test_follows() -> void:
	# The aimed enemy walks off while the hero is on its way.
	for picked: bool in [false, true]:
		var sim := _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 9))
		var hero := sim.units[0]
		var foes := _place_foes(sim, [Vector2i(3, 0), Vector2i(0, 0)])
		t._fill(sim, hero)
		t.cast_skill(sim, hero, Vector2(3, 0), foes[0] if picked else null)
		t.check(sim.is_walking_to_cast(hero), "walks to its aim")
		foes[0].cell = Vector2i(6, 1)
		if not picked:
			foes[1].cell = Vector2i(-40, -40)
		t.check(_until_cast(sim, hero).get("target", "") == foes[0].id and foes[0].hp < HIGH_HP,
			"follows an enemy that walked off (picked: %s)" % picked)


## Damage of the walking test's skill when it is cast at once from the cast cell with `mult`.
func _dealt_at_once(mult: float) -> int:
	var sim := _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 5))
	var foes := _place_foes(sim, [Vector2i(3, 0)])
	sim._mult_override = mult
	sim.cast_all(sim.units[0], {}, Vector2(3, 0))
	return HIGH_HP - foes[0].hp


func _test_auto_and_lost() -> void:
	# Not holding cards: the same walk.
	var sim := _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 9))
	sim.hold_skills = false
	var hero := sim.units[0]
	var foes := _place_foes(sim, [Vector2i(3, 0)])
	t._fill(sim, hero)
	t.step(sim)
	t.check(sim.is_walking_to_cast(hero) and foes[0].hp == HIGH_HP, "an automatic cast walks too")
	t.check(not _until_cast(sim, hero).is_empty() and foes[0].hp < HIGH_HP, "and hits")
	# Stunned on the way: it waits. Stunned too long: it casts from where it stands.
	sim = _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 9))
	hero = sim.units[0]
	_place_foes(sim, [Vector2i(3, 0)])
	t._fill(sim, hero)
	t.cast_skill(sim, hero, Vector2(3, 0))
	hero.stun_ticks = 60
	t.check(_until_cast(sim, hero, 59).is_empty() and hero.cell == Vector2i(3, 9), "waits while stunned")
	t.check(not _until_cast(sim, hero, 5).is_empty() and not sim.is_walking_to_cast(hero), "never stuck")
	# Boxed in by its own side: casts after the time limit.
	var around: Array = [Vector2i(2, 9), Vector2i(4, 9), Vector2i(2, 8), Vector2i(3, 8), Vector2i(4, 8)]
	sim = _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 9), around.map(func(c: Vector2i) -> Dictionary: return t._hero("aegis_01", c)))
	hero = sim.units[0]
	_place_foes(sim, [Vector2i(3, 0)])
	t._fill(sim, hero)
	t.cast_skill(sim, hero, Vector2(3, 0))
	for ally in sim.units.slice(1):
		ally.move_cooldown = 100000
	t.check(not _until_cast(sim, hero, BattleSim.CAST_WALK_MAX_TICKS + 2).is_empty() and hero.cell == Vector2i(3, 9),
		"a boxed in hero casts when the time is up")
	# Dying loses the cast.
	sim = _caster(UnitData.UnitClass.MAGE, 0, Vector2i(3, 9), [t._hero("aegis_01", Vector2i(0, 9))])
	hero = sim.units[0]
	_place_foes(sim, [Vector2i(3, 0)])
	t._fill(sim, hero)
	t.cast_skill(sim, hero, Vector2(3, 0))
	sim.lose_hp(hero, HIGH_HP * 100, "Test")
	t.check(not sim.is_walking_to_cast(hero) and _until_cast(sim, hero, 50).is_empty(), "a dead hero loses the cast")


func _test_strips_and_cone() -> void:
	var sim := _caster(UnitData.UnitClass.CLERIC, 0, Vector2i(3, 6))
	var hero := sim.units[0]
	var area := sim.skill_aim(hero)
	t.check(area["shape"] == CardData.AimShape.ROW and area["half_length"] == BattleSim.STRIP_HALF, "a cleric's row is a strip")
	var foes := _place_foes(sim, [Vector2i(0, 4), Vector2i(3, 4), Vector2i(5, 4), Vector2i(6, 4)])
	t.check(sim.skill_aim_targets(hero, Vector2(3, 4)) == [foes[1], foes[2]], "2.5 cells to each side of the aim")
	t.check(sim._in_area(foes.slice(0, 4), Vector2(3, 4), 0.4, CardData.AimShape.ROW).size() == 4, "spells keep the full row")
	sim = _caster(UnitData.UnitClass.WARRIOR, 0, Vector2i(3, 9))
	hero = sim.units[0]
	_place_foes(sim, [Vector2i(3, 0)])
	area = sim.skill_aim(hero)
	t.check(area["shape"] == CardData.AimShape.CONE and area["radius"] <= area["range"] + 1.0, "a cone stays short")
	var aim := sim.best_skill_aim(hero)
	var plan := sim.cast_plan(hero, aim)
	t.check(aim != BattleSim.NO_AIM and not plan["in_range"] and not sim.skill_aim_targets(hero, aim).is_empty(),
		"a far enemy: walk up and cone it")


func _test_support_reach() -> void:
	var sim := _caster(UnitData.UnitClass.CLERIC, 4, Vector2i(0, 9),
		[t._hero("aegis_01", Vector2i(1, 8)), t._hero("aegis_01", Vector2i(6, 5))])
	var hero := sim.units[0]
	t._fill(sim, hero)
	for unit in sim.units:
		unit.block = 0
	t.cast_skill(sim, hero)
	t.check(sim.units[1].block > 0 and hero.block > 0 and sim.units[2].block == 0, "support only reaches allies in range")
	sim = _caster(UnitData.UnitClass.MAGE, 5, Vector2i(0, 9), [t._hero("aegis_01", Vector2i(6, 0))])
	hero = sim.units[0]
	var far := sim.units[1]
	far.cell = Vector2i(6, 0)
	far.hp = 10
	var targets := sim.reach_targets(hero, HeroClassData.Reach.WEAKEST_ALLY, 5.0)
	t.check(targets == [hero], "the weakest hero in range")


func _test_determinism() -> void:
	var fight := func() -> String:
		var sim: BattleSim = t._sim([t._hero("nullwing", Vector2i(3, 9), 3), t._hero("emberroot", Vector2i(2, 9), 3),
			t._hero("aegis_01", Vector2i(4, 5), 3)], "golem_pair", 9)
		sim.hold_skills = true
		var log: Array = sim.start()
		while not sim.finished:
			log.append_array(t.step(sim))
			BattleBot.play_skills(sim)
		return str([sim.tick, sim.winner, log.filter(func(e: Dictionary) -> bool: return e["type"] in ["move", "jump", "cast_walk", "skill"]),
			sim.units.map(func(u: BattleUnit) -> int: return u.hp), sim.command_log])
	t.check(fight.call() == fight.call(), "jumps and walking casts are deterministic")
