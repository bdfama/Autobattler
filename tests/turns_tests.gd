extends RefCounted
## Fights in turns: planning, End turn, charge per turn, hits per turn, a hand per turn.

var t ## The test run: check(), lib.


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Turns")
	_test_planning_stands_still()
	_test_hits_per_turn()
	_test_attack_speed()
	_test_attack_texts()
	_test_charge()
	_test_cards_never_expire()
	_test_saved_charge()
	_test_hand_and_slot()
	_test_replay()
	_test_world_end()
	_test_world_end_draw_and_block()
	_test_world_end_always_ends()
	_test_doomsday_clock()
	_test_wisphalo_bosses()
	_test_halo_shard()
	_test_falling_halo()
	_test_wisps_blessing()


## A fight nobody can end: no damage gets through on either side until World End.
func _endless(encounter_id: String = "slimes", relics: Array[RelicData] = []) -> BattleSim:
	var heroes: Array = t._class_heroes()
	var sim: BattleSim = t._sim([{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(2, 5)}], encounter_id, 3, relics)
	sim.start()
	for unit in sim.units:
		unit.max_hp = 100000000
		unit.hp = 100000000
		if unit.team == BattleSim.Team.ENEMY:
			unit.attack = 0
	sim.commander.max_hp = 100000
	sim.commander.hp = 100000
	return sim


## Runs one turn without any enemy hurting You: they are taken out of the fight's way.
func _quiet_turn(sim: BattleSim) -> Array[Dictionary]:
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.stun_ticks = 1000
	return sim.run_turn()


func _test_world_end() -> void:
	var sim := _endless()
	var start: int = sim.rules.world_end_turn
	t.check(start == 10 and sim.world_end_start() == start and sim.world_end_percent(start - 1) == 0
		and [sim.world_end_percent(start), sim.world_end_percent(start + 1), sim.world_end_percent(start + 2),
			sim.world_end_percent(start + 3), sim.world_end_percent(start + 9)] == [25, 50, 75, 100, 100],
		"World End takes 25, 50, 75 and 100 percent from turn 10")
	t.check(sim.turns_until_world_end() == start - 1, "turns until World End")
	# Full bars before every step, so it can be survived and measured.
	for turn in range(1, start + 3):
		for unit in sim._all_living():
			unit.hp = unit.max_hp
		var events := _quiet_turn(sim)
		var percent := sim.world_end_percent(turn)
		t.check(_takes(sim, events, sim._all_living(), percent)
			and _of(events, "world_end").size() == int(percent > 0), "turn %d: everyone loses %d%%" % [turn, percent])
	t.check(not sim.finished, "75% of a full bar is survived")


## World End took `percent` of max HP from each of `units` (0 = nothing).
func _takes(sim: BattleSim, events: Array[Dictionary], units: Array[BattleUnit], percent: int) -> bool:
	var taken := {}
	for event in _of(events, "lose_hp"):
		if event["cause"] == "WISPHALO":
			taken[event["target"]] = event["amount"]
	return units.all(func(u: BattleUnit) -> bool: return taken.get(u.id, 0) == roundi(u.max_hp * percent / 100.0))


func _test_world_end_draw_and_block() -> void:
	var sim := _endless()
	sim.turn = sim.rules.world_end_turn
	sim.commander.block = sim.commander.max_hp * 10
	sim.commander.hp = sim.commander.max_hp
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.hp = unit.max_hp
		unit.block = unit.max_hp
		sim.add_status(unit, BattleUnit.Status.THORNS, 1000)
	var events := _quiet_turn(sim)
	t.check(sim.commander.max_hp - sim.commander.hp == roundi(sim.commander.max_hp * 0.25)
		and _takes(sim, events, sim.living(BattleSim.Team.ENEMY), 25)
		and sim.commander.block > 0, "World End ignores Block and sets off no thorns")
	for boss in [false, true]:
		var draw := _endless()
		if boss:
			draw._encounter_kind = EncounterData.Kind.BOSS
		draw.turn = draw.rules.world_end_turn
		draw.commander.hp = 1
		for unit in draw.living(BattleSim.Team.ENEMY):
			unit.hp = 1
		_quiet_turn(draw)
		t.check(draw.finished and draw.winner == "player" and draw.commander.hp == 1 and not draw.lost_to_world_end,
			"all enemies fall with You: You win at 1 HP (boss %s)" % boss)
	var lost := _endless()
	lost.turn = lost.rules.world_end_turn
	lost.commander.hp = 1
	_quiet_turn(lost)
	t.check(lost.finished and lost.winner == "enemies" and lost.lost_to_world_end, "You fall and enemies stand: lost")


## Saves and undying do not survive the last step, so no fight goes past turn 13.
func _test_world_end_always_ends() -> void:
	var saves: Array[RelicData] = []
	for relic: RelicData in t.lib.relics.values():
		if relic.effects.any(func(e: RelicEffect) -> bool: return e != null and e.cheat_death_percent() > 0):
			saves.append(relic)
	for skip in [false, true]:
		var sim := _endless("slimes", saves)
		for unit in sim.units:
			sim.add_mod(unit, "test", {"undying": 1.0}, 100000.0)
		for _i in 100:
			if sim.finished:
				break
			sim.commander.hp = sim.commander.max_hp
			if skip:
				sim.skip_to_end()
			else:
				_quiet_turn(sim)
		var last: int = sim.rules.world_end_turn + sim.rules.world_end_steps.size() - 1
		t.check(sim.finished and sim.winner == "player" and sim.turn <= last and sim.living(BattleSim.Team.PLAYER).is_empty(),
			"everything dies at turn %d at the latest (skip %s, turn %d)" % [last, skip, sim.turn])
	var won := _endless()
	won.turn = won.rules.world_end_turn + 3
	won.end_turn()
	won.step()
	for unit in won.living(BattleSim.Team.ENEMY):
		won.lose_hp(unit, unit.hp * 10, "Poison")
	won.step()
	t.check(won.finished and won.winner == "player", "a win before the last step counts")


func _test_doomsday_clock() -> void:
	var relics: Array[RelicData] = [t.lib.relics[&"doomsday_clock"]]
	var sim := _endless("slimes", relics)
	var start: int = sim.rules.world_end_turn - 3
	t.check(relics[0].rarity == CardData.Rarity.LEGENDARY and sim.world_end_start() == start
		and sim.world_end_spares(start) and sim.world_end_spares(start + 1) and not sim.world_end_spares(start + 2),
		"the Doomsday Clock starts World End 3 turns earlier and spares you twice")
	var yours: Array[BattleUnit] = sim.living(BattleSim.Team.PLAYER)
	yours.append(sim.commander)
	for turn in range(1, start + 3):
		for unit in sim._all_living():
			unit.hp = unit.max_hp
		var events := _quiet_turn(sim)
		var percent := sim.world_end_percent(turn)
		var mine := 0 if sim.world_end_spares(turn) else percent
		t.check(_takes(sim, events, yours, mine) and _takes(sim, events, sim.living(BattleSim.Team.ENEMY), percent),
			"with the Clock, turn %d: enemies lose %d%%, your side %d%%" % [turn, percent, mine])
	sim.commander.hp = sim.commander.max_hp
	_quiet_turn(sim)
	t.check(sim.finished and sim.turn <= start + 3, "with the Clock a fight ends by turn 10")


func _relics(ids: Array) -> Array[RelicData]:
	var out: Array[RelicData] = []
	for id: StringName in ids:
		out.append(t.lib.relics[id])
	return out


func _test_wisphalo_bosses() -> void:
	var sim := _endless()
	var boss: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	boss.is_boss = true
	for i in sim.rules.world_end_steps.size():
		sim.turn = sim.world_end_start() + i
		for unit in sim.units:
			unit.hp = unit.max_hp
		sim.commander.hp = sim.commander.max_hp
		var half := roundi(boss.max_hp * sim.world_end_percent(sim.turn) / 200.0)
		var events := _quiet_turn(sim)
		t.check(_of(events, "lose_hp").any(func(e: Dictionary) -> bool:
			return e["cause"] == "WISPHALO" and e["target"] == boss.id and e["amount"] == half), "a boss takes half of step %d" % i)


func _test_halo_shard() -> void:
	var sim := _endless("slimes", _relics([&"halo_shard"]))
	t.check(sim.world_end_start() == sim.rules.world_end_turn - 2, "the Halo Shard: 2 turns earlier")
	var both := _endless("slimes", _relics([&"halo_shard", &"doomsday_clock"]))
	t.check(both.world_end_start() == both.rules.world_end_turn - 5, "early relics add up")


## Plays a Detonate card through the hand, as a player would.
func _detonate(sim: BattleSim) -> bool:
	for card: CardData in t.lib.cards.values():
		if card.combo_type == CardData.ComboType.DETONATE:
			for unit in sim.living(BattleSim.Team.ENEMY):
				if sim.play_spell(CardInstance.new(card), unit):
					return true
	return false


func _test_falling_halo() -> void:
	var sim := _endless("slimes", _relics([&"falling_halo"]))
	var base: int = sim.rules.world_end_turn
	t.check(sim.world_end_start() == base and _detonate(sim) and sim.world_end_start() == base - 1,
		"Falling Halo: a Detonate brings it 1 turn closer")
	sim.turn = sim.world_end_start()
	_detonate(sim)
	t.check(sim.world_end_start() == sim.turn, "never earlier than the end of this turn")
	sim.turn += 1
	var from := sim.world_end_start()
	_detonate(sim)
	t.check(sim.world_end_start() == from, "no effect once it has struck")


func _test_wisps_blessing() -> void:
	var sim := _endless("slimes", _relics([&"wisps_blessing"]))
	sim.turn = sim.world_end_start()
	sim.commander.hp = sim.commander.max_hp / 2
	var yours := sim.commander.hp
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	var events := _quiet_turn(sim)
	t.check(_of(events, "world_end")[0]["blessed"] and sim.commander.hp == yours + roundi(sim.commander.max_hp * 0.25)
		and _takes(sim, events, [foe] as Array[BattleUnit], 25), "Wisp's Blessing: your side heals, enemies are hit")
	yours = sim.commander.hp
	events = _quiet_turn(sim)
	t.check(not _of(events, "world_end")[0]["blessed"] and sim.commander.hp < yours, "only the first hit")


func _sim(seed_value: int = 3, level: int = 2) -> BattleSim:
	var heroes: Array = t._class_heroes()
	var sim: BattleSim = t._sim([{"card": CardInstance.new(heroes[0], level), "cell": Vector2i(2, 5)},
		{"card": CardInstance.new(heroes[1], level), "cell": Vector2i(4, 5)}], "slimes", seed_value)
	for unit in sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
	return sim


func _of(events: Array[Dictionary], type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _state(sim: BattleSim) -> String:
	var rows: PackedStringArray = []
	for unit in sim.units:
		rows.append("%s %d %d %d %s" % [unit.id, unit.hp, unit.mana, unit.next_skill, unit.cell])
	return "%d %d %s\n%s" % [sim.tick, sim.turn, sim.winner, "\n".join(rows)]


func _test_planning_stands_still() -> void:
	var sim := _sim()
	var events := sim.start()
	t.check(sim.turn == 1 and sim.planning and _of(events, "turn_start")[0]["turn"] == 1, "a fight starts planning turn 1")
	var before := _state(sim)
	for i in 100:
		sim.step()
	t.check(_state(sim) == before and sim.tick == 0, "nothing moves while planning")
	t.check(sim.end_turn() and not sim.end_turn() and not sim.planning, "End turn once")
	events = []
	for i in 49:
		events.append_array(sim.step())
	t.check(sim.tick == 49 and not sim.planning and _of(events, "turn_end").is_empty(), "49 ticks in, still running")
	var card := CardInstance.new(t.lib.cards[&"ember_knight"])
	t.check(not sim.play_spell(card) and not sim.play_player_skill(0), "no commands while it runs")
	events = sim.step()
	t.check(sim.tick == 50 and sim.planning and sim.turn == 2 and _of(events, "turn_end")[0]["turn"] == 1
		and _of(events, "turn_start")[0]["turn"] == 2, "exactly 50 ticks, then planning turn 2")
	sim.run_turn()
	t.check(sim.tick == 100 and sim.turn == 3, "run_turn runs one turn")


func _test_hits_per_turn() -> void:
	var data := UnitData.new()
	var tempo := UnitData.attack_tempo
	UnitData.attack_tempo = 1.0
	data.attack_interval = 1.6
	t.check(data.hits_per_turn() == 3 and UnitData.hits_in_turn(9.0) == 1 and UnitData.hits_in_turn(1.0) == 5, "whole hits, at least one")
	UnitData.attack_tempo = tempo
	var sim := _sim()
	sim.start()
	var hero := sim.units[0]
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	var hits := UnitData.hits_in_turn(hero.data.attack_interval, sim.rules.turn_seconds, sim.rules.attack_tempo)
	t.check(is_equal_approx(hero.hits_per_turn(), hits), "a unit hits %d times a turn" % hits)
	# Next to each other and nobody else moving.
	for unit in sim.units:
		if unit != hero:
			unit.stun_ticks = 100000
	sim.place_unit(foe, hero.cell + Vector2i(0, -1))
	hero.target = foe
	for turn in 3:
		var made := hero.attacks_made
		sim.run_turn()
		t.check(hero.attacks_made - made == hits, "%d hits in turn %d, not %d" % [hits, turn + 1, hero.attacks_made - made])
	hero.attack_ticks /= 1.0 + 0.5 / hits
	var made := hero.attacks_made
	sim.run_turn()
	sim.run_turn()
	t.check(hero.attacks_made - made == hits * 2 + 1, "half a hit a turn adds up to one every two turns")


func _test_attack_speed() -> void:
	var sim := _sim()
	sim.start()
	var hero := sim.units[0]
	var base := hero.hits_per_turn()
	hero.bonus_hits = 1.0
	hero.bonus["speed"] = 0.5
	sim.add_mod(hero, "a", {"speed": 0.25}, 0.0)
	t.check(is_equal_approx(hero.hits_per_turn(), base + 1.75), "base, gear, relic and spell add up")
	t.check(is_equal_approx(hero.attack_interval_ticks(), sim.turn_ticks() / (base + 1.75)), "the interval follows")
	sim.add_mod(hero, "slow", {"speed": -0.5}, 0.0)
	t.check(is_equal_approx(hero.hits_per_turn(), base + 1.25), "a slow takes half an attack")
	sim.add_mod(hero, "b", {"speed": -50.0}, 0.0)
	t.check(hero.hits_per_turn() == BattleUnit.MIN_HITS, "never below one hit in two turns")
	sim.add_mod(hero, "b", {"speed": 50.0}, 0.0)
	t.check(hero.hits_per_turn() == BattleUnit.MAX_HITS, "never above ten")
	var mod := StatModEffect.new()
	mod.stats = {"speed": -0.5}
	mod.growth = -0.3
	t.check(mod.get_stats(3)["speed"] == -0.5, "a grown amount never reaches 0")


func _test_attack_texts() -> void:
	var wanted := {1.0: "+1 APT", 2.0: "+2 APT", 0.5: "+0.5 APT", 1.5: "+1.5 APT", 0.25: "+0.25 APT", -0.5: "-0.5 APT", -2.0: "-2 APT"}
	for amount: float in wanted:
		t.check(GameRules.attacks_text(amount) == wanted[amount], "%s reads %s" % [amount, GameRules.attacks_text(amount)])
	var texts: PackedStringArray = []
	for card: CardData in t.lib.cards.values():
		texts.append(card.build_description(2))
	for card: CardData in t.lib.player_skills.values():
		texts.append(card.build_description(1))
	for perk: PerkData in t.lib.perks.values():
		texts.append(perk.build_description())
	var folders: Array[String] = ["res://data"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".tres"):
				continue
			var found := load(folder.path_join(file))
			if found is BuffTileData:
				texts.append(found.describe())
			elif found is BondData:
				texts.append(found.describe(10.0))
			elif found is RelicData:
				for effect in found.effects:
					if effect is RuleRelicEffect:
						texts.append(effect.describe())
	var percent := RegEx.create_from_string("%[^.]*attack speed|attack speed[^.]*%|% (faster|slower)|\\{-?[a-z_]*(speed|attacks)\\}")
	# Skills may be faster or slower in percent, attacks not.
	var skill_speed := RegEx.create_from_string("(?:[Ss]kills|SKILLs) (that )?are (ready )?[^ ]+% (faster|slower)|[^ ]+% (faster|slower) skills|fill [^ ]+% faster")
	var charge := RegEx.create_from_string("% ([a-z]+ )*charge\\b|[Ww]hen (charged|ready)")
	for text in texts:
		t.check(percent.search(skill_speed.sub(text, "", true)) == null, "no attack speed in percent: " + text)
		t.check(charge.search(text) == null, "skill progress reads in turns, not charge: " + text)
	var rally := ManaEffect.new()
	rally.target = Effect.Target.ALL_ALLIES
	rally.amount = 25
	t.check(rally.describe(0) == "All heroes are half a turn closer to their next skill", "charge in turns")


func _test_charge() -> void:
	t.check(HeroSkill.charge_turns(0) == 1 and HeroSkill.charge_turns(6) == 2 and HeroSkill.charge_turns(10) == 2,
		"Detonates and heavy skills take two turns")
	var sim := _sim()
	sim.hold_skills = true
	sim.start()
	var one := sim.units[0]
	var two := sim.units[1]
	one.hero_skills[0]["index"] = 0
	two.hero_skills[0]["index"] = 6
	for unit in [one, two]:
		sim.set_bar(unit)
		unit.mana = 30
	t.check(one.max_mana == 100 and two.max_mana == 200 and sim.ready_skills().is_empty(), "bars of one and two turns")
	sim.run_turn()
	t.check(sim.is_holding(one) and not sim.is_holding(two), "one turn: ready in turn 2")
	t.check(t.cast_skill(sim, one) and one.next_skill == 1 and one.max_mana == sim.charge_turns(one) * 100, "the bar follows the next skill")
	sim.run_turn()
	t.check(sim.is_holding(two), "two turns: ready in turn 3")
	var fresh := _sim()
	fresh.start()
	t.check(fresh.units.all(func(u: BattleUnit) -> bool: return u.max_mana <= 0 or u.mana < u.max_mana), "no skill is ready in turn 1")
	var stunned := _sim()
	stunned.hold_skills = true
	stunned.start()
	stunned.units[0].stun_ticks = 1000
	stunned.units[1].stun_ticks = 1000
	var had := [stunned.units[0].mana, stunned.units[1].mana]
	stunned.run_turn()
	t.check(stunned.units[0].mana == had[0] and stunned.units[1].mana == had[1], "stunned at the turn end: no charge")
	# Without cards the skill casts once the turn runs, not while planning.
	var auto := _sim()
	auto.start()
	auto.run_turn()
	var hero := auto.units[0]
	hero.mana = hero.max_mana
	for i in 20:
		auto.step()
	t.check(hero.next_skill == 0, "nothing casts while planning")
	auto.end_turn()
	auto.step()
	t.check(hero.next_skill == 1 and hero.mana < hero.max_mana, "it casts as the turn starts")


func _test_cards_never_expire() -> void:
	var sim := _sim()
	sim.hold_skills = true
	sim.start()
	sim.run_turn()
	sim.run_turn()
	var waiting := sim.ready_skills()
	t.check(not waiting.is_empty(), "cards after two turns")
	var hero: BattleUnit = waiting[0]["unit"]
	for i in 6:
		sim.run_turn()
	t.check(sim.is_holding(hero) and hero.next_skill == 0 and hero.mana == hero.max_mana, "a ready card waits for ever")
	t.check(sim.ready_skills()[0]["waited"] >= 6, "and counts its turns")


## Charge from a card (Rally) counts the same before and after playing the ready skill.
func _test_saved_charge() -> void:
	var results: Array = []
	for rally_first: bool in [true, false]:
		for slotted: bool in [false, true]:
			var sim := _sim()
			sim.hold_skills = true
			sim.use_recipes([t.lib.recipes.values()[0]] as Array[RecipeData], {})
			sim.start()
			var hero := sim.units[0]
			hero.mana = 0
			hero.charge_carry = 0
			var extra := 0
			sim.gain_mana(hero, hero.max_mana)
			for i in 2:
				if rally_first:
					sim.add_mana(hero, 100)
				t.check(sim.recipes.slot_skill(hero) if slotted else t.cast_skill(sim, hero), "the ready skill is used")
				if not rally_first:
					sim.add_mana(hero, 100)
				while sim.is_holding(hero) and extra < 5:
					extra += 1
					t.cast_skill(sim, hero)
				sim.gain_mana(hero, hero.max_mana - hero.mana)
			results.append([extra, hero.mana, hero.max_mana, hero.next_skill])
	t.check(results[0] == results[2] and results[1] == results[3] and results[0][0] >= 1, "the order of Rally and a ready skill does not matter: %s" % [results])


func _test_hand_and_slot() -> void:
	var sim := _sim()
	var recipe := RecipeData.new()
	recipe.id = &"test"
	recipe.order.assign([CardData.Element.FIRE, CardData.Element.FIRE, CardData.Element.DARK, CardData.Element.DARK])
	sim.use_recipes([recipe] as Array[RecipeData], {})
	sim.start()
	var cards: Array[CardInstance] = []
	for i in 12:
		cards.append(CardInstance.new(t.lib.cards[&"fireball"]))
	var deck := FightDeck.new(sim.rules, cards, 5, 3, sim.rng)
	t.check(not deck.is_spent() and sim.recipes.slot_card(deck.hand[0]), "the slot takes a card while energy is left")
	deck.take(deck.hand[0])
	t.check(deck.energy == 3 and deck.hand.size() == 4, "for free")
	sim.end_turn()
	t.check(not sim.recipes.slot_card(deck.hand[0]), "not while the turn runs")
	while not sim.planning:
		sim.step()
	t.check(sim.recipes.slot.size() == 1, "and it stays in the slot")
	deck.end_turn()
	deck.new_hand()
	t.check(deck.hand.size() == 8 and deck.energy == 3, "the hand stays and 5 more are drawn, up to the maximum")


func _test_replay() -> void:
	var first := _sim(11)
	var card := CardInstance.new(t.lib.cards[&"fireball"])
	first.hold_skills = true
	first.start()
	for turn in 6:
		BattleBot.play_skills(first)
		if turn % 2 == 0:
			first.play_spell(card)
		first.run_turn()
	var again := _sim(11)
	again.hold_skills = true
	again.start()
	for command in first.command_log:
		t.check(command["turn"] == again.turn, "a command carries its turn")
		if command.has("end_turn"):
			again.run_turn()
		elif command.has("card"):
			again.play_spell(card, null, command["aim"])
		elif command.has("skill"):
			again.play_skill(again.find_unit(command["skill"]), BattleSim.NO_AIM if command["auto"] else command["aim"])
	t.check(_state(again) == _state(first), "same seed and commands, same fight")
	t.check(again.command_log == first.command_log, "with the same log")
