extends RefCounted
## Steering: a skill card aimed at an enemy sends that one hero at it.

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Steer")
	_test_walks_to_the_aimed_one()
	_test_death_and_reaim()
	_test_aim_without_focus()
	_test_automatic_and_own_side()
	_test_assassin()


func _heroes_of(assassin: bool) -> Array:
	return t._class_heroes().filter(func(c: CardData) -> bool:
		return (c.unit.hero_class.unit_class == UnitData.UnitClass.ASSASSIN) == assassin)


## Two heroes with full bars in the front row, each next to its own enemy; the third enemy stands far off.
## Nobody falls and the enemies stand still.
func _sim(first: CardData) -> BattleSim:
	var second: CardData = _heroes_of(false)[1]
	var sim: BattleSim = t._sim([{"card": CardInstance.new(first, 2), "cell": Vector2i(0, 5)},
		{"card": CardInstance.new(second, 2), "cell": Vector2i(6, 5)}], "slimes", 5)
	sim.hold_skills = true
	sim.start()
	var foes := sim.living(BattleSim.Team.ENEMY)
	var cells: Array[Vector2i] = [Vector2i(0, 4), Vector2i(6, 4), Vector2i(3, 0)]
	for i in foes.size():
		sim.place_unit(foes[i], cells[i] if i < cells.size() else Vector2i(i, 1))
	for unit in sim.units:
		unit.max_hp = 1000000
		unit.hp = 1000000
		if unit.team == BattleSim.Team.ENEMY:
			unit.attack = 0
			unit.stun_ticks = 100000
		else:
			sim.gain_mana(unit, unit.max_mana)
	sim.take_events()
	return sim


## [near the first hero, near the second, far]
func _foes(sim: BattleSim) -> Array[BattleUnit]:
	return sim.living(BattleSim.Team.ENEMY)


## Ids `hero` hits with basic attacks in `turns` turns.
func _hits(sim: BattleSim, hero: BattleUnit, turns: int) -> Array:
	var targets: Array = []
	for i in turns:
		for event in sim.run_turn():
			if event["type"] == "damage" and event["basic"] and event["source"] == hero.id:
				targets.append(event["target"])
	return targets


func _only(targets: Array, foe: BattleUnit) -> bool:
	return not targets.is_empty() and targets.all(func(id: String) -> bool: return id == foe.id)


func _recharge(sim: BattleSim, hero: BattleUnit) -> void:
	if not sim.is_holding(hero):
		sim.gain_mana(hero, hero.max_mana - hero.mana)


func _test_walks_to_the_aimed_one() -> void:
	var sim := _sim(_heroes_of(false)[0])
	var hero := sim.units[0]
	var other := sim.units[1]
	var far := _foes(sim)[2]
	var beside := _foes(sim)[1]
	t.check(sim.play_skill(hero, BattleSim.NO_AIM, far), "the skill is played at the far enemy")
	var events := sim.take_events()
	t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "steer" and e["unit"] == hero.id and e["target"] == far.id),
		"a steer event")
	t.check(sim.ordered_target(hero) == far and sim.ordered_target(other) == null, "only that hero gets the order")
	var mine: Array = []
	var theirs: Array = []
	for i in 6:
		for event in sim.run_turn():
			if event["type"] == "damage" and event["basic"]:
				if event["source"] == hero.id:
					mine.append(event["target"])
				elif event["source"] == other.id:
					theirs.append(event["target"])
	t.check(_only(mine, far), "it walks past the nearer enemy and hits the aimed one: %s" % [mine])
	t.check(_only(theirs, beside), "the other hero chooses for itself: %s" % [theirs])
	t.check(_only(_hits(sim, hero, 2), far), "and it stays on it the next turns")
	far.flags["wake"] = true
	t.check(sim.ordered_target(hero) == null, "a hidden enemy is left for now")
	far.flags.erase("wake")
	t.check(sim.ordered_target(hero) == far, "and taken up again")


func _test_death_and_reaim() -> void:
	var sim := _sim(_heroes_of(false)[0])
	var hero := sim.units[0]
	var far := _foes(sim)[2]
	var beside := _foes(sim)[1]
	sim.play_skill(hero, BattleSim.NO_AIM, far)
	_hits(sim, hero, 3)
	_recharge(sim, hero)
	t.check(sim.play_skill(hero, BattleSim.NO_AIM, beside) and sim.ordered_target(hero) == beside, "another skill re-aims")
	_hits(sim, hero, 3)
	t.check(_only(_hits(sim, hero, 2), beside), "and the hero goes there")
	sim.lose_hp(beside, beside.hp, "Test", null, false)
	t.check(not hero.flags.has(BattleSim.ORDER), "the order ends with its enemy")
	var after := _hits(sim, hero, 4)
	t.check(not after.is_empty() and not after.has(beside.id), "and the hero moves on")


func _test_aim_without_focus() -> void:
	for card: CardData in _heroes_of(false):
		var sim := _sim(card)
		var hero := sim.units[0]
		var far := _foes(sim)[2]
		if sim.skill_aim(hero).is_empty() or not sim.skill_aim_targets(hero, Vector2(far.cell)).has(far):
			continue
		t.check(sim.play_skill(hero, Vector2(far.cell)) and sim.ordered_target(hero) == far, "an aim without a click picks the enemy at it")
		return
	t.check(false, "a hero whose aim reaches the far enemy")


func _test_automatic_and_own_side() -> void:
	var sim := _sim(_heroes_of(false)[0])
	var hero := sim.units[0]
	t.check(sim.play_skill(hero) and not hero.flags.has(BattleSim.ORDER), "no aim, no order")
	t.check(sim.command_log[-1]["auto"], "and the log says so")
	for card: CardData in _heroes_of(false):
		var other := _sim(card)
		var buffer := other.units[0]
		for index in buffer.hero_skills.size():
			buffer.next_skill = index
			if not other.skill_aim(buffer).is_empty():
				continue
			var far := _foes(other)[2]
			buffer.flags[BattleSim.ORDER] = far.id
			t.check(other.play_skill(buffer, BattleSim.NO_AIM, other.units[1]) and other.ordered_target(buffer) == far,
				"a skill for your own side leaves the order")
			return
	t.check(false, "a hero with a skill without damage")


func _test_assassin() -> void:
	var sim := _sim(_heroes_of(true)[0])
	var hero := sim.units[0]
	var far := _foes(sim)[2]
	var near := _foes(sim)[0]
	near.hp = 500000 # The lowest: what it would jump to by itself.
	t.check(sim.play_skill(hero, BattleSim.NO_AIM, far), "the assassin's skill is played")
	t.check(_only(_hits(sim, hero, 3), far), "it jumps to the ordered enemy and stays on it")
	t.check(sim.cells_apart(hero.cell, far.cell) <= 1, "next to it")
	_recharge(sim, hero)
	t.check(sim.play_skill(hero, BattleSim.NO_AIM, near), "and is aimed again")
	t.check(_only(_hits(sim, hero, 3), near), "it jumps over")
