extends RefCounted
## The rules of a fight: moving, hitting, ending, combat terms. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_mana_and_abilities() -> void:
	var sim := t._sim([t._hero("ember_knight", Vector2i(3, 5))], "slimes")
	var knight := sim.units[0]
	t.check(knight.max_mana == 100, "a light ability charges in one turn")
	sim.start()
	var cast := false
	for i in 600:
		for event in t.step(sim):
			cast = cast or (event["type"] == "ability" and event["unit"] == knight.id)
		if sim.finished:
			break
	t.check(cast, "ember knight casts Flame Slash during a fight")
	var elite := t._sim([t._hero("tide_guardian", Vector2i(3, 5))], "golem_pair")
	t.check(elite.trick_rules != null and elite.trick_rules.leader == elite.units[1]
		and elite.units.filter(func(u: BattleUnit) -> bool: return " the " in u.display_name).size() == 1, "an elite fight has one leader with a trick")
	t.check(elite.units[1].max_mana > 0 and elite.units[1].ability_name == t.lib.encounters[&"golem_pair"].enemies[0].unit.ability_name,
		"the leader keeps its own skill")
	t.check(t._sim([], "slimes").trick_rules == null, "normal fights have no trick")


func test_wounds_and_nasty_enemies() -> void:
	var wounded := t._hero("ember_knight", Vector2i(3, 5))
	wounded["card"].wound = 0.5
	var sim := t._sim([wounded], "slimes")
	t.check(sim.units[0].hp == int(round(sim.units[0].max_hp * 0.5)), "a wounded hero starts the fight with its lost HP missing")
	var act1 := t._sim([], "slimes")
	var act3 := BattleSim.new(t.lib.rules, 50, 50, [], t.lib.encounters[&"slimes"], 1, [] as Array[RelicData], 1, 3)
	t.check(act3.units.size() > act1.units.size(), "later acts bring extra enemies")
	var last: int = t.lib.rules.worlds_per_run
	t.check(BattleSim.enemy_hp_curve(t.lib.rules, 1, last + 2) > BattleSim.enemy_hp_curve(t.lib.rules, 1, last) * 1.5, "Eternal acts scale up faster")
	# Goblins put a curse card in your deck with Dirty Trick.
	var goblins := t._sim([t._hero("tide_guardian", Vector2i(3, 5))], "goblins")
	goblins.start()
	for i in 1500:
		t.step(goblins)
		if goblins.finished:
			break
	t.check(not goblins.added_curses.is_empty(), "goblins add a curse card to your deck")
	# Gear adds to the attack; Weak cuts the whole hit.
	var armed := t._hero("ember_knight", Vector2i(3, 5))
	armed["card"].items.append(CardInstance.new(t._plain_gear(4, 0)))
	var weak_sim := t._sim([armed], "slimes")
	var knight := weak_sim.units[0]
	var bare := t._sim([t._hero("ember_knight", Vector2i(3, 5))], "slimes").units[0]
	t.check(knight.attack > bare.attack, "items add attack")
	knight.change_status(BattleUnit.Status.WEAK, 3)
	var foe := weak_sim.units[1]
	t._clear_defenses(foe)
	var before := foe.hp
	weak_sim.deal_damage(knight, foe, 100)
	t.check(before - foe.hp == 65, "Weak deals 35%% less: %d" % (before - foe.hp))


func test_acts_and_seasons() -> void:
	t.check(t.lib.rules.act_names.size() == t.lib.rules.worlds_per_run, "every world has a name")
	var bosses := t.lib.encounters.values().filter(func(e: EncounterData) -> bool: return e.kind == EncounterData.Kind.BOSS)
	t.check(bosses.filter(func(e: EncounterData) -> bool: return e.min_act <= 3).size() >= 3, "enough bosses for act 3")
	var heroes := [t._hero("ember_knight", Vector2i(3, 5))]
	var act1 := BattleSim.new(t.lib.rules, 50, 50, heroes, t.lib.encounters[&"slimes"], 1, [], 1, 1)
	var act2 := BattleSim.new(t.lib.rules, 50, 50, heroes, t.lib.encounters[&"slimes"], 1, [], 1, 2)
	t.check(act2.units[1].max_hp > act1.units[1].max_hp, "enemies are stronger in act 2: %d vs %d" % [act2.units[1].max_hp, act1.units[1].max_hp])
	t.check(Leaderboard.season_at(Leaderboard.SEASON_EPOCH) == 1, "season 1 starts at the epoch")
	t.check(Leaderboard.season_at(Leaderboard.SEASON_EPOCH + 14 * 86400) == 2, "a season lasts 2 weeks")
	t.check(Leaderboard.season_at(Leaderboard.SEASON_EPOCH + 14 * 86400 - 1) == 1, "season 1 ends just before day 14")


func test_damage_block_thorns() -> void:
	var sim := t._sim([t._hero("ember_knight", Vector2i(3, 5))], "goblins")
	var knight := sim.units[0]
	var goblin := sim.units[1]
	t._clear_defenses(goblin)
	sim.gain_block(goblin)
	sim.deal_damage(knight, goblin, 10)
	t.check(goblin.hp == goblin.max_hp and goblin.block == 0, "one Block stops one hit")
	sim.deal_damage(knight, goblin, 6)
	t.check(goblin.hp == goblin.max_hp - 6, "the next one hurts")
	sim.add_status(knight, BattleUnit.Status.THORNS, 3)
	var before := goblin.hp
	sim.deal_damage(goblin, knight, 5)
	t.check(goblin.hp == before - 3 * BattleUnit.THORNS_POWER, "thorns hurt the attacker")


func test_units_fight_and_move() -> void:
	var sim := t._sim([t._hero("tide_guardian", Vector2i(3, 9))], "goblins")
	var guardian := sim.units[0]
	sim.start()
	for i in 30:
		t.step(sim)
	t.check(guardian.cell.y < 9, "melee hero walks towards enemies")
	var zone_sim := t._sim([t._hero("thorn_archer", Vector2i(3, 9))], "goblins")
	var other := t._sim([t._hero("thorn_archer", Vector2i(3, 5))], "goblins")
	t.check(zone_sim.units[0].attack > other.units[0].attack, "archer in back zone gets the zone bonus")
	var lv2 := t._sim([t._hero("ember_knight", Vector2i(3, 5), 2)], "goblins")
	t.check(lv2.units[0].max_hp > sim.units[0].max_hp, "level 2 hero has more HP")


func test_energy_regen() -> void:
	var sim := t._sim([t._hero("tide_guardian", Vector2i(3, 9))], "golem_pair")
	sim.rules = sim.rules.duplicate()
	sim.rules.energy_regen_turns = 1 # Off in the game: energy comes with a new hand.
	sim.start()
	var regen := 0
	for i in 50:
		for e in t.step(sim):
			if e["type"] == "energy_regen":
				regen += 1
	t.check(regen == 1, "one energy regen in the first 5 seconds (%d)" % regen)


func test_no_heroes_hits_player() -> void:
	var sim := t._sim([], "goblins")
	sim.start()
	for i in 150:
		t.step(sim)
	t.check(sim.commander.hp < 50, "enemies hit the player when there are no heroes")


## Steps until the fight ends or `ticks` pass; returns enemy id -> distance to the player at its first hit.
func _hits_on_player(sim: BattleSim, ticks: int) -> Dictionary:
	var hits: Dictionary = {}
	for i in ticks:
		for event in t.step(sim):
			if event["type"] == "attack" and event["target"] == "player" and not hits.has(event["unit"]):
				hits[event["unit"]] = BattleSim.cells_apart(sim.find_unit(event["unit"]).cell, BattleSim.PLAYER_CELL)
	return hits


## A fight without heroes against `count` copies of one enemy of the slimes fight.
func _lone_player(count: int, attack_range: int, layout: BoardLayout = null) -> BattleSim:
	var encounter := EncounterData.new()
	var slot: Variant = t.lib.encounters[&"slimes"].enemies[0]
	for i in count:
		var copy: Variant = slot.duplicate()
		copy.cell = Vector2i(i, 0)
		encounter.enemies.append(copy)
	var sim := BattleSim.new(t.lib.rules, 5000, 5000, [], encounter, 1, [] as Array[RelicData], 3, 1, null, {}, layout)
	sim.start()
	for enemy in sim.living(BattleSim.Team.ENEMY):
		enemy.attack_range = attack_range
	return sim


func test_enemies_walk_to_player() -> void:
	t.check(not BattleSim.is_on_board(BattleSim.PLAYER_CELL) and not BattleSim.is_player_cell(BattleSim.PLAYER_CELL),
		"the player's cell is off the board")
	for attack_range: int in [1, 4]:
		var one := _lone_player(1, attack_range)
		var hits := _hits_on_player(one, 300)
		t.check(hits.values() == [attack_range], "range %d walks up and hits from there (%s)" % [attack_range, hits])

	var crowd := _lone_player(7, 1)
	t.check(_hits_on_player(crowd, 600).size() == 7, "a crowd of 7 melee enemies all reach damage on the player")

	for layout_id: StringName in BoardLayout.LAYOUTS:
		for attack_range: int in [1, 3]:
			var sim := _lone_player(7, attack_range, BoardLayout.of(layout_id))
			var hits := _hits_on_player(sim, 10 * sim.turn_ticks() - 1) # World End comes a turn later.
			t.check(hits.size() == 7, "%s, range %d: everyone reaches you in 10 turns (%d)" % [layout_id, attack_range, hits.size()])

	var rooted := _lone_player(1, 1)
	rooted.add_status(rooted.living(BattleSim.Team.ENEMY)[0], BattleUnit.Status.STUN, 1000)
	t.check(_hits_on_player(rooted, 100).is_empty() and rooted.commander.hp == 5000, "a stunned far enemy does not hit")


func test_nothing_left_to_do() -> void:
	var curse: Array[CardInstance] = [CardInstance.new(t.card("dread"))]
	var spell: Array[CardInstance] = [CardInstance.new(t.card("dread")), CardInstance.new(t.card("healing_potion"))]
	var sim := t._sim([], "goblins")
	sim.start()
	t.check(sim.nothing_left_to_do([]) and sim.nothing_left_to_do(curse), "no heroes and no castable cards: nothing left to do")
	t.check(not sim.nothing_left_to_do(spell), "a castable card is still something to do")
	var team := t._sim([t._hero("ember_knight", Vector2i(3, 5))], "goblins")
	team.start()
	t.check(not team.nothing_left_to_do([]), "a living hero keeps the fight going")
	var you := CardInstance.new(t.card("dread"))
	you.items.append(CardInstance.new(t.card("fire_attack")))
	var geared := t._solo(you)
	geared.start()
	t.check(not geared.nothing_left_to_do([]), "You with gear keep fighting")

	# Skipping gives exactly the result of watching, also when burning enemies still die.
	for burn: int in [0, 500]:
		var watched := t._sim([], "goblins", 4)
		var skipped := t._sim([], "goblins", 4)
		for each: BattleSim in [watched, skipped]:
			each.start()
			if burn > 0:
				for enemy in each.living(BattleSim.Team.ENEMY):
					each.add_status(enemy, BattleUnit.Status.BURN, burn)
				each.take_events()
		while not watched.finished:
			t.step(watched)
		var events := skipped.skip_to_end()
		for i in watched.units.size():
			t.check(watched.units[i].cell == skipped.units[i].cell, "skipping leaves everyone on the same cell")
		t.check(skipped.finished and skipped.winner == ("player" if burn > 0 else "enemies"), "skipping ends the fight with the right winner")
		t.check(skipped.winner == watched.winner and skipped.tick == watched.tick and skipped.commander.hp == watched.commander.hp,
			"skipping matches watching the fight")
		t.check(events[-1]["type"] == "battle_end", "the end of the fight is the last event")

	var drawing := t._sim([], "goblins")
	drawing.start()
	drawing.request_draw(1)
	drawing.skip_to_end()
	t.check(not drawing.finished, "a drawn card pauses the skipping")


func test_screen_skips_lost_fight() -> void:
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	t.starters(run)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	run.board.clear()
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen.hand.assign([CardInstance.new(t.card("healing_potion"))])
	screen._start_fight()
	screen._process(0.1)
	t.check(screen.phase == screen.Phase.FIGHT, "the fight goes on while a card can be cast")
	screen.hand.clear()
	screen._process(0.1)
	t.check(screen.phase == screen.Phase.FIGHT, "and while You have skills of your own")
	screen.sim.player_skills.clear()
	screen.sim.commander.hp = 1 # Falls long before WISPHALO, whatever the encounter is.
	screen.pile.clear()
	screen.discard.clear()
	screen._process(0.1)
	t.check(screen.phase == screen.Phase.DONE and screen.sim.winner == "enemies", "the fight ends at once when nothing can be done")
	screen.free()


## Strength, starting Block, the same element, Weak / Shock / Stun and the preview of a hit.
func test_twelve_terms() -> void:
	var sim := t._sim([t._hero("mosswarden", Vector2i(3, 5), 2)], "slimes")
	var hero := sim.units[0]
	var start: float = hero.data.block as float
	t.check(hero.block == 0 and is_equal_approx(hero.start_block, start) and start == 1.0, "1 Block at every level: %f" % hero.start_block)
	sim.start()
	t.check(hero.block == int(start + 0.001), "starts the fight with Block: %d" % hero.block)

	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	t._clear_defenses(foe)
	foe.max_hp = 100000
	foe.hp = 100000
	hero.crit_chance = 0
	hero.element = CardData.Element.NEUTRAL
	var hit := func(basic: bool) -> int:
		var hp := foe.hp
		sim._magic = not basic
		sim.deal_damage(hero, foe, 100, basic)
		sim._magic = false
		return hp - foe.hp
	hero.strength = 10
	sim.add_status(hero, BattleUnit.Status.STRENGTH, 15)
	t.check(hit.call(true) == 125 and hit.call(false) == 125, "Strength counts on attacks and spells")
	sim.lose_hp(foe, 10, "Burn", hero)
	t.check(foe.hp == 100000 - 260, "but not on Burn")
	sim.add_status(hero, BattleUnit.Status.WEAK, 2)
	t.check(hit.call(true) == 90, "Weak deals 35% less; Strength is added after it")
	hero.statuses.clear()
	hero.strength = 0
	sim.add_status(foe, BattleUnit.Status.SHOCK, 2)
	t.check(hit.call(true) == 125, "Shock takes 25% more")
	foe.statuses.clear()
	sim.add_status(foe, BattleUnit.Status.STUN, 2)
	t.check(foe.stun_ticks == sim.turn_ticks(), "Stun is counted in half turns")
	sim.cleanse(foe)
	t.check(foe.stun_ticks == 0, "and can be removed")

	var fire: CardData.Element = CardData.Element.FIRE
	hero.element = fire
	foe.element = fire
	foe.block = 30
	hero.strength = 40
	var card_data := CardData.new()
	card_data.kind = CardData.Kind.SPELL
	card_data.element = fire
	var effect := DamageEffect.new()
	effect.amount = 100
	effect.pierce = 50
	card_data.effects.assign([effect])
	sim.commander.strength = 40
	var spell := CardInstance.new(card_data)
	var shown: Dictionary = DamagePreview.card(sim, spell, BattleSim.NO_AIM, foe)
	var hp := foe.hp
	sim.play_spell(spell, foe)
	var struck: BattleUnit = foe if foe.hp < hp else null
	t.check(struck != null and shown.has(foe.id) and shown[foe.id]["lost"] == hp - foe.hp,
		"the preview equals the hit: %s, lost %d" % [shown.get(foe.id, {}), hp - foe.hp])


func test_combat_stats() -> void:
	var sim := t._sim([t._hero("flame_mage", Vector2i(3, 8))], "slimes")
	sim.start()
	var mage := sim.units[0]
	var slime := sim.units[1]
	t._clear_defenses(slime)
	t._clear_defenses(mage)
	mage.element = CardData.Element.FIRE
	mage.crit_chance = 0
	var before := slime.hp
	slime.element = CardData.Element.FIRE
	sim.deal_damage(mage, slime, 10)
	t.check(before - slime.hp == 8, "an element hits its own at 80%%: %d" % (before - slime.hp))
	slime.element = CardData.Element.NEUTRAL
	mage.strength = 30
	before = slime.hp
	sim.deal_damage(mage, slime, 10)
	t.check(before - slime.hp == 40, "30 Strength adds 30 damage on a spell or skill: %d" % (before - slime.hp))
	mage.strength = -200
	before = slime.hp
	sim.deal_damage(mage, slime, 10)
	t.check(before - slime.hp == 1, "negative Strength leaves 1 damage")
	mage.strength = 0
	# Crits on basic attacks only.
	t._clear_defenses(slime)
	mage.crit_chance = 100
	slime.hp = slime.max_hp
	before = slime.hp
	sim.deal_damage(mage, slime, 10, true)
	t.check(before - slime.hp == int(round(10 * t.lib.rules.crit_multiplier)), "a crit deals crit_multiplier damage")


func test_deterministic() -> void:
	var a := t._sim([t._hero("ember_knight", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
	var b := t._sim([t._hero("ember_knight", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
	a.run_to_end()
	b.run_to_end()
	t.check(a.tick == b.tick and a.commander.hp == b.commander.hp, "same seed gives the same fight")


func test_hit_count_passives() -> void:
	t.check(t.card("fire_attack").build_description(1) == "+5 ATTACK per hero level. Basic attacks deal +8 Fire damage per hero level.",
		"fire attack text: " + t.card("fire_attack").build_description(1))
	t.check(t.card("concussion").build_description(2) == "+6 ATTACK per hero level, after every 10 attacks, the next one Stuns for 1 turn",
		"concussion text: " + t.card("concussion").build_description(2))
	var hero := t._hero("ember_knight", Vector2i(3, 5))
	hero["card"].items.append(CardInstance.new(t.card("concussion")))
	var sim := t._sim([hero], "golem_pair")
	var knight := sim.units[0]
	var foe := sim.units[1]
	knight.max_mana = 0
	knight.on_hit_effects.clear()
	knight.crit_chance = 0
	t._clear_defenses(foe)
	foe.hp = 100000
	for i in range(1, 12):
		sim._attack(knight, foe)
		t.check((foe.stun_ticks > 0) == (i == 11), "concussion stuns on attack 11 only (%d)" % i)
	t.check(foe.stun_ticks == 50, "stun lasts a turn")
	foe.max_mana = 100
	foe.mana = 0
	sim.gain_mana(foe, 10)
	t.check(foe.mana == 0, "no mana while stunned")
	var cell := foe.cell
	foe.attack_cooldown = 0
	foe.move_cooldown = 0
	for i in 50:
		sim._act(foe)
	t.check(foe.cell == cell and foe.attack_cooldown == 0 and foe.stun_ticks == 0, "a stunned unit does nothing, then recovers")
	sim.stun(foe, 15)
	t.check(foe.stun_ticks == 0, "no stun right after a stun")
	var boss := t._sim([], "worldeater").units[0]
	t.check(boss.is_boss, "the boss is marked")
	sim.stun(boss, 20)
	t.check(boss.stun_ticks == 10, "bosses take half stun")


func test_every_encounter_ends() -> void:
	for id: StringName in t.lib.encounters:
		var sim := t._sim([t._hero("ember_knight", Vector2i(3, 5)), t._hero("thorn_archer", Vector2i(3, 9))], String(id), 7)
		sim.run_to_end()
		t.check(sim.finished, "%s ends" % id)
