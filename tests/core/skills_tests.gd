extends RefCounted
## Player skills, hero skills, skill cards and aiming. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


## Your own two skills charge during the fight, cost nothing and count in the order.
func test_player_skills() -> void:
	for player_class: PlayerClassData in t.lib.classes.values():
		var types := player_class.skills.map(func(c: CardData) -> int: return c.combo_type)
		t.check(types.size() == 2 and types.has(CardData.ComboType.DETONATE) and types.has(CardData.ComboType.BRIDGE),
			"%s starts with a Detonate and a Bridge" % player_class.id)
		for data in player_class.skills:
			t.check(t.lib.player_skills.get(data.id) == data and not t.lib.cards.has(data.id) and (data.player_charge_turns() > 0) != data.ultimate
				and data.element != CardData.Element.NEUTRAL and data.build_description() != "", "player skill %s is complete" % data.id)

	var sim := t._spell_sim()
	t.check(sim.player_skill_cards().is_empty() and not sim.play_player_skill(0), "no skills without a class")
	sim.use_player_skills((t.lib.classes[&"warrior"] as PlayerClassData).skills)
	var horn := sim.player_skills[1]
	t.check(not sim.play_player_skill(1) and is_equal_approx(sim.player_skill_cards()[1]["charge"], float(t.lib.rules.player_skill_start_turns) / horn.data.player_charge_turns()),
		"a signature starts partly charged")
	t.check(not sim.play_player_skill(0) and sim.player_skill_cards()[0]["charge"] == 0.0 and sim.player_skill_cards()[0]["ultimate"], "an ultimate starts empty")
	for unit in sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
		unit.start_block = 0.0
	sim.start()
	var ready := []
	for i in horn.data.player_charge_turns() - t.lib.rules.player_skill_start_turns:
		for event in sim.run_turn():
			if event["type"] == "player_skill_ready":
				ready.append(event["index"])
	var row := sim.player_skill_cards()[1]
	t.check(row["ready"] and row["charge"] == 1.0 and row["turns"] == 0 and ready.count(1) == 1, "ready once charged, and says so once")
	sim.ultimate_charge = 100.0
	sim.mult.count_card(CardData.Element.FIRE, 1)
	sim.mult.count_card(CardData.Element.WATER, 1)
	var value := sim.mult.value()
	var after: float = sim.outlook(sim.player_skills[1])["after"]
	t.check(is_equal_approx(after, value + t.lib.rules.mult_bridge_card) and sim.play_player_skill(1) and is_equal_approx(sim.mult.value(), after)
		and sim.mult.bridged, "the Bridge keeps the Mult and adds a little")
	value = after
	var hp := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> int: return u.hp)
	t.check(sim.play_player_skill(0) and sim.mult.value() == 1.0, "the Detonate ends it")
	var hurt := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> int: return u.hp)
	var lost := 0
	for i in hp.size():
		lost += hp[i] - hurt[i]
	t.check(lost >= int(45 * value * t.lib.rules.detonate_factor * 0.5), "and hits hard: %d" % lost)
	t.check(not sim.play_player_skill(0) and not sim.player_skill_cards()[0]["ready"], "then it charges again")
	var later := BattleSim.new(t.lib.rules, 50, 50, [], t.lib.encounters[&"slimes"], 1, [] as Array[RelicData], 1, 3)
	later.use_player_skills((t.lib.classes[&"mage"] as PlayerClassData).skills)
	t.check(later.player_skills[0].level == 3, "they grow with the world")


## Come at Me: the harmful skills of enemies and bosses hit You instead of your heroes, once per skill.
func test_come_at_me_skills() -> void:
	var come: CardData = t.lib.player_skills[&"iron_thorns"]
	var sim := t._spell_sim()
	sim.use_player_skills([come] as Array[CardData])
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	foe.ability_effects.assign([t.make_effect(DamageEffect.new(), {"amount": 40, "target": Effect.Target.ALL_ENEMIES}),
		t.make_effect(DamageEffect.new(), {"amount": 10, "target": Effect.Target.RANDOM_ENEMY}),
		t.make_effect(ApplyStatusEffect.new(), {"status": BattleUnit.Status.POISON, "stacks": 2, "target": Effect.Target.ALL_ENEMIES})])
	foe.ability_name = "Test Skill"
	foe.max_mana = 100
	foe.mana = 100
	sim.commander.max_hp = 10000
	sim.commander.hp = 10000
	sim.start()
	sim.player_skills[0].level = 1
	sim.skill_rules.use(sim, PlayerSkillRules.effect_of(come), 1)
	foe.mana = foe.max_mana
	var heroes := sim.living(BattleSim.Team.PLAYER)
	var hp := heroes.map(func(u: BattleUnit) -> int: return u.hp)
	EnemyPlans.draw_targets(sim)
	var planned: Array = EnemyPlans.of(sim, foe)["skills"][0]["targets"]
	t.check(planned.size() == 1 and planned[0]["unit"] == sim.commander, "the plan shows the skill on You")
	var foe_hp := foe.hp
	sim.take_events()
	sim.cast_all(foe)
	var hits := t._events_of(sim.take_events(), "damage").filter(func(e: Dictionary) -> bool: return e["source"] == foe.id)
	t.check(hits.size() == 2 and hits.all(func(e: Dictionary) -> bool: return e["target"] == sim.commander.id),
		"a skill on all and a random one hit You, once each")
	t.check(heroes.map(func(u: BattleUnit) -> int: return u.hp) == hp
		and heroes.all(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) == 0),
		"and nothing reaches the heroes")
	t.check(sim.commander.get_status(BattleUnit.Status.POISON) == 2, "its debuff lands on You")
	t.check(hits.size() == 2 and hits[0]["amount"] + hits[0]["blocked"] + hits[1]["amount"] + hits[1]["blocked"]
		== planned[0]["damage"], "the less applies, as the plan says")
	t.check(foe.hp < foe_hp, "and the skill is hit back")

	var boss: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	var skills := BossSkills.new()
	skills.boss = boss
	for id: StringName in [&"duel", &"molten_shell", &"magma_breath"]:
		var skill := BossSkillData.new()
		skill.id = id
		var planned_on := skills.planned_hits(sim, skill)
		t.check(planned_on.size() == 1 and planned_on[0][0] == sim.commander, "%s goes for You" % id)
	sim.skill_rules.on_turn_end(sim)
	sim.cast_all(boss)
	foe.mana = foe.max_mana
	sim.cast_all(foe)
	t.check(heroes.any(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) > 0), "after the turn the heroes are hit again")


func test_player_skill_bar() -> void:
	t.root.size = Vector2i(1280, 720)
	var screen := await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01")), Vector2i(2, 6): CardInstance.new(t.card("aegis_01"))})
	screen.call("_start_fight")
	var bar: Control = screen.get("_player_tiles")
	var sim: BattleSim = screen.get("sim")
	t.check(bar.count() == 2 and not bar.is_ready(0) and not screen.play_player_skill(0), "two own skills stand on the field, empty")
	t._check_on_screen(bar, "own skills")
	sim.ultimate_charge = 100.0
	sim._player_charge[1] = sim.player_skills[1].data.player_charge_turns()
	screen.call("_after_events")
	t.check(bar.is_ready(0) and bar.is_ready(1), "they fill up")
	var aimer: Node = screen.get("_aim")
	t.press_key(KEY_W)
	t.check(aimer.active() and sim.player_skill_cards()[1]["ready"] and bar.is_ready(1), "W picks the second up")
	t.press_key(KEY_W)
	t.check(not sim.player_skill_cards()[1]["ready"] and not bar.is_ready(1), "W again plays it")
	for foe: BattleUnit in sim.living(BattleSim.Team.ENEMY):
		foe.max_hp = 100000
		foe.hp = 100000
		foe.block = 0
	sim.living(BattleSim.Team.ENEMY)[0].cell = Vector2i(0, 8)
	t.check(screen.play_player_skill(0) and aimer.active() and sim.player_skill_cards()[0]["ready"], "one press only picks the Detonate up")
	t.check(screen.play_player_skill(0) and not sim.player_skill_cards()[0]["ready"], "the second sets it off, without aiming")
	t.check(sim.living(BattleSim.Team.ENEMY).all(func(u: BattleUnit) -> bool: return u.hp < u.max_hp), "and hits the whole field, your half too")
	screen.free()
	# With one hero, Rally has one target: the key casts it at once.
	screen = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen.call("_start_fight")
	sim = screen.get("sim")
	sim._player_charge[1] = sim.player_skills[1].data.player_charge_turns()
	screen.call("_after_events")
	t.press_key(KEY_W)
	t.check(not screen.get("_aim").active() and not sim.player_skill_cards()[1]["ready"], "with one target W casts at once")
	screen.free()


## Two level 2 class heroes that cast when their bar is filled by hand; skill cards on.
func _card_sim() -> BattleSim:
	var heroes := t._class_heroes()
	var sim := t._sim([{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(2, 5)},
		{"card": CardInstance.new(heroes[1], 2), "cell": Vector2i(4, 5)}], "slimes", 3)
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 1000
		unit.start_block = 0.0
	sim.start()
	sim.hold_skills = true
	return sim


func test_skill_cards() -> void:
	var sim := _card_sim()
	var hero := sim.units[0]
	var other := sim.units[1]
	var next := hero.next_skill
	t._fill(sim, hero)
	var events := sim.take_events()
	var cards := sim.ready_skills()
	t.check(cards.size() == 1 and cards[0]["unit"] == hero and cards[0]["playable"] and cards[0]["time_left"] == 1.0
		and cards[0]["element"] == int(hero.element) and cards[0]["name"] == sim.next_cast(hero)["name"]
		and t._events_of(events, "skill_ready").size() == 1 and t._events_of(events, "skill").is_empty()
		and hero.next_skill == next and hero.mana == hero.max_mana, "a full bar waits as a skill card")
	sim.add_mana(hero, 5)
	t.check(hero.mana == hero.max_mana and sim.ready_skills().size() == 1 and sim.take_events().is_empty(), "mana of a waiting hero is saved")
	var expected := sim.mult_gain_skill(hero)
	var state := sim.rng.state
	t.check(expected > 0.19 and sim.mult_gain_skill(hero) == expected and sim.rng.state == state and sim.mult.value() == 1.0
		and sim.mult_gain_skill(other) == 0.0, "mult_gain_skill changes nothing")
	t.check(not t.cast_skill(sim, other) and t.cast_skill(sim, hero) and not t.cast_skill(sim, hero), "play_skill plays a waiting card once")
	events = sim.take_events()
	var types := events.map(func(e: Dictionary) -> String: return e["type"])
	t.check(sim.mult.best >= 1.1 and sim.mult.last_element == int(hero.element) and hero.mana == 5 and hero.next_skill == next + 1
		and t._events_of(events, "skill_gone")[0]["played"] and types.find("mult") < types.find("skill"),
		"a played skill card counts before its skill")

	# Not played: it casts alone, without Mult and without touching the order.
	sim = _card_sim()
	hero = sim.units[0]
	t._fill(sim, hero)
	hero.stun_ticks = 30
	for i in 30:
		t.step(sim)
	t.check(sim.ready_skills().size() == 1 and sim.ready_skills()[0]["time_left"] == 1.0, "a stunned hero's card waits")
	hero.stun_ticks = 20
	t.check(not sim.ready_skills()[0]["playable"] and not t.cast_skill(sim, hero), "a Stunned hero can't be played")
	hero.statuses.clear()
	for i in 3:
		sim.run_turn()
	t.check(sim.is_holding(hero), "a card waits for the player")
	sim.hold_skills = false
	events = t.step(sim)
	t.check(not sim.is_holding(hero) and hero.next_skill == 1 and sim.mult.value() == 1.0 and sim.mult.streak == 0
		and not t._events_of(events, "skill_gone")[0]["played"] and not t._events_of(events, "skill").is_empty(),
		"an unplayed skill casts alone without Mult")

	sim = _card_sim()
	hero = sim.units[0]
	t._fill(sim, hero)
	sim.drain_mana(hero, 1)
	t.check(sim.ready_skills().is_empty() and hero.next_skill == 0
		and not t._events_of(sim.take_events(), "skill_gone")[0]["played"], "drained mana takes the card away")
	t._fill(sim, hero)
	sim.lose_hp(hero, 100000, "Burn")
	t.check(sim.ready_skills().is_empty() and hero.mana == 0 and hero.next_skill == 0, "a dead hero loses the card")

	# Repeats cast directly and never become cards.
	sim = _card_sim()
	hero = sim.units[0]
	sim.cast_all(hero, {"skill": 0, "perk": true})
	t.check(sim.ready_skills().is_empty(), "a repeat cast is no card")

	sim = _card_sim()
	hero = sim.units[0]
	t._fill(sim, hero)
	sim.skip_to_end()
	t.check(hero.next_skill == 1 and sim.ready_skills().is_empty() and sim.hold_skills, "skip_to_end casts waiting skills at once")

	# The bot: deterministic, plays cards and raises the Mult.
	var runs: Array = []
	for i in 2:
		var heroes := t._class_heroes()
		var fight := t._sim([{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(2, 5)},
			{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(4, 5)}], "slimes", 7, [], 8)
		for unit in fight.units:
			if unit.team == BattleSim.Team.ENEMY:
				unit.max_hp *= 10
				unit.hp = unit.max_hp
		fight.hold_skills = true
		fight.start()
		var played := 0
		while not fight.finished:
			t.step(fight)
			BattleBot.play_skills(fight)
		played = fight.command_log.size()
		runs.append([fight.tick, fight.winner, fight.mult.value(), played])
	t.check(runs[0] == runs[1] and runs[0][3] > 1 and runs[0][2] > 1.0, "the bot plays skill cards: %s" % [runs])
	var dud := t._spell_of([t.make_effect(DamageEffect.new(), {"amount": 1})])
	var lit := t._spell_of([t.make_effect(DamageEffect.new(), {"amount": 1})])
	lit.data.element = CardData.Element.LIGHT
	var hand: Array[CardInstance] = [dud, lit]
	t.check(BattleBot.pick_card(t._spell_sim(), hand) == lit and BattleBot.pick_card(t._spell_sim(), hand, -1) == lit,
		"the bot picks the card with the highest gain")


func test_hybrids_and_fused_skills() -> void:
	var base := t._sim([t._hero("tide_guardian", Vector2i(3, 5))], "slimes").units[0]
	var hero := t._hero("tide_guardian", Vector2i(3, 5))
	hero["card"].part = t.card("ember_knight")
	var sim := t._sim([hero], "slimes")
	var unit := sim.units[0]
	var knight := t.card("ember_knight").unit
	t.check(unit.max_hp == base.max_hp + int(round(knight.max_hp * t.lib.rules.hybrid_stat_share)), "hybrid HP %d" % unit.max_hp)
	t.check(unit.part_ability.get("name", "") == knight.ability_name, "hybrid keeps the part's ability")
	t.check(unit.part_on_hit.size() == knight.on_hit_effects.size(), "hybrid keeps the part's on-hit")
	sim.start()
	unit.mana = unit.max_mana
	var casts := t._events_of(t.step(sim), "ability")
	t.check(casts.size() == (2 if base.data.has_ability() else 1), "both abilities cast together: %d" % casts.size())

	var fused := func(a: String, b: String) -> BattleUnit:
		var entry := t._hero("thorn_archer", Vector2i(3, 9), 2)
		var gear := CardInstance.new(t.card(a))
		gear.part = t.card(b)
		entry["card"].items.append(gear)
		entry["card"].items.append(CardInstance.new(t.card("frost_shard")))
		return t._sim([entry], "slimes").units[0]
	var plain := t._sim([t._hero("thorn_archer", Vector2i(3, 9), 2)], "slimes").units[0]
	var double: BattleUnit = fused.call("swift_strikes", "concussion")
	var more := t.card("swift_strikes").bonus_attacks
	t.check(is_equal_approx(double.hits_per_turn(), plain.hits_per_turn() + more), "fused speed adds up")
	t.check(double.nth_attacks.size() == 1, "fused keeps the hit-count passive")
	var mixed: BattleUnit = fused.call("fire_nova", "test_spike")
	t.check(mixed.skill_casts.size() == 2 and mixed.skill_casts.any(func(c: Dictionary) -> bool: return c["name"] == "Molten Rift"),
		"fused actives combo and leave other skills alone: %d" % mixed.skill_casts.size())
	var same: BattleUnit = fused.call("fire_nova", "fire_nova")
	t.check(same.skill_casts.size() == 3, "same element casts both")


func test_class_heroes() -> void:
	var types := {UnitData.HeroType.NATURE: 0, UnitData.HeroType.MECH: 0}
	for hero_card: CardData in t._class_heroes():
		var unit := hero_card.unit
		types[unit.hero_type] += 1
		t.check(unit.skill_names.size() == HeroSkill.TEMPLATES.size() and unit.skill_statuses.size() == HeroSkill.TEMPLATES.size()
			and unit.skill_buffs.size() == HeroSkill.TEMPLATES.size(), "%s has every skill" % unit.id)
		for index in HeroSkill.TEMPLATES.size():
			var template := HeroSkill.TEMPLATES[index]
			t.check(not template.has("status") or unit.skill_statuses[index] != HeroSkill.NO_STATUS, "%s skill %d has a status" % [unit.id, index])
	t.check(types[UnitData.HeroType.NATURE] + types[UnitData.HeroType.MECH] == 19, "19 Nature and Mech heroes: %s" % [types])
	t.check(t.lib.hero_classes.size() == 6, "six hero classes")
	# Picking skills: 3 of 5 from level 3, nothing to pick before.
	var hero := CardInstance.new(t.card("emberroot"), 3)
	t.check(hero.active_skills(false) == HeroSkill.default_picks(3), "a level 3 hero starts with the default skills")
	hero.pick_skill(7, false)
	t.check(hero.active_skills(false).size() == 3 and hero.active_skills(false).has(7), "a picked skill replaces the oldest")
	hero.pick_skill(0, false)
	t.check(not hero.active_skills(false).has(0), "skills of another level can't be picked")
	hero.level = 4
	t.check(hero.active_skills(false) == HeroSkill.default_picks(4), "a new level brings new skills")
	# From level 3 one of them is a Detonate of your choice, which stays.
	for level: int in [1, 2, 3, 4]:
		hero.level = level
		var detonates := hero.active_skills(false).filter(func(i: int) -> bool: return i in HeroSkill.DETONATES)
		t.check(hero.active_skills(false).size() == 3 and detonates.is_empty() == (level < 3), "a Detonate from level 3 (level %d)" % level)
	hero.level = 3
	hero.pick_detonate(14)
	hero.pick_detonate(9)
	t.check(hero.active_skills(false)[0] == 14 and hero.active_skills(false).size() == 3, "the chosen Detonate, no other skill")
	hero.level = 4
	t.check(hero.active_skills(false) == [14, 11, 12], "it stays at the next level")
	var run := t._fresh_run()
	run.pending_level_ups.clear()
	var riser := CardInstance.new(t.card("emberroot"), 2)
	run.deck.assign([riser])
	run._queue_level_up(riser)
	t.check(run.pending_level_ups.size() == 1, "nothing to choose at level 2 but a perk")
	riser.level = 3
	run.pending_level_ups.clear()
	run._queue_level_up(riser)
	t.check(run.pending_level_ups.size() == 2 and run.pending_level_ups[0]["detonates"].size() == 3, "level 3 lets you choose a Detonate")
	var asks: Control = load("res://scripts/ui/level_up_picker.gd").new()
	t.root.add_child(asks)
	asks._pick(1)
	t.check(riser.detonate_skill() == 11 and run.pending_level_ups.size() == 1, "the picker asks it before the perk")
	asks.free()
	run.pending_level_ups.clear()
	run._queue_level_up(riser)
	t.check(run.pending_level_ups.size() == 1, "and only once")
	run.pending_level_ups.clear()
	run.deck.clear()
	# A merged hero casts the skills of both halves in turns, each in its own element.
	hero.level = 2
	hero.part = t.card("cryo_frame")
	hero.part_level = 1
	hero.origin = CardInstance.Origin.HYBRID
	var sim := t._sim([{"card": hero, "cell": Vector2i(3, 9)}], "slimes")
	var mage := sim.units[0]
	var halves: Array = mage.hero_skills.map(func(s: Dictionary) -> bool: return s.get("part", false))
	t.check(halves.count(true) == 3 and halves.count(false) == HeroSkill.PICKS + 2 and mage.hero_skills[0].has("fusion") and mage.part_power > 0.0,
		"a merged hero has its fusion skill, a Detonate, its own skills and those of the other half")
	var names: Array = []
	sim.start()
	for i in 2:
		sim.cast_hero_skill(mage, mage.hero_skills[i + 1])
	for event in sim._take_events():
		if event["type"] == "skill":
			names.append(event["fx"])
	t.check(names == ["fire", "water"], "halves take turns: %s" % [names])
	t.check(sim._merged_power(mage, false) <= mage.skill_power(false) * t.lib.rules.merge_power_cap + 0.01, "a merge adds a capped bonus")
	# Buffs wear off exactly.
	var strength := mage.strength
	sim.add_buff(mage, HeroSkill.Buff.STRENGTH, 30)
	sim.add_buff(mage, HeroSkill.Buff.STRENGTH, 30)
	t.check(mage.strength == strength + 30, "the same buff does not stack")
	sim.tick += HeroSkill.BUFF_TURNS * sim.turn_ticks()
	sim._tick_mods()
	sim._tick_regen(mage)
	t.check(mage.strength == strength, "a buff wears off")
	# The same fight twice gives the same result.
	var team: Array = [t._hero("solpetal", Vector2i(3, 5), 4), t._hero("stormpiercer", Vector2i(3, 9), 4), t._hero("gravemind_unit", Vector2i(2, 9), 4)]
	var first := t._sim(team, "golem_pair", 5)
	var second := t._sim(team, "golem_pair", 5)
	t.check(first.run_to_end() == second.run_to_end() and first.tick == second.tick, "class hero fights are deterministic")


func test_aimed_skills() -> void:
	for hero_card: CardData in t._class_heroes():
		var unit := hero_card.unit
		t.check(HeroSkill.shape_of(unit, 0) != HeroSkill.shape_of(unit, 1), "%s has two shapes at level 1" % unit.id)

	# A cone opens 40 degrees to each side of the line from its origin to the aim.
	var sim := t._sim([t._hero("emberroot", Vector2i(3, 6))], "imps")
	var foes := sim.living(BattleSim.Team.ENEMY)
	var cells: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 3), Vector2i(6, 4)]
	for i in 3:
		foes[i].cell = cells[i]
	var three := foes.slice(0, 3)
	var origin := Vector2(3, 6)
	var cone := CardData.AimShape.CONE
	t.check(sim._in_area(three, Vector2(3, 5), 4.0, cone, origin) == [foes[0], foes[1]], "a cone hits in front, not to the side")
	t.check(sim._in_area(three, Vector2(3, 0), 3.0, cone, origin) == [foes[0]], "the radius is the length of a cone")
	t.check(sim._in_area(three, Vector2(6, 4), 4.0, cone, origin) == [foes[1], foes[2]], "the aim turns the cone")
	t.check(sim._in_area(three, origin, 4.0, cone, origin) == [foes[0], foes[1]], "aimed on itself a cone points up")

	# Playing the card with an aim.
	sim = _card_sim()
	var hero := sim.units[0]
	t.check(sim.skill_aim(hero)["shape"] == HeroSkill.shape_of(hero.hero_skills[0]["unit"], hero.hero_skills[0]["index"]),
		"the next skill has its class shape")
	t._fill(sim, hero)
	sim.take_events()
	var miss := Vector2(-20, 30)
	if sim.skill_aim(hero)["shape"] == CardData.AimShape.CONE:
		miss = Vector2(hero.cell) + Vector2.DOWN
	var state := sim.rng.state
	t.check(sim.skill_aim_targets(hero, miss).is_empty() and not t.cast_skill(sim, hero, miss) and sim.is_holding(hero)
		and sim.mult.value() == 1.0 and sim.take_events().is_empty(), "an aim that hits nobody is refused")
	var best := sim.best_skill_aim(hero)
	var picked := sim.skill_aim_targets(hero, best)
	t.check(not picked.is_empty() and sim.best_skill_aim(hero) == best and sim.rng.state == state, "best_skill_aim hits without dice")
	t.check(t.cast_skill(sim, hero), "no aim plays the card")
	var cast: Dictionary = t._events_of(sim.take_events(), "skill")[0]
	t.check(cast["area"]["aim"] == best and sim.command_log[-1]["aim"] == best, "no aim means best_skill_aim")
	var ids := picked.map(func(u: BattleUnit) -> String: return u.id)
	t.check(cast["targets"].size() == ids.size() and ids.all(func(id: String) -> bool: return cast["targets"].has(id)),
		"an aimed skill hits exactly its targets")

	# A chosen aim: only what is under it is hit.
	sim = _card_sim()
	hero = sim.units[0]
	var all := sim.living(BattleSim.Team.ENEMY)
	var alone := all[0]
	for i in all.size():
		all[i].cell = Vector2i(1, 4) if i == 0 else Vector2i(6, 0)
		all[i].max_hp = 1000
		all[i].hp = 1000
	t._fill(sim, hero)
	sim.take_events()
	var at := Vector2(alone.cell)
	var expected := sim.skill_aim_targets(hero, at)
	t.check(expected == [alone] and t.cast_skill(sim, hero, at), "one enemy under the aim")
	t.check(all.all(func(u: BattleUnit) -> bool: return (u.hp < u.max_hp) == (u == alone)), "only that enemy is hurt")

	var fight := func() -> String:
		var run := t._sim([t._hero("emberroot", Vector2i(3, 5), 4), t._hero("stormpiercer", Vector2i(3, 9), 4)], "golem_pair", 9)
		run.hold_skills = true
		run.start()
		while not run.finished:
			t.step(run)
			BattleBot.play_skills(run)
		return str([run.tick, run.units.map(func(u: BattleUnit) -> int: return u.hp), run.command_log])
	t.check(fight.call() == fight.call(), "aimed skills are deterministic")


## Skill names everywhere carry a popup with the full text and the mana cost.
func test_skill_popups() -> void:
	var info_script: GDScript = load("res://scripts/ui/skill_info.gd")
	var hero := CardInstance.new(t._class_heroes()[0])
	var infos: Array = info_script.of_card(hero)
	t.check(infos.size() == HeroSkill.PICKS and infos.all(func(i: Dictionary) -> bool: return i["turns"] > 0 and i["text"] != ""),
		"each skill has its text and charge turns")
	var chip: Control = info_script.chip(infos[0])
	t.root.add_child(chip)
	chip.mouse_entered.emit()
	var readout: Object = load("res://scripts/ui/card_readout.gd").get("_instance")
	t.check(readout.get("owner_control") == chip and readout.get("_title").text == infos[0]["title"]
		and readout.get("_subtitle").text == GameRules.ready_every_text(infos[0]["turns"]) and readout.get("_subtitle").find_child("ComboIcon", false, false) != null,
		"hovering a skill name explains it")
	chip.mouse_exited.emit()
	t.check(readout.get("owner_control") == null, "and leaving closes it")
	chip.free()


func test_skill_aiming() -> void:
	var screen := await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))}, 1)
	var run := t.root.get_node("RunState")
	screen._start_fight()
	screen.set_process(false)
	screen.hand.clear()
	screen._refresh_hand()
	var sim: BattleSim = screen.sim
	var hand_view: Control = screen.get("_hand_view")
	var hero := sim.units[0]
	sim.gain_mana(hero, 1000)
	screen._play._apply_events(sim.take_events())
	var view: Control = hand_view.card_for_unit(hero)
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	var aimer: Node = screen.get("_aim")
	var area := sim.skill_aim(hero)
	t.check(not area.is_empty(), "the skill has a shape")
	screen._unhandled_key_input(key)
	t.check(aimer.active() and aimer.skill == hero and sim.is_holding(hero) and view.selected, "key 1 aims it first")
	t._right_click(screen)
	t.check(not aimer.active() and sim.is_holding(hero) and not view.selected and sim.mult.value() == 1.0, "cancel keeps the card")
	screen._unhandled_key_input(key)
	var best := sim.best_skill_aim(hero)
	screen._unhandled_key_input(key)
	t.check(not aimer.active() and not sim.is_holding(hero) and sim.command_log[-1]["aim"] == best, "a second press casts at the best aim")
	sim._queue_ready = 0 # It casts when the turn runs.
	sim._release_queued()
	screen._play._apply_events(sim.take_events())
	t.check(screen.find_child("SkillFlash", true, false) != null, "its area flashes")

	# Click the card, then click the field.
	t._fill(sim, hero)
	screen._play._apply_events(sim.take_events())
	var at := Vector2.INF
	var cell := Vector2i(-1, -1)
	for foe in sim.living(BattleSim.Team.ENEMY):
		var point := t._center(screen, foe.cell)
		if aimer._on_field(point) and not sim.skill_aim_targets(hero, Vector2(foe.cell)).is_empty():
			at = point
			cell = foe.cell
	t.check(at != Vector2.INF, "an enemy can be clicked")
	view = hand_view.card_for_unit(hero)
	var on_card: Vector2 = view.get_global_rect().get_center()
	view.pressed_down.emit(on_card)
	screen._input(t._button(on_card, false))
	t.check(aimer.skill == hero and sim.is_holding(hero), "clicking the card starts aiming")
	screen._input(t._motion(at))
	t.check(aimer.hint().begins_with("Click to cast") and sim.is_holding(hero), "the shape follows the pointer")
	screen._input(t._button(at, true))
	screen._input(t._button(at, false))
	t.check(not aimer.active() and not sim.is_holding(hero)
			and sim.command_log[-1]["aim"].distance_to(Vector2(cell)) < 0.01, "clicking the field casts there")

	sim._queue_ready = 0
	sim._release_queued()
	# Dragging the card onto the field.
	t._fill(sim, hero)
	screen._play._apply_events(sim.take_events())
	hand_view.card_for_unit(hero).pressed_down.emit(on_card)
	screen._input(t._motion(at, MOUSE_BUTTON_MASK_LEFT))
	screen._input(t._button(at, false))
	t.check(not aimer.active() and not sim.is_holding(hero), "dragging the card onto the field casts it")

	sim._queue_ready = 0
	sim._release_queued()
	# The card goes away while aiming.
	t._fill(sim, hero)
	screen._play._apply_events(sim.take_events())
	screen.play_skill(hero)
	hero.stun_ticks = 10
	aimer._process(0.1)
	t.check(not aimer.active() and sim.is_holding(hero), "a stunned hero's aim is cancelled")
	hero.stun_ticks = 0

	# A skill without damage is played at once.
	var entry: Dictionary = sim._hero_entry(hero, hero.next_skill)
	for index in HeroSkill.TEMPLATES.size():
		if not HeroSkill.TEMPLATES[index].has("damage"):
			entry["index"] = index
			break
	screen._play._apply_events(sim.take_events())
	t.check(sim.skill_aim(hero).is_empty() and screen.play_skill(hero) and aimer.active() and sim.is_holding(hero),
			"a skill without a shape is picked up first")
	screen.play_skill(hero)
	if aimer.active(): # One that needs a unit stays held.
		t.check(not sim.skill_picks(hero).is_empty() and sim.is_holding(hero), "and waits for its unit")
	else:
		t.check(not sim.is_holding(hero), "and the second press plays it")
	screen.free()
	run.deck.clear()
