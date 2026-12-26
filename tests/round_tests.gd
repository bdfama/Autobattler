extends RefCounted
## Fights in two rounds (RoundRules). Part of tests/run_tests.gd.

const BOSS := &"worldeater"
const MOBS := &"slimes"
const FIRE := CardData.Element.FIRE

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Rounds")
	_test_one_round_unchanged()
	_test_kill_while_planning()
	_test_kill_while_running()
	_test_carry_over_and_factors()
	_test_boss_round()
	_test_blow_limit()
	_test_wisphalo()
	_test_trick_ends()
	_test_loss_and_replay()


# ---------------------------------------------------------------- helpers

func _sim(encounter: EncounterData, next: EncounterData = null, seed_value: int = 3, act: int = 1) -> BattleSim:
	var heroes: Array = [t._hero(String(t._class_heroes()[0].id), Vector2i(2, 5), 2)]
	var sim := BattleSim.new(t.lib.rules, 100000, 100000, heroes, encounter, 4, [] as Array[RelicData], seed_value, act)
	if next != null:
		sim.use_next_round(next)
	return sim


func _enc(id: StringName) -> EncounterData:
	return t.lib.encounters[id]


func _epic(trick: String) -> EncounterData:
	var encounter: EncounterData = _enc(&"golem_pair").duplicate()
	encounter.trick = t.lib.tricks[StringName(trick)]
	return encounter


func _wipe(sim: BattleSim) -> void:
	for unit in sim.living(BattleSim.Team.ENEMY):
		for blow in 20: # An Elite or boss survives a single one (BlowLimit).
			if unit.is_alive():
				sim.lose_hp(unit, 1000000, "Test")


func _card(damage: int) -> CardInstance:
	var data := CardData.new()
	data.id = &"test_spell"
	data.kind = CardData.Kind.SPELL
	data.element = FIRE
	data.cost = 1
	var hit := DamageEffect.new()
	hit.amount = damage
	hit.strip_block = true
	hit.target = Effect.Target.ALL_ENEMIES
	data.effects = [hit]
	return CardInstance.new(data)


## Ends the turn and runs it out; returns its events.
func _finish_turn(sim: BattleSim) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	while not sim.finished and not sim.planning:
		events.append_array(sim.step())
	return events


func _has(events: Array, type: String) -> bool:
	return events.any(func(e: Dictionary) -> bool: return e["type"] == type)


# ---------------------------------------------------------------- tests

func _test_one_round_unchanged() -> void:
	var a := _sim(_enc(MOBS))
	var b := _sim(_enc(MOBS), null)
	b.use_next_round(null)
	a.run_to_end()
	b.run_to_end()
	t.check(a.rounds() == 1 and a.round == 1 and a.next_encounter() == null, "one round without a next one")
	t.check(a.winner == b.winner and a.tick == b.tick and a.commander.hp == b.commander.hp, "and it runs as before")


func _test_kill_while_planning() -> void:
	var sim := _sim(_enc(MOBS), _enc(&"goblins"))
	sim.start()
	var first := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> String: return u.id)
	t.check(sim.rounds() == 2 and sim.next_encounter() == _enc(&"goblins"), "the next round is known")
	t.check(sim.play_spell(_card(1000000)), "the card is played")
	var events := sim.take_events()
	t.check(not sim.finished and sim.planning and sim.round == 2 and sim.turn == 1, "round 2 comes at once")
	var starts := events.filter(func(e: Dictionary) -> bool: return e["type"] == "round_start")
	var ids := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> String: return u.id)
	t.check(starts.size() == 1 and starts[0]["round"] == 2 and starts[0]["rounds"] == 2 and starts[0]["units"] == ids
		and not ids.is_empty(), "round_start names the new units")
	t.check(ids.all(func(id: String) -> bool: return not first.has(id)), "with ids of their own")
	var cells: Dictionary = {}
	for unit in sim.units:
		if unit.is_alive():
			cells[unit.cell] = true
	t.check(cells.size() == sim.units.filter(func(u: BattleUnit) -> bool: return u.is_alive()).size(), "each on its own cell")
	t.check(sim.next_encounter() == null, "nothing after it")
	sim.play_spell(_card(1000000))
	t.check(sim.finished and sim.winner == "player", "the win needs both rounds")


func _test_kill_while_running() -> void:
	var sim := _sim(_enc(MOBS), _enc(&"goblins"))
	sim.start()
	sim.end_turn()
	sim.step()
	_wipe(sim)
	t.check(not sim.finished and sim.round == 1 and not sim.planning, "it waits for the end of the turn")
	var events := _finish_turn(sim)
	t.check(sim.round == 2 and sim.planning and sim.turn == 2 and _has(events, "round_start"), "then round 2 comes")
	sim = _sim(_enc(MOBS), _enc(&"goblins"))
	sim.start()
	sim.end_turn()
	sim.step()
	_wipe(sim)
	var kept := sim.skip_to_end()
	t.check(sim.round == 2 and _has(kept, "round_start"), "skip_to_end brings round 2 too")
	while not sim.finished:
		sim.skip_to_end()
	t.check(sim.round == 2, "and finishes the fight")


func _test_carry_over_and_factors() -> void:
	var plain := _sim(_enc(MOBS))
	var sim := _sim(_enc(MOBS), _enc(MOBS))
	var weak := sim.living(BattleSim.Team.ENEMY)[0]
	var full := plain.living(BattleSim.Team.ENEMY)[0]
	t.check(weak.max_hp == roundi(full.max_hp * t.lib.rules.first_round_hp) and weak.attack < full.attack,
		"round 1 enemies are weaker")
	sim.start()
	var hero := sim.living(BattleSim.Team.PLAYER)[0]
	sim.lose_hp(hero, 3, "Test")
	sim.commander.hp -= 7
	sim.play_spell(_card(1000000))
	var back := sim.living(BattleSim.Team.ENEMY)
	t.check(sim.round == 2 and hero.hp == hero.max_hp - 3 and sim.commander.hp == 100000 - 7, "HP carries over")
	t.check(sim.mult.streak == 1 and sim.cards_played == 1, "and so does the combo")
	t.check(back[0].max_hp == full.max_hp and back[0].hp == full.max_hp, "the last round has full strength")


func _test_boss_round() -> void:
	var sim := _sim(_enc(MOBS), _enc(BOSS))
	var bans: Array[Dictionary] = [{"id": &"toll", "element": 0}]
	sim.use_bans(bans)
	sim.use_marks(1)
	sim.start()
	t.check(sim.boss_rules == null and sim.boss_skills == null and sim.ban_rules == null, "no boss in round 1")
	sim.end_turn()
	_finish_turn(sim)
	_wipe(sim)
	sim.take_events()
	t.check(sim.round == 2 and sim.boss_rules != null and sim.boss_skills != null and sim.ban_rules != null,
		"the boss, its skills and the bans come with round 2")
	t.check(sim.boss_rules.boss.is_boss and sim.leader == sim.boss_rules.boss, "and it leads")
	t.check(is_equal_approx(sim.marks.share, t.lib.rules.mark_boss_share), "marks hit at the boss share")
	var turn := sim.turn
	var seen := 0
	for i in 3:
		if sim.boss_skills.next() != null and seen == 0:
			seen = sim.turn - turn + 1
		sim.commander.hp = sim.commander.max_hp
		sim.run_turn()
	t.check(seen == 3, "its first skill counts from the round's start (%d)" % seen)


## The boss of round 2 is as safe from one blow as a boss that is there from the start.
func _test_blow_limit() -> void:
	var sim := _sim(_enc(MOBS), _enc(BOSS))
	sim.start()
	_wipe(sim)
	sim.take_events()
	t.check(sim.round == 2 and sim.leader.is_boss, "the boss came")
	sim.play_spell(_card(100000000))
	t.check(sim.leader.is_alive() and sim.leader.hp < sim.leader.max_hp, "one card does not kill the boss of round 2")
	t.check(not sim.finished, "the fight goes on")


func _test_wisphalo() -> void:
	var sim := _sim(_enc(MOBS), _enc(&"goblins"))
	sim.start()
	var start := sim.world_end_start()
	sim.end_turn()
	_finish_turn(sim)
	sim.play_spell(_card(1000000))
	t.check(sim.round == 2 and sim.world_end_start() == start + 1 and sim.turns_until_world_end() == start - 1,
		"WISPHALO counts from the round's start")
	sim = _sim(_enc(MOBS), _enc(&"goblins"))
	sim.start()
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.hp = 1
	while sim.turn < sim.world_end_start():
		sim.turn += 1
	sim.end_turn()
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.stun_ticks = 1000
	for unit in sim.living(BattleSim.Team.PLAYER):
		unit.stun_ticks = 1000
	_finish_turn(sim)
	t.check(not sim.finished and sim.round == 2, "WISPHALO ending round 1 brings round 2")


func _test_trick_ends() -> void:
	var sim := _sim(_epic("jailer"), _enc(&"goblins"))
	sim.start()
	t.check(sim.trick_rules != null and sim.trick_rules.jailed != null, "the trick of round 1 works")
	sim.play_spell(_card(1000000))
	var events := sim.take_events()
	t.check(sim.round == 2 and sim.trick_rules == null, "and ends with it")
	t.check(events.any(func(e: Dictionary) -> bool: return e["type"] == "trick" and String(e["step"]) == "unlock"), "locks open")
	sim = _sim(_enc(MOBS), _epic("hexer"))
	sim.start()
	sim.play_spell(_card(1000000))
	t.check(sim.trick_rules != null and sim.trick_rules.leader == sim.leader, "a trick of round 2 starts there")


func _test_loss_and_replay() -> void:
	var sim := _sim(_enc(MOBS), _enc(&"goblins"))
	sim.start()
	sim.end_turn()
	sim.commander.hp = 0
	_wipe(sim)
	_finish_turn(sim)
	t.check(sim.finished and sim.winner == "enemies" and sim.round == 1, "falling with the last enemy is a loss")
	var runs: Array[String] = []
	for i in 2:
		var fight := _sim(_enc(MOBS), _enc(BOSS), 11, 2)
		var log: Array = fight.start()
		while not fight.finished:
			fight.end_turn()
			log.append_array(_finish_turn(fight))
		runs.append(str(log))
	t.check(runs[0] == runs[1], "the same seed gives the same fight")
