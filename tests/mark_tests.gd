extends RefCounted
## Enemies that go for You (MarkRules). Part of tests/run_tests.gd.

var t ## The test run: check(), lib, _sim(), _hero().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Marks")
	_test_off_without_use_marks()
	_test_order()
	_test_kinds()
	_test_blocked_walker()
	_test_walker_skill()
	_test_merged_range()
	_test_heal_on_david()
	_test_who_is_never_marked()
	_test_plan_comes_true()
	_test_redirect()
	_test_random_hits()
	_test_drawn_away()
	_test_on_you()
	_test_held_in_melee()


## A fight in which nobody falls and only the enemies do damage.
func _fight(count: int, encounter: String = "slimes") -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5), 4), t._hero("aegis_01", Vector2i(2, 6), 4)], encounter)
	for unit: BattleUnit in sim.units + ([sim.commander] as Array[BattleUnit]):
		unit.crit_chance = 0
		unit.start_block = 0.0
		# Hero skills scale with their own HP: enemies get far more, so none of them falls.
		unit.max_hp = 1000000000 if unit.team == BattleSim.Team.ENEMY else 1000000
		unit.hp = unit.max_hp
		if unit.team == BattleSim.Team.PLAYER:
			unit.attack = 0
	sim.use_marks(count)
	return sim


func _test_off_without_use_marks() -> void:
	t.check(_fight(0).marks == null, "no marks without a count")


## Who is marked first: boss on even turns, ranged, flyer, walker, tank.
func _test_order() -> void:
	var sim := _fight(3, "slime_flood")
	var foes := sim.living(BattleSim.Team.ENEMY)
	_shape(foes[0], 1, false, UnitData.UnitClass.SENTINEL)
	_shape(foes[1], 1, false)
	_shape(foes[2], 1, true)
	for i in range(3, foes.size()):
		_shape(foes[i], 1, false)
	_shape(foes[foes.size() - 1], 4, false)
	var walker := foes[1]
	sim.start()
	for turn in 3:
		t.check(sim.marks.marked[0] == foes[foes.size() - 1] and sim.marks.marked[1] == foes[2], "turn %d: ranged, then the flyer" % sim.turn)
		t.check(sim.marks.marked[2] == walker, "turn %d: the walker on its way stays" % sim.turn)
		sim.run_turn()

	sim = _fight(10)
	foes = sim.living(BattleSim.Team.ENEMY)
	_shape(foes[0], 1, false, UnitData.UnitClass.SENTINEL)
	foes[1].is_boss = true
	sim.start()
	t.check(sim.marks.marked[sim.marks.marked.size() - 1] == foes[0], "the tank comes last")
	sim.run_turn()
	t.check(sim.marks.marked[0] == foes[1], "the boss goes first on an even turn")


## Gives `foe` its own data with this kind of attack.
func _shape(foe: BattleUnit, attack_range: int, flies: bool, unit_class: int = UnitData.UnitClass.WARRIOR) -> void:
	foe.data = foe.data.duplicate()
	foe.data.flies = flies
	foe.data.unit_class = unit_class as UnitData.UnitClass
	foe.data.hunt = UnitData.Hunt.NEAREST
	foe.attack_range = attack_range


## One marked enemy alone against the heroes at `cells`, standing at `cell`.
func _lone(cell: Vector2i, attack_range: int, flies: bool, cells: Array[Vector2i] = []) -> BattleSim:
	var heroes: Array = []
	for spot in cells:
		heroes.append(t._hero("mosswarden", spot, 4))
	var sim: BattleSim = t._sim(heroes, "slimes")
	for unit: BattleUnit in sim.units + ([sim.commander] as Array[BattleUnit]):
		unit.crit_chance = 0
		unit.start_block = 0.0
		unit.max_hp = 1000000
		unit.hp = unit.max_hp
		if unit.team == BattleSim.Team.PLAYER:
			unit.attack = 0
	var foes := sim.living(BattleSim.Team.ENEMY)
	for i in range(1, foes.size()):
		sim.units.erase(foes[i])
	_shape(foes[0], attack_range, flies)
	foes[0].cell = cell
	foes[0].max_mana = 0
	sim.commander.attack = 0
	sim.use_marks(1)
	sim.start()
	return sim


## Runs one turn and checks it against the plan: {"hits" on You, "events", "plan"}.
func _turn(sim: BattleSim, label: String) -> Dictionary:
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	var plan := EnemyPlans.of(sim, foe)
	var hp := sim.commander.hp
	var events := sim.run_turn()
	var hits := 0
	for event: Dictionary in events:
		if event["type"] == "damage" and event["target"] == sim.commander.id and event["source"] == foe.id:
			hits += 1
	var expected: int = plan["hits"] if plan["target"] == sim.commander else 0
	t.check(hits == expected and hp - sim.commander.hp == expected * plan["damage"],
		"%s: announced %d x %d, got %d hits for %d" % [label, expected, plan["damage"], hits, hp - sim.commander.hp])
	return {"hits": hits, "events": events, "plan": plan, "foe": foe}


func _test_kinds() -> void:
	var sim := _lone(Vector2i(6, 0), 4, false, [Vector2i(3, 5)])
	var run := _turn(sim, "ranged")
	t.check(run["hits"] > 0 and run["foe"].cell == Vector2i(6, 0), "a ranged enemy shoots from where it stands")

	sim = _lone(Vector2i(6, 0), 1, true, [Vector2i(3, 5)])
	run = _turn(sim, "flyer")
	var foe: BattleUnit = run["foe"]
	t.check(foe.cell == Vector2i(0, 9) and run["hits"] > 0, "a flyer flies to You: %s" % foe.cell)
	t.check(run["events"].any(func(e: Dictionary) -> bool: return e["type"] == "jump" and e["unit"] == foe.id), "with a jump")

	sim = _lone(Vector2i(6, 0), 1, false)
	foe = sim.living(BattleSim.Team.ENEMY)[0]
	var total := 0
	for turn in 4:
		var running := sim.marks.is_running(foe)
		var on_you := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
		var from := foe.cell
		run = _turn(sim, "walker turn %d" % (turn + 1))
		t.check(on_you["running"] == (1 if running and run["hits"] == 0 else 0), "running counts who comes and does not hit")
		t.check(run["hits"] == 0 or BattleSim.cells_apart(foe.cell, BattleSim.PLAYER_CELL) <= MarkRules.REACH, "no hit from afar")
		t.check(turn > 0 or BattleSim.cells_apart(from, foe.cell) > 1, "it runs: %s -> %s" % [from, foe.cell])
		total += run["hits"]
	t.check(total > 0 and not sim.marks.is_running(foe), "the walker arrives and strikes")


func _test_blocked_walker() -> void:
	var sim := _lone(Vector2i(6, 0), 1, false, [Vector2i(5, 0), Vector2i(5, 1), Vector2i(6, 1)])
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	for hero in sim.living(BattleSim.Team.PLAYER):
		hero.stun_ticks = 1000
	var plan := EnemyPlans.of(sim, foe)
	t.check(plan["target"] != sim.commander and plan["hits"] > 0, "closed in: the plan shows the hero")
	var run := _turn(sim, "blocked")
	t.check(foe.cell == Vector2i(6, 0) and run["events"].any(func(e: Dictionary) -> bool:
		return e["type"] == "damage" and e["source"] == foe.id and e["target"] != sim.commander.id), "it hits a hero in reach")


## A walker's skill reaches You only from within REACH; a flyer's always does.
func _test_walker_skill() -> void:
	for case: Array in [[Vector2i(6, 0), false, false], [Vector2i(0, 8), false, true], [Vector2i(6, 0), true, true]]:
		var sim := _lone(case[0], 1, case[1], [Vector2i(3, 5)])
		var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
		var on_you := sim.get_targets(foe, Effect.Target.ALL_ENEMIES).has(sim.commander)
		t.check(on_you == case[2], "skill from %s (flies %s) reaches You: %s" % [case[0], case[1], case[2]])


func _test_merged_range() -> void:
	var kept: CardData = t.card("mosswarden")
	var part: CardData = kept.duplicate()
	part.unit = kept.unit.duplicate()
	part.unit.attack_range = kept.unit.attack_range + 3
	var card := CardInstance.new(kept, 2)
	card.part = part
	card.part_level = 2
	var sim: BattleSim = t._sim([{"card": card, "cell": Vector2i(3, 5)}], "slimes")
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	t.check(hero.merged and hero.attack_range == kept.unit.attack_range, "a merged hero keeps the range of the kept one")


func _test_heal_on_david() -> void:
	var heal := HealEffect.new()
	heal.amount = 30
	heal.per_level = 0
	heal.target = Effect.Target.WEAKEST_ALLY
	var block := BlockEffect.new()
	block.target = Effect.Target.ALLY
	for radius: float in [0.0, 0.8]:
		for heroes: bool in [true, false]:
			var sim: BattleSim = t._sim([t._hero("mosswarden", Vector2i(3, 5))] if heroes else [], "slimes")
			var card: CardInstance = t._spell_of([heal, block], 0, 1, radius)
			sim.start()
			sim.commander.hp = sim.commander.max_hp / 4
			var hero_block := 0
			for hero in sim.living(BattleSim.Team.PLAYER):
				hero.hp = hero.max_hp / 2
				hero_block += hero.block
			var label := "radius %s, heroes %s" % [radius, heroes]
			t.check(DavidTarget.can(sim, card) and DavidTarget.bot_wants(sim), "%s: David may be healed" % label)
			t.check(BattleBot.pick_focus(sim, card) == sim.commander, "%s: the bot heals him" % label)
			var picks := sim.aim_targets(card, Vector2(sim.commander.cell), sim.commander) if radius > 0.0 else sim.card_picks(card)
			t.check(picks.has(sim.commander), "%s: he can be picked" % label)
			var hp := sim.commander.hp
			var before := sim.living(BattleSim.Team.PLAYER).map(func(u: BattleUnit) -> int: return u.hp)
			sim.play_spell(card, sim.commander)
			t.check(sim.commander.hp > hp and sim.commander.block == 1, "%s: heal and Block go to David" % label)
			t.check(sim.living(BattleSim.Team.PLAYER).map(func(u: BattleUnit) -> int: return u.hp) == before, "%s: not to heroes" % label)
			if heroes:
				hp = sim.commander.hp
				sim.play_spell(card)
				t.check(sim.commander.hp == hp, "%s: without a choice it picks a hero" % label)
	var named := CardData.new()
	named.effects.assign([heal])
	t.check(named.build_description().contains("%s or a hero" % PlayerClassData.card_name()), named.build_description())
	t.check(not heal.describe(0).contains(" or "), "only card texts name David")


func _test_who_is_never_marked() -> void:
	var sim := _fight(10)
	var foes := sim.living(BattleSim.Team.ENEMY)
	foes[0].stun_ticks = sim.turn_ticks()
	foes[1].flags["wake"] = true
	sim.start()
	t.check(not foes[0] in sim.marks.marked and not foes[1] in sim.marks.marked, "stunned and waiting enemies are not marked")


## Damage on You is announced as it happens, with the factor of the world.
func _test_plan_comes_true() -> void:
	var before: Array[float] = t.lib.rules.mark_damage
	var totals: Array[int] = []
	for factor: float in [1.0, 2.0]:
		t.lib.rules.mark_damage = [factor] as Array[float]
		var sim := _fight(2)
		for foe in sim.living(BattleSim.Team.ENEMY):
			_shape(foe, 4, false) # Ranged: the heroes can't hold them.
		sim.start()
		var total := 0
		for turn in 3:
			var plan := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
			t.check(plan["attackers"] >= 1, "an enemy comes for You in turn %d" % sim.turn)
			var hp := sim.commander.hp
			for foe in sim.marks.marked:
				t.check(EnemyPlans.of(sim, foe)["target"] == sim.commander, "%s is announced to attack You" % foe.id)
			sim.run_turn()
			var lost := hp - sim.commander.hp
			t.check(absi(lost - plan["loss"]) <= maxi(roundi(plan["loss"] * 0.35), 3),
				"x%.0f turn %d: announced %d, lost %d" % [factor, turn + 1, plan["loss"], lost])
			total += lost
		totals.append(total)
	t.lib.rules.mark_damage = before
	t.check(totals[1] > totals[0] * 1.6, "mark_damage counts: %d -> %d" % [totals[0], totals[1]])


func _only_you(sim: BattleSim, targets: Array[BattleUnit]) -> bool:
	return targets.size() == 1 and targets[0] == sim.commander


func _test_redirect() -> void:
	var sim := _fight(1)
	sim.start()
	var foe: BattleUnit = sim.marks.marked[0]
	_shape(foe, 4, false)
	var heroes := sim.living(BattleSim.Team.PLAYER)
	for kind: Effect.Target in [Effect.Target.ENEMY, Effect.Target.WEAKEST_ENEMY]:
		t.check(_only_you(sim, sim.get_targets(foe, kind, null, 2)), "one or some targets become You")
	t.check(_only_you(sim, sim.get_targets(foe, Effect.Target.RANDOM_ENEMY)), "a single random hit becomes You")
	var two := sim.get_targets(foe, Effect.Target.RANDOM_ENEMY, null, 2)
	t.check(two.size() == 2 and two[0] == sim.commander and two[1] in heroes, "of two random targets the first is You")
	var all := sim.get_targets(foe, Effect.Target.ALL_ENEMIES)
	t.check(all.size() == heroes.size() + 1 and all.count(sim.commander) == 1, "all heroes and You once")


## Thousand Blades and Chain Lightning: the 1st and 4th random hit on You, the plan says the same.
func _test_random_hits() -> void:
	for id: String in ["first_champion", "storm_harpy"]:
		var on_you := 2 if id == "first_champion" else 1
		var on_heroes := 4 if id == "first_champion" else 1
		for block: int in [0, 1]:
			var sim := _fight(1)
			sim.start()
			var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
			foe.data = t.lib.units[StringName(id)]
			foe.ability_name = foe.data.ability_name
			foe.ability_effects.assign(foe.data.ability_effects)
			foe.max_mana = foe.data.ability_mana
			foe.mana = foe.max_mana
			foe.attack_range = 4 # A walker's skill would not reach You from afar.
			sim.marks.marked.assign([foe])
			sim.commander.block = block
			EnemyPlans.draw_targets(sim)
			var planned := {}
			for entry: Dictionary in EnemyPlans.of(sim, foe)["skills"][0]["targets"]:
				planned[entry["unit"].id] = 0 if block > 0 and entry["unit"] == sim.commander else entry["damage"]
			var hp := {}
			for unit: BattleUnit in sim.living(BattleSim.Team.PLAYER) + ([sim.commander] as Array[BattleUnit]):
				hp[unit.id] = unit.hp
			sim.take_events()
			sim.cast_all(foe)
			var hits := {true: 0, false: 0}
			for event: Dictionary in sim.take_events():
				if event["type"] == "damage" and event["source"] == foe.id:
					hits[event["target"] == sim.commander.id] += 1
			t.check(hits[true] == on_you and hits[false] == on_heroes, "%s: %d on You, %d on heroes" % [id, hits[true], hits[false]])
			for unit: BattleUnit in sim.living(BattleSim.Team.PLAYER) + ([sim.commander] as Array[BattleUnit]):
				var lost: int = hp[unit.id] - unit.hp
				t.check(lost == planned.get(unit.id, 0), "%s block %d, %s: announced %d, lost %d" % [id, block, unit.id, planned.get(unit.id, 0), lost])
			t.check(sim.commander.block == 0, "%s: one Block for the whole skill" % id)


func _test_drawn_away() -> void:
	var sim := _fight(1)
	sim.start()
	var foe: BattleUnit = sim.marks.marked[0]
	t.check(sim.marks.goes_for_you(foe), "a marked enemy goes for You")
	sim.skill_rules.taunting = true
	t.check(sim.marks.goes_for_you(foe), "also under Come at Me")
	sim.skill_rules.taunting = false
	foe.data = foe.data.duplicate()
	foe.data.hunt = UnitData.Hunt.WEAKEST
	var totem := sim.living(BattleSim.Team.PLAYER)[0]
	totem.data = totem.data.duplicate()
	totem.data.totem = true
	t.check(totem.is_totem() and not sim.marks.goes_for_you(foe), "a totem draws a marked hunter away")
	t.check(EnemyPlans.of(sim, foe)["target"] == totem, "and the plan says so")


func _test_on_you() -> void:
	var sim := _fight(1)
	sim.start()
	var full := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
	sim.commander.shield = 1
	var shielded := EnemyPlans.on_you(EnemyPlans.all(sim), sim)
	t.check(full["attacks"] > 0 and not full["deadly"], "an attack is coming, not deadly")
	t.check(shielded["loss"] == full["loss"] - 1, "Shield takes from the loss")
	sim.commander.hp = 1
	t.check(EnemyPlans.on_you(EnemyPlans.all(sim), sim)["deadly"], "deadly at 1 HP")


## A marked walker or flyer next to a hero that fights it stays there, and the plan says so.
func _test_held_in_melee() -> void:
	for case: Array in [[false, UnitData.Hunt.NEAREST], [true, UnitData.Hunt.NEAREST], [false, UnitData.Hunt.PLAYER]]:
		var sim := _lone(Vector2i(3, 4), 1, case[0], [Vector2i(3, 5), Vector2i(2, 4)])
		var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
		var heroes := sim.living(BattleSim.Team.PLAYER)
		foe.data.hunt = case[1]
		sim.marks.marked.assign([foe])
		heroes[0].target = null
		heroes[1].target = null
		foe.target = null
		t.check(sim.marks.held_by(foe) == heroes[0], "a hero next to it that is about to pick it holds it already")
		heroes[0].target = foe
		t.check(not sim.marks.goes_for_you(foe) and sim.marks.held_by(foe) == heroes[0], "a hero in melee holds it (flies %s)" % case[0])
		for hero in heroes:
			hero.stun_ticks = 1000
		var plan := EnemyPlans.of(sim, foe)
		t.check(plan["target"] == heroes[0], "the plan shows that hero")
		var events := sim.run_turn()
		t.check(foe.cell == Vector2i(3, 4) and events.any(func(e: Dictionary) -> bool:
			return e["type"] == "damage" and e["source"] == foe.id and e["target"] == heroes[0].id) \
			and not events.any(func(e: Dictionary) -> bool: return e.get("source", "") == foe.id and e.get("target", "") == sim.commander.id),
			"and it fights that hero, not You")
		heroes[0].target = foe
		sim.marks.draw()
		t.check(not foe in sim.marks.marked, "a held enemy gets no mark")
	var far := _lone(Vector2i(3, 4), 4, false, [Vector2i(3, 5)])
	var shooter: BattleUnit = far.living(BattleSim.Team.ENEMY)[0]
	far.living(BattleSim.Team.PLAYER)[0].target = shooter
	far.marks.marked.assign([shooter])
	t.check(far.marks.goes_for_you(shooter), "a ranged enemy is not held")
