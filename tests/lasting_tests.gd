extends RefCounted
## Skills that wait for the turn, jumps at the first turn, steps that cost attacks and spells that
## stay. (The hand that stays is in fight_deck_tests.)

const LINGERING: Array[String] = ["bloom_sanctuary", "inferno", "dark_energy_ball"]

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Lasting")
	_test_queued_skills()
	_test_queued_dead_and_stunned()
	_test_first_turn_jump()
	_test_steps_cost_attacks()
	_test_lingering_data()
	_test_lingering_fight()
	_test_same_seed()


## Two class heroes with a ready card each against slimes, nobody can die.
func _ready_pair(seed_value: int = 3) -> BattleSim:
	var heroes: Array = t._class_heroes()
	var sim: BattleSim = t._sim([{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(2, 5)},
		{"card": CardInstance.new(heroes[1], 2), "cell": Vector2i(4, 5)}], "slimes", seed_value)
	sim.hold_skills = true
	sim.start()
	for unit in sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
		if unit.team == BattleSim.Team.PLAYER:
			sim.gain_mana(unit, unit.max_mana)
	sim.take_events()
	return sim


func _of(events: Array[Dictionary], type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _test_queued_skills() -> void:
	var sim := _ready_pair()
	var first := sim.units[0]
	var second := sim.units[1]
	var cast_index := first.next_skill
	t.check(sim.play_skill(second) and sim.play_skill(first) and not sim.play_skill(first), "a card is played once")
	var events := sim.step()
	t.check(_of(events, "skill_queued").size() == 2 and _of(events, "skill").all(func(e: Dictionary) -> bool: return e["unit"] == "player") and sim.tick == 0, "nothing casts while planning")
	t.check(sim.is_queued(first) and not sim.is_walking_to_cast(first) and first.next_skill == cast_index and first.mana == 0
		and sim.command_log.size() == 2, "it is counted and waits")
	var rows := sim.skill_cards().filter(func(c: Dictionary) -> bool: return c["queued"])
	t.check(rows.size() == 2 and not rows[0]["ready"], "the cards show as queued")
	sim.add_mana(first, 30)
	sim.end_turn()
	var casts := {}
	for i in 12:
		for event in sim.step():
			if event["type"] == "skill" and not casts.has(event["unit"]):
				casts[event["unit"]] = sim.tick
			elif event["type"] == "cast_walk":
				casts[event["unit"]] = sim.tick
	t.check(casts.get(second.id) == 1 and casts.get(first.id) == 1 + BattleSim.QUEUE_GAP_TICKS,
		"in the order played, %d ticks apart: %s" % [BattleSim.QUEUE_GAP_TICKS, casts])
	t.check(not sim.is_queued(first) and not sim.is_queued(second), "the queue is empty")
	if not sim.is_walking_to_cast(first):
		t.check(first.mana >= 30, "mana gained while it waited starts the next bar")


func _test_queued_dead_and_stunned() -> void:
	var sim := _ready_pair()
	var first := sim.units[0]
	var second := sim.units[1]
	sim.play_skill(first)
	sim.play_skill(second)
	first.stun_ticks = 10
	sim.end_turn()
	sim.step()
	t.check(sim.is_queued(first) and not sim.is_queued(second), "a stunned caster waits, the next one goes")
	for i in 15:
		sim.step()
	t.check(not sim.is_queued(first), "and casts once it is free")
	sim = _ready_pair()
	first = sim.units[0]
	sim.play_skill(first)
	sim.lose_hp(first, 10000000, "Test")
	t.check(not sim.is_queued(first), "a fallen hero loses the cast")
	sim = _ready_pair()
	sim.play_skill(sim.units[0])
	sim.skip_to_end()
	t.check(sim.finished or not sim.is_queued(sim.units[0]), "skipping casts it")


func _test_first_turn_jump() -> void:
	var sim: BattleSim = t._sim([t._hero("nullwing", Vector2i(3, 9))], "imp_legion")
	var hero := sim.units[0]
	var events := sim.start()
	t.check(hero.cell == Vector2i(3, 9) and _of(events, "jump").is_empty(), "no jump while planning")
	sim.end_turn()
	events = sim.step()
	t.check(_of(events, "jump").size() == 1 and events.find(_of(events, "jump")[0]) >= 0 and hero.cell.y < 5, "jumps on the first tick")
	var first_action := events.map(func(e: Dictionary) -> String: return e["type"]).find("attack")
	t.check(first_action < 0 or first_action > events.find(_of(events, "jump")[0]), "before anyone acts")


## A melee hero far from a single enemy that cannot move.
func _walker(attacks_bonus: float = 0.0) -> BattleSim:
	var sim: BattleSim = t._sim([t._hero("tide_guardian", Vector2i(3, 9))], "goblins")
	sim.start()
	var hero := sim.units[0]
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.stun_ticks = 100000
		unit.hp = 100000
		unit.cell = Vector2i(unit.cell.x, 0)
	hero.bonus_hits += attacks_bonus
	return sim


func _step_ticks(sim: BattleSim) -> Array[int]:
	var hero := sim.units[0]
	var result: Array[int] = []
	var at := hero.cell
	sim.end_turn()
	for i in 49:
		sim.step()
		if hero.cell != at:
			at = hero.cell
			result.append(sim.tick)
	return result


func _test_steps_cost_attacks() -> void:
	var sim := _walker()
	var hero := sim.units[0]
	var attacks := hero.hits_per_turn()
	var expected := int(ceil(minf(attacks, sim.rules.min_steps_per_turn) if attacks < sim.rules.min_steps_per_turn else attacks))
	var steps := _step_ticks(sim)
	t.check(steps.size() >= expected - 1 and steps.size() <= expected + 1, "a step costs an attack: %s at %.2f attacks" % [steps, attacks])
	var slow := _walker(-10.0)
	steps = _step_ticks(slow)
	t.check(slow.units[0].hits_per_turn() < 1.0 and steps.size() == 2 and steps[1] - steps[0] == 25,
		"slow units still take 2 steps a turn: %s" % [steps])
	var fast := _walker(3.0)
	t.check(_step_ticks(fast).size() > expected, "more attacks are more steps")


func _test_lingering_data() -> void:
	for id in LINGERING:
		var data: CardData = t.card(id)
		var text := data.build_description(1)
		t.check(data.is_aimed() and data.linger_turns in [1, 2] and not data.linger_effects.is_empty()
			and text.contains("Stays %d turn" % data.linger_turns) and text.contains("at the end of each turn"), "%s stays: %s" % [id, text])
	var merged := CardData.merge_of(t.card("inferno"), t.card("dark_energy_ball"))
	t.check(merged.linger_turns == 2 and merged.linger_effects.size() == 2 and merged.linger_element(1) == CardData.Element.DARK,
		"a merged spell keeps what stays")


## One enemy that stands still under a spell that stays.
func _burning(id: String) -> BattleSim:
	var sim: BattleSim = t._sim([], "slimes", 7)
	sim.start()
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.max_hp = 100000
		unit.hp = 100000
		unit.block = 0
		unit.stun_ticks = 100000
	sim.commander.max_hp = 100000
	sim.commander.hp = 100000
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	sim.play_spell(CardInstance.new(t.card(id)), null, Vector2(foe.cell))
	return sim


func _test_lingering_fight() -> void:
	var sim := _burning("dark_energy_ball")
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	var zones := _of(sim.take_events(), "zone")
	t.check(zones.size() == 1 and zones[0]["kind"] == "dark" and zones[0]["turns"] == 1 and zones[0]["cells"].has(foe.cell), "an area is left")
	t.check(sim.lingering().size() == 1 and sim.lingering()[0]["turns_left"] == 1, "the UI can list it")
	var hp := foe.hp
	for i in 30:
		sim.step()
	t.check(foe.hp == hp, "it waits while you plan")
	var mark := foe.mark
	sim.end_turn()
	var hits: Array = []
	var ends: Array = []
	while not sim.planning:
		var events := sim.step()
		hits.append_array(_of(events, "damage").filter(func(e: Dictionary) -> bool: return e["target"] == foe.id))
		ends.append_array(_of(events, "zone_end"))
	t.check(hits.size() == 1 and ends.size() == 1 and ends[0]["id"] == zones[0]["id"] and sim.lingering().is_empty(),
		"once at the end of the turn: %d" % hits.size())
	t.check(foe.mark == mark, "no marks per tick")
	var row: Dictionary = sim.source_stats().filter(func(r: Dictionary) -> bool: return r["id"] == &"dark_energy_ball")[0]
	t.check(row["uses"] == 1 and row["damage"] == 100000 - foe.hp, "all of it is booked on the spell")

	# The same card on the same spot renews; another spot lies next to it.
	sim = _burning("inferno")
	var at := Vector2(sim.living(BattleSim.Team.ENEMY)[0].cell)
	var old: String = sim.lingering()[0]["id"]
	sim.play_spell(CardInstance.new(t.card("inferno")), null, at)
	t.check(sim.lingering().size() == 1 and sim.lingering()[0]["id"] != old, "renewed")
	sim.play_spell(CardInstance.new(t.card("dark_energy_ball")), null, at)
	t.check(sim.lingering().size() == 2, "areas overlap")

	# Heroes are healed while they stand in it.
	sim = t._sim([t._hero("tide_guardian", Vector2i(3, 9))], "slimes")
	sim.start()
	var hero := sim.units[0]
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.stun_ticks = 100000
	hero.max_hp = 100000
	hero.hp = 1000
	hero.stun_ticks = 100000
	sim.commander.hp = 10
	sim.play_spell(CardInstance.new(t.card("bloom_sanctuary")), null, Vector2(hero.cell))
	var healed := hero.hp
	sim.run_turn()
	t.check(hero.hp == healed + 5, "healing at the end of the turn: %d" % (hero.hp - healed))
	t.check(sim.commander.hp == 10, "a zone with its own version for DAVID leaves him out: %d" % sim.commander.hp)


func _test_same_seed() -> void:
	var states: Array[String] = []
	for run_index in 2:
		var sim := _ready_pair(11)
		BattleBot.play_skills(sim)
		var foe := sim.living(BattleSim.Team.ENEMY)[0]
		sim.play_spell(CardInstance.new(t.card("inferno")), null, Vector2(foe.cell))
		sim.run_turn()
		sim.run_turn()
		var parts: PackedStringArray = []
		for unit in sim.units:
			parts.append("%s %d %d %s" % [unit.id, unit.hp, unit.mana, unit.cell])
		states.append(",".join(parts))
	t.check(states[0] == states[1], "same seed, same fight")
