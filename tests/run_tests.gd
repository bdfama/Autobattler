extends SceneTree
## Headless tests. Run from the project folder:
##   godot --headless --path . -s tests/run_tests.gd
## Exit code 0 = all passed. Also prints a balance report.
## Four times faster, the same tests: bash tests/run_parallel.sh
## (PART=1/4 runs every fourth test; ONLY=fusion runs the tests with that in their line below.)

var _failures: int = 0
var _checks: int = 0
var _since: int = 0
var _index: int = 0 ## Tests looked at so far, see _mine().
var lib := ContentLibrary.new()


## One tick of the fight for rule tests: runs it and leaves the player free to command in between,
## so these tests don't have to care about turns (the "turns" group does).
func step(sim: BattleSim) -> Array[Dictionary]:
	sim.planning = false
	var events := sim.step()
	sim.planning = true
	return events


## play_skill and the cast at once, without a tick passing: for rule tests of the skill itself
## (the queue for the running turn has its own tests).
func cast_skill(sim: BattleSim, unit: BattleUnit, aim: Vector2 = BattleSim.NO_AIM, focus: BattleUnit = null) -> bool:
	if not sim.play_skill(unit, aim, focus):
		return false
	sim._queue_ready = 0
	sim._release_queued()
	return true


func _initialize() -> void:
	lib.load_all()
	# Simple old heroes with fixed numbers, only for the rule tests.
	for file in DirAccess.get_files_at("res://tests/fixtures/cards"):
		var fixture := load("res://tests/fixtures/cards/" + file) as CardData
		lib.cards[fixture.id] = fixture
	# Every part starts with a run, so no test leans on an earlier one for it.
	await process_frame # The autoloads are ready from here.
	root.get_node("CardDB").rules.start_relic_enabled = false # Its tests (run_build) turn it on.
	root.get_node("RunState").start_run(lib.classes[&"warrior"], 1)
	if _mine(): _test_content_loads()
	if _mine(): _test_default_deck()
	if _mine(): _test_classes()
	if _mine(): _test_perks()
	if _mine(): _test_curses()
	if _mine(): _test_mana_and_abilities()
	if _mine(): _test_acts_and_seasons()
	if _mine(): _test_wounds_and_nasty_enemies()
	if _mine(): _with_hero_pairs(_test_skills_and_combos)
	if _mine(): _test_bench_and_bag()
	if _mine(): _test_spell_upgrades_and_passives()
	if _mine(): _test_deck_comes_back()
	if _mine(): _test_descriptions()
	if _mine(): _test_notes()
	if _mine(): _test_damage_block_thorns()
	if _mine(): _test_units_fight_and_move()
	if _mine(): _test_no_heroes_hits_player()
	if _mine(): _test_enemies_walk_to_player()
	if _mine(): _test_nothing_left_to_do()
	if _mine(): await _test_screen_skips_lost_fight()
	if _mine(): _test_energy_regen()
	if _mine(): _without_mult_gain(_test_spells_and_relics)
	if _mine(): _test_combat_stats()
	if _mine(): _test_twelve_terms()
	if _mine(): _test_deterministic()
	if _mine(): _test_fight_stats()
	if _mine(): _test_source_stats()
	if _mine(): _test_victory_judging()
	if _mine(): await _test_victory_screen()
	if _mine(): _test_board_geometry()
	if _mine(): _test_aim_geometry()
	if _mine(): _test_damage_bar()
	if _mine(): _test_unit_sprite()
	if _mine(): _test_unit_looks()
	if _mine(): _test_enemy_art()
	if _mine(): _test_boss_size()
	if _mine(): _test_ui_style()
	if _mine(): _test_rules_text()
	if _mine(): _test_hit_count_passives()
	if _mine(): _test_you_and_gem_lock()
	if _mine(): _test_origins_and_merging()
	if _mine(): _test_merge_takes_board_spot()
	if _mine(): await _with_templates(func() -> void: _test_merge_part_pick())
	if _mine(): _with_hero_pairs(_test_skill_fusing)
	if _mine(): _test_campfire_rotation()
	if _mine(): _test_every_encounter_ends()
	if _mine(): _test_board_layouts()
	if _mine(): _test_floor_spots()
	if _mine(): _test_boss_tiles()
	if _mine(): await _with_templates(func() -> void: _test_buff_tile_rules())
	if _mine(): _test_element_wheel()
	if _mine(): _test_element_of_merged_heroes()
	if _mine(): _test_neutral_hero_relics()
	if _mine(): _without_mult_gain(_test_reactions)
	if _mine(): _test_combo_types()
	if _mine(): _test_player_skills()
	if _mine(): _test_come_at_me_skills()
	if _mine(): _test_bridge_card_mult()
	if _mine(): await _with_templates(func() -> void: await _test_player_skill_bar())
	if _mine(): _test_mult_damage()
	if _mine(): _test_mult_gain()
	if _mine(): await _with_templates(func() -> void: _test_skill_cards())
	if _mine(): _test_you_fights()
	if _mine(): await _with_templates(func() -> void: _with_hero_pairs(_test_hybrids_and_fused_skills))
	if _mine(): _test_prepared_cards()
	if _mine(): _test_you_relics()
	if _mine(): _test_rule_relics()
	if _mine(): _test_relic_balance_rules()
	if _mine(): _test_trigger_relics()
	if _mine(): _test_unlimited_relics()
	if _mine(): _test_relic_growth()
	if _mine(): _test_relic_offers()
	if _mine(): _test_spell_offers()
	if _mine(): _test_shop_services()
	if _mine(): _test_run_charms()
	if _mine(): await _test_relic_screen()
	if _mine(): await _test_run_header()
	if _mine(): await _with_templates(func() -> void: _with_hero_pairs(_test_merge_popup))
	if _mine(): await _with_templates(func() -> void: await _test_merge_choice())
	if _mine(): _test_fusion_fx()
	if _mine(): await _with_hero_pairs(_test_merge_morph)
	if _mine(): _test_effect_icons()
	if _mine(): _test_term_list()
	if _mine(): _test_rarity_marks()
	if _mine(): _with_hero_pairs(_without_mult_gain.bind(_test_reaction_numbers))
	if _mine(): await _test_placement_spots()
	if _mine(): await _test_missing_cells_on_screen()
	if _mine(): await _test_battle_steps()
	if _mine(): await _with_templates(func() -> void: await _test_placement_under_details())
	if _mine(): await _test_battle_speed()
	if _mine(): await _test_hero_row()
	if _mine(): await _with_templates(func() -> void: _test_skill_popups())
	if _mine(): await _test_health_at_places()
	if _mine(): await _with_templates(func() -> void: _test_class_heroes())
	if _mine(): await _with_templates(func() -> void: _test_aimed_skills())
	if _mine(): _test_light_root_shock()
	if _mine(): _test_aimed_spells()
	if _mine(): _without_mult_gain(_test_spell_effects)
	if _mine(): await _test_spell_screens()
	if _mine(): await _test_map_screen()
	if _mine(): await _test_team_screen()
	if _mine(): await _test_player_selection()
	if _mine(): _test_loose_icons()
	if _mine(): await _test_place_screens()
	if _mine(): await _test_shop_reroll_and_pack()
	if _mine(): await _test_offer_popup_texts()
	if _mine(): await _test_victory_interest()
	if _mine(): await _test_music()
	if _mine(): preload("res://tests/hero_kit_tests.gd").new(self).run() # kits
	if _mine(): await _with_templates(func() -> void: preload("res://tests/steer_tests.gd").new(self).run()) # steer
	if _mine(): load("res://tests/gear_relic_tests.gd").new(self).run() # gear and element relics
	if _mine(): load("res://tests/flat_number_tests.gd").new(self).run() # flatnumbers
	if _mine(): load("res://tests/legendary_item_tests.gd").new(self).run() # legendary items
	if _mine(): load("res://tests/start_relic_tests.gd").new(self).run() # start relics
	if _mine(): load("res://tests/david_tests.gd").new(self).run() # david: prices, fast win gold, one hero, ready decks
	if _mine(): await _with_templates(func() -> void: preload("res://tests/fusion_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: preload("res://tests/reach_tests.gd").new(self).run())
	if _mine(): preload("res://tests/warrior_card_tests.gd").new(self).run()
	if _mine(): preload("res://tests/build_card_tests.gd").new(self).run()
	if _mine(): await _with_templates(func() -> void: await preload("res://tests/pick_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: preload("res://tests/mage_battle_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: await preload("res://tests/fight_screen_tests.gd").new(self).run())
	if _mine(): await load("res://tests/prep_screen_tests.gd").new(self).run() # prep: equip screen and hero row
	if _mine(): await load("res://tests/bench_ui_tests.gd").new(self).run() # bench ui
	if _mine(): await _with_templates(func() -> void: await load("res://tests/field_notes_tests.gd").new(self).run()) # field notes
	if _mine(): await load("res://tests/plate_merge_tests.gd").new(self).run() # plate and merge
	if _mine(): preload("res://tests/card_look_tests.gd").new(self).run()
	if _mine(): await load("res://tests/player_setup_tests.gd").new(self).run()
	if _mine(): await load("res://tests/deck_code_tests.gd").new(self).run()
	if _mine(): await _with_templates(func() -> void: load("res://tests/granted_card_tests.gd").new(self).run())
	if _mine(): preload("res://tests/fight_deck_tests.gd").new(self).run()
	if _mine(): await _with_templates(func() -> void: preload("res://tests/turns_tests.gd").new(self).run()) # turns
	if _mine(): await _with_templates(func() -> void: preload("res://tests/formula_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: preload("res://tests/lasting_tests.gd").new(self).run()) # lasting
	if _mine(): preload("res://tests/block_turns_tests.gd").new(self).run() # block_turns
	if _mine(): await preload("res://tests/enemy_plan_tests.gd").new(self).run() # enemy_plans
	if _mine(): await _with_templates(func() -> void: preload("res://tests/ban_trick_battle_tests.gd").new(self).run()) # ban battle, trick, hunters
	if _mine(): await _with_templates(func() -> void: preload("res://tests/ultimate_tests.gd").new(self).run()) # ultimate: meter, ultimates, signatures
	if _mine(): await _with_templates(func() -> void: await preload("res://tests/ultimate_ui_tests.gd").new(self).run()) # ultimate_ui: meter, show, choices, setup, popup
	if _mine(): preload("res://tests/bond_run_tests.gd").new(self).run()
	if _mine(): preload("res://tests/mage_run_tests.gd").new(self).run()
	if _mine(): preload("res://tests/run_structure_tests.gd").new(self).run()
	if _mine(): preload("res://tests/ban_run_tests.gd").new(self).run() # bans and tricks
	if _mine(): preload("res://tests/run_choice_tests.gd").new(self).run() # choices ahead, fallen heroes
	if _mine(): preload("res://tests/shop_tests.gd").new(self).run() # shop after every fight
	if _mine(): preload("res://tests/item_rule_tests.gd").new(self).run() # item_rule: items once, one Legendary
	if _mine(): preload("res://tests/run_build_tests.gd").new(self).run() # run build: start relic, prices, boss epics, shop fit
	if _mine(): await load("res://tests/shop_ui_tests.gd").new(self).run() # shop screen and lock
	if _mine(): await load("res://tests/choice_screen_tests.gd").new(self).run() # choice screens
	if _mine(): await preload("res://tests/mage_ui_tests.gd").new(self).run()
	if _mine(): await load("res://tests/run_structure_ui_tests.gd").new(self).run()
	if _mine(): await load("res://tests/world_screen_tests.gd").new(self).run() # world screen, heal
	if _mine(): await load("res://tests/short_run_ui_tests.gd").new(self).run() # short_run_ui: start relic, fits, fast win, ready decks, hero swap, pace
	if _mine(): await load("res://tests/ban_ui_tests.gd").new(self).run() # ban_ui: bans and tricks on map and shop
	if _mine(): await load("res://tests/ban_fight_ui_tests.gd").new(self).run() # ban_fight_ui: bans and tricks in the battle
	if _mine(): preload("res://tests/final_boss_tests.gd").new(self).run()
	if _mine(): preload("res://tests/boss_rule_tests.gd").new(self).run()
	if _mine(): preload("res://tests/boss_skill_tests.gd").new(self).run()
	if _mine(): await _with_templates(func() -> void: preload("res://tests/bond_tests.gd").new(self).run())
	if _mine(): preload("res://tests/content_json_tests.gd").new(self).run()
	if _mine(): preload("res://tests/fx_list_tests.gd").new(self).run()
	if _mine(): preload("res://tests/charm_sequence_tests.gd").new(self).run()
	if _mine(): preload("res://tests/charm_tests.gd").new(self).run()
	if _mine(): preload("res://tests/recipe_run_tests.gd").new(self).run()
	if _mine(): preload("res://tests/recipe_tests.gd").new(self).run()
	if _mine(): preload("res://tests/terms_tests.gd").new(self).run() # terms
	if _mine(): preload("res://tests/gold_tests.gd").new(self).run() # gold
	if _mine(): preload("res://tests/unlock_facts_tests.gd").new(self).run() # unlockfacts
	if _mine(): await preload("res://tests/bond_ui_tests.gd").new(self).run()
	if _mine(): preload("res://tests/boss_sprite_tests.gd").new(self).run()
	if _mine(): await preload("res://tests/boss_fx_tests.gd").new(self).run() # boss fx
	if _mine(): await load("res://tests/run_end_tests.gd").new(self).run()
	if _mine(): preload("res://tests/run_log_tests.gd").new(self).run()
	if _mine(): preload("res://tests/chest_tests.gd").new(self).run() # chest
	if _mine(): preload("res://tests/card_find_tests.gd").new(self).run() # card find
	if _mine(): preload("res://tests/unlock_tests.gd").new(self).run() # unlock: rules, finds, old saves
	if _mine(): preload("res://tests/deed_tests.gd").new(self).run() # unlock: deed cards
	if _mine(): await load("res://tests/chest_ui_tests.gd").new(self).run() # chest screen
	if _mine(): await load("res://tests/card_find_ui_tests.gd").new(self).run() # card find screen
	if _mine(): await load("res://tests/pause_menu_tests.gd").new(self).run() # pause
	if _mine(): preload("res://tests/guide_size_tests.gd").new().run(self) # guides
	if _mine(): await _test_mult_view()
	if _mine(): await _with_templates(func() -> void: await _test_skill_aiming())
	if _mine(): await _test_charm_ui()
	if _mine(): await preload("res://tests/charm_ui_tests.gd").new(self).run()
	if _mine(): await load("res://tests/notes25dec_ui_tests.gd").new(self).run() # notes25dec_ui
	if _mine(): load("res://tests/strong_weak_ui_tests.gd").new(self).run() # strong_weak_ui
	if _mine(): await preload("res://tests/recipe_ui_tests.gd").new(self).run()
	if _mine(): await load("res://tests/map_choice_tests.gd").new(self).run()
	if _mine(): await preload("res://tests/fusion_fx_tests.gd").new(self).run()
	if _mine(): preload("res://tests/bench_run_tests.gd").new(self).run() # bench_run
	if _mine(): load("res://tests/bench_battle_tests.gd").new(self).run() # bench_battle
	if _mine(): await _test_victory_count()
	if _mine(): await _test_victory_tabs()
	if _mine(): _test_sound_setting()
	if _mine(): await _test_menu_buttons()
	if _mine(): await _test_player_figure()
	if _mine(): _test_run_save()
	if _mine(): _test_card_locks()
	if _mine(): _test_shelved_heroes()
	if _mine(): _balance_report()
	print("\n%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


## Is the next test in the part of the suite this process runs?
## Line in this file of the test that runs now, shown with a failure.
var _line := 0


func _mine() -> bool:
	if Time.get_ticks_msec() - _since > 8000:
		print("SLOW: test %d took %d s" % [_index, (Time.get_ticks_msec() - _since) / 1000])
	_since = Time.get_ticks_msec()
	_index += 1
	_line = get_stack()[1]["line"] if get_stack().size() > 1 else 0
	var only := OS.get_environment("ONLY")
	if only != "":
		return only in FileAccess.get_file_as_string("res://tests/run_tests.gd").split("\n")[_line - 1]
	var part := OS.get_environment("PART").split("/")
	return part.size() != 2 or _index % part[1].to_int() == part[0].to_int() % part[1].to_int()


func check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: %s [test line %d]" % [what, _line])


func card(id: String) -> CardData:
	return lib.cards[StringName(id)]


func _sim(heroes: Array, encounter_id: String, seed_value: int = 1, relics: Array[RelicData] = [], floor_number: int = 1) -> BattleSim:
	return BattleSim.new(lib.rules, 50, 50, heroes, lib.encounters[StringName(encounter_id)], floor_number, relics, seed_value)


func _hero(id: String, cell: Vector2i, level: int = 1) -> Dictionary:
	return {"card": CardInstance.new(card(id), level), "cell": cell}


func _test_content_loads() -> void:
	check(lib.cards.size() >= 20, "at least 20 cards load")
	check(lib.relics.size() >= 5, "relics load")
	for c: CardData in lib.cards.values():
		match c.kind:
			CardData.Kind.HERO:
				check(c.unit != null, "hero card %s has a unit" % c.id)
			CardData.Kind.SPELL, CardData.Kind.PLAYER:
				check(not c.effects.is_empty(), "castable %s has effects" % c.id)
	for kind in EncounterData.Kind.values():
		var found := false
		for e: EncounterData in lib.encounters.values():
			found = found or e.kind == kind
		check(found, "an encounter of kind %s exists" % EncounterData.Kind.keys()[kind])
	for e: EncounterData in lib.encounters.values():
		for s in e.enemies:
			check(s.cell.y < BattleSim.PLAYER_FIRST_ROW and BattleSim.is_on_board(s.cell), "%s enemy on enemy side" % e.id)


func _test_default_deck() -> void:
	var warrior: PlayerClassData = lib.classes[&"warrior"]
	var twice: Array[CardData] = []
	twice.assign(warrior.starting_deck)
	var heroes: Array = range(twice.size()).filter(func(i: int) -> bool: return twice[i].kind == CardData.Kind.HERO)
	check(heroes.size() == 1, "the warrior's deck has one hero")
	twice[heroes[0] - 1] = twice[heroes[0]]
	check(lib.validate_deck(twice, warrior) != "", "two copies of a hero is rejected")


func _test_classes() -> void:
	check(lib.classes.has(&"warrior") and lib.classes.has(&"mage"), "warrior and mage classes load")
	for player_class: PlayerClassData in lib.classes.values():
		var problem := lib.validate_deck(player_class.starting_deck, player_class)
		check(problem == "", "%s starting deck is valid: %s" % [player_class.id, problem])
		check(player_class.passive != null, "%s has a passive" % player_class.id)
		check(not lib.relics.values().has(player_class.passive), "%s passive is not in the relic pool" % player_class.id)
	var warrior: PlayerClassData = lib.classes[&"warrior"]
	var mage: PlayerClassData = lib.classes[&"mage"]
	var count_kind := func(deck: Array[CardData], kind: CardData.Kind) -> int:
		return deck.filter(func(c: CardData) -> bool: return c.kind == kind).size()
	check(count_kind.call(warrior.starting_deck, CardData.Kind.HERO) < count_kind.call(mage.starting_deck, CardData.Kind.HERO), "the warrior has one hero")
	check(count_kind.call(warrior.starting_deck, CardData.Kind.SKILL) >= 3, "warrior deck has skills")
	check(count_kind.call(mage.starting_deck, CardData.Kind.SPELL) >= 10, "mage deck is mostly spells")
	var passive: Array[RelicData] = [warrior.passive]
	var tough := _sim([_hero("thorn_archer", Vector2i(3, 9))], "slimes", 1, passive)
	check(tough.units[0].max_hp == 84, "warrior passive gives every hero +5%% HP: %d" % tough.units[0].max_hp)
	var energy := 0
	for effect in mage.passive.effects:
		energy += effect.energy_bonus()
	check(energy == 0, "every class gets the same energy per hand")
	check(warrior.enemy_hp_factor(1) == warrior.enemy_hp_per_act[0] and mage.enemy_hp_factor(9) == mage.enemy_hp_per_act[-1], "enemy HP per class, the last world holds")
	var mage_sim := BattleSim.new(lib.rules, 100, 100, [], lib.encounters[&"slimes"], 10, [], 1, 1, null, {}, null, 2.0)
	check(absi(mage_sim.units[0].max_hp - 2 * _sim([], "slimes", 1, [], 10).units[0].max_hp) <= 1, "the class factor raises enemy HP")
	var fierce := BattleSim.new(lib.rules, 100, 100, [], lib.encounters[&"slimes"], 10, [], 1, 1, null, {}, null, 1.0, 2.0)
	check(absi(fierce.units[0].attack - 2 * _sim([], "slimes", 1, [], 10).units[0].attack) <= 1, "the class factor raises enemy attack")
	check(warrior.enemy_attack_factor(1) == warrior.enemy_attack_per_act[0] and mage.enemy_attack_factor(9) == mage.enemy_attack_per_act[-1], "enemy attack per class")


func _test_perks() -> void:
	check(lib.perks.size() >= 9, "perks load: %d" % lib.perks.size())
	for perk: PerkData in lib.perks.values():
		check(perk.build_description().length() > 3, "perk %s has text" % perk.id)
	var archer := CardInstance.new(card("thorn_archer"), 2)
	archer.perks.append(lib.perks[&"toughness"])
	archer.perks.append(lib.perks[&"spiked_hide"])
	var sim := _sim([{"card": archer, "cell": Vector2i(3, 9)}], "slimes")
	var unit := sim.units[0]
	var base := int(round(80 * lib.rules.level_multiplier(2)))
	check(unit.max_hp == base + 23 * 2, "toughness gives +23 HP per hero level: %d" % unit.max_hp)
	check(unit.get_status(BattleUnit.Status.THORNS) == 3, "spiked hide gives 3 thorns")
	var sword := CardInstance.new(card("flame_edge"), 2)
	sword.perks.append(lib.perks[&"treasure_hunter"])
	check(sword.perk_bonus(&"gold_per_win") == 8, "treasure hunter adds gold per win")


func _test_curses() -> void:
	var curses := lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.CURSE)
	check(curses.size() >= 3, "curse cards load")
	check(lib.afflictions.size() >= 2, "afflictions load")
	for c: CardData in curses:
		check(not c.in_reward_pool and not c.merges() and not c.is_castable(), "curse %s is not a normal card" % c.id)
	check(card("cursed_blade").build_description() == "When drawn: Deal 12 damage to all heroes. Deal 12 damage to you.", "curse text: " + card("cursed_blade").build_description())
	var sim := _sim([_hero("tide_guardian", Vector2i(3, 5)), _hero("thorn_archer", Vector2i(3, 9))], "slimes")
	sim.start()
	for u in sim.units:
		_clear_defenses(u)
	sim.trigger_curse(CardInstance.new(card("cursed_blade")))
	check(sim.units[0].hp == sim.units[0].max_hp - 12 and sim.units[1].hp == sim.units[1].max_hp - 12, "cursed blade hits every hero for 12")
	var lost := PlayerHp.to_hp(50) - PlayerHp.to_hp(sim.commander.hp)
	check(lost == 12, "cursed blade takes 12 HP from the player: %d" % lost)
	var bare := _sim([], "slimes")
	bare.start()
	bare.commander.block = 2
	bare.trigger_curse(CardInstance.new(card("cursed_blade")))
	check(PlayerHp.to_hp(50) - PlayerHp.to_hp(bare.commander.hp) == 12 and bare.commander.block == 2, "only 12 HP without heroes, Block stays out of it")
	bare.commander.hp = 3
	bare.trigger_curse(CardInstance.new(card("cursed_blade")))
	check(bare.finished and bare.winner == "enemies", "cursed blade can end the fight")
	var wound: Array[RelicData] = [lib.afflictions[&"open_wound"]]
	var hurt := _sim([], "slimes", 1, wound)
	hurt.start()
	check(hurt.commander.get_status(BattleUnit.Status.POISON) == 4, "open wound poisons the player at fight start")


func _test_mana_and_abilities() -> void:
	var sim := _sim([_hero("ember_knight", Vector2i(3, 5))], "slimes")
	var knight := sim.units[0]
	check(knight.max_mana == 100, "a light ability charges in one turn")
	sim.start()
	var cast := false
	for i in 600:
		for event in step(sim):
			cast = cast or (event["type"] == "ability" and event["unit"] == knight.id)
		if sim.finished:
			break
	check(cast, "ember knight casts Flame Slash during a fight")
	var elite := _sim([_hero("tide_guardian", Vector2i(3, 5))], "golem_pair")
	check(elite.trick_rules != null and elite.trick_rules.leader == elite.units[1]
		and elite.units.filter(func(u: BattleUnit) -> bool: return " the " in u.display_name).size() == 1, "an elite fight has one leader with a trick")
	check(elite.units[1].max_mana > 0 and elite.units[1].ability_name == lib.encounters[&"golem_pair"].enemies[0].unit.ability_name,
		"the leader keeps its own skill")
	check(_sim([], "slimes").trick_rules == null, "normal fights have no trick")


func _test_wounds_and_nasty_enemies() -> void:
	var wounded := _hero("ember_knight", Vector2i(3, 5))
	wounded["card"].wound = 0.5
	var sim := _sim([wounded], "slimes")
	check(sim.units[0].hp == int(round(sim.units[0].max_hp * 0.5)), "a wounded hero starts the fight with its lost HP missing")
	var act1 := _sim([], "slimes")
	var act3 := BattleSim.new(lib.rules, 50, 50, [], lib.encounters[&"slimes"], 1, [] as Array[RelicData], 1, 3)
	check(act3.units.size() > act1.units.size(), "later acts bring extra enemies")
	check(BattleSim.enemy_hp_curve(lib.rules, 1, 5) > BattleSim.enemy_hp_curve(lib.rules, 1, 3) * 1.5, "Eternal acts scale up faster")
	# Goblins put a curse card in your deck with Dirty Trick.
	var goblins := _sim([_hero("tide_guardian", Vector2i(3, 5))], "goblins")
	goblins.start()
	for i in 1500:
		step(goblins)
		if goblins.finished:
			break
	check(not goblins.added_curses.is_empty(), "goblins add a curse card to your deck")
	# Gear adds to the attack; Weak cuts the whole hit.
	var armed := _hero("ember_knight", Vector2i(3, 5))
	armed["card"].items.append(CardInstance.new(_plain_gear(4, 0)))
	var weak_sim := _sim([armed], "slimes")
	var knight := weak_sim.units[0]
	var bare := _sim([_hero("ember_knight", Vector2i(3, 5))], "slimes").units[0]
	check(knight.attack > bare.attack, "items add attack")
	knight.change_status(BattleUnit.Status.WEAK, 3)
	var foe := weak_sim.units[1]
	_clear_defenses(foe)
	var before := foe.hp
	weak_sim.deal_damage(knight, foe, 100)
	check(before - foe.hp == 65, "Weak deals 35%% less: %d" % (before - foe.hp))


func _test_skills_and_combos() -> void:
	check(lib.combos.size() == 15, "a combo for every pair of elements")
	var hero := _hero("thorn_archer", Vector2i(3, 8), 3)
	var archer: CardInstance = hero["card"]
	check(archer.item_slots() == 3, "a Lv3 hero has three gear slots")
	archer.items.append(CardInstance.new(card("fire_nova")))
	archer.items.append(CardInstance.new(card("test_spike")))
	var sim := _sim([hero], "golem_march")
	var unit := sim.units[0]
	check(unit.skill_casts.size() == 1 and unit.skill_casts[0]["name"] == "Magma Eruption", "Fire + Earth skills fuse into Magma Eruption")
	sim.start()
	var cast := false
	for i in 900:
		for event in step(sim):
			cast = cast or (event["type"] == "skill" and event["combo"])
		if sim.finished:
			break

	check(cast, "the hero casts its combo skill when its mana is full")
	var single := _hero("ember_knight", Vector2i(3, 5))
	single["card"].items.append(CardInstance.new(card("frost_shard")))
	var single_sim := _sim([single], "slimes")
	check(single_sim.units[0].skill_casts.size() == 1 and not single_sim.units[0].skill_casts[0]["combo"], "one skill stays a normal skill")


## Heroes and gear are not drawn; gear moves for free between the bag and heroes.
func _test_bench_and_bag() -> void:
	var run: Node = root.get_node("RunState")
	run.rules = lib.rules
	run.deck.clear()
	run.board.clear()
	var ids := ["ember_knight", "thorn_archer", "flame_edge", "concussion", "fire_nova", "war_cry", "war_cry", "dead_weight"]
	var c: Array[CardInstance] = []
	for id: String in ids:
		c.append(CardInstance.new(card(id)))
	c[3] = CardInstance.new(_plain_gear(0, 30))
	run.deck.assign(c)
	var knight := c[0]
	var archer := c[1]
	check(run.draw_pile().size() == 3, "only combat cards are drawn")
	check(run.bench().size() == 2 and run.bag().size() == 3, "heroes start on the bench, gear in the bag")
	run.place_hero(knight, Vector2i(3, 5))
	check(run.equip(c[2], knight) and run.bag().size() == 2, "the sword is equipped")
	check(run.equip(c[4], knight) and knight.items == [c[4]], "a skill replaces the sword in a full hero")
	check(run.bag().has(c[2]), "the replaced sword is back in the bag")
	run.equip(c[3], archer)
	run.equip(c[4], archer)
	check(archer.items == [c[4]] and knight.items == [c[3]], "two full heroes swap gear")
	check(not run.equip(c[5], knight), "spells can't be equipped")
	run.bench_hero(knight)
	check(run.bench().size() == 2 and run.holder_of(c[3]) == knight, "a benched hero keeps its gear")
	var player_class: PlayerClassData = run.player_class
	run.player_class = null # No class bonus on top.
	check(run.preview_unit(knight).max_hp == card("ember_knight").unit.max_hp + 30, "the preview shows stats with gear")
	run.player_class = player_class
	run.remove_card(knight)
	check(run.bag().has(c[3]), "gear of a removed hero goes to the bag")
	run.deck.clear()
	run.board.clear()

	# A run starts with all combat cards; heroes and gear wait for the picks, gear also comes in shops.
	var cards: Array[CardData] = lib.classes[&"warrior"].starting_deck
	run.rng.seed = 1
	run.deck.clear()
	run._deal_starting_cards(cards)
	check(run.heroes().is_empty() and run.bag().is_empty(), "no heroes or gear at the start")
	check(run.deck.size() + run.reserve.size() == cards.size(), "no cards are lost")
	var offer: Array[CardData] = run.reward_cards(4)
	check(offer.size() == 4 and offer.all(func(c: CardData) -> bool: return c.is_castable()), "rewards hold deck cards only")
	run.reserve.clear()
	check(run.reward_cards(4).size() == 4, "rewards stay full when the reserve is empty")
	run.deck.clear()


## Spell upgrades work on every copy; passive skills change stats and hits.
func _test_spell_upgrades_and_passives() -> void:
	var run: Node = root.get_node("RunState")
	run.rules = lib.rules
	run.deck.clear()
	run.board.clear()
	run.pending_level_ups.clear()
	for i in 3:
		run.deck.append(CardInstance.new(card("fireball")))
	run.acquire(card("fireball"))
	check(run.deck.size() == 3 and run.deck.all(func(c: CardInstance) -> bool: return c.level == 2),
		"a new copy upgrades all copies")
	check(run.pending_level_ups.size() == 1 and run.pending_level_ups[0]["options"].size() == 3, "a spell upgrade offers 3 perks")
	run.pending_level_ups[0]["options"][0] = lib.perks[&"spell_insight"]
	run.choose_perk(0)
	check(run.deck.all(func(c: CardInstance) -> bool: return c.perks.size() == 1), "a spell perk works on every copy")
	run.deck.clear()

	var damage := func(perk_ids: Array) -> int:
		var spell := CardInstance.new(card("fireball"))
		for id: String in perk_ids:
			spell.perks.append(lib.perks[StringName(id)])
		var sim := _sim([_hero("ember_knight", Vector2i(3, 9))], "golem_pair")
		sim.play_spell(spell)
		var total := 0
		for event in sim.take_events():
			if event["type"] == "damage":
				total += event["amount"] + event["blocked"]
		return total
	var base: int = damage.call([])
	check(damage.call(["spell_echo"]) == base * 2, "echo casts the spell twice")
	check(damage.call(["spell_empowered"]) > base, "empowered raises the damage")
	var cheap := CardInstance.new(card("fireball"))
	cheap.perks.append(lib.perks[&"spell_quick_cast"])
	check(cheap.get_cost() == card("fireball").cost - 1, "quick cast lowers the cost")

	var plain := _sim([_hero("ember_knight", Vector2i(3, 5))], "slimes").units[0]
	var skilled := _hero("ember_knight", Vector2i(3, 5))
	skilled["card"].items.append(CardInstance.new(card("swift_strikes")))
	skilled["card"].items.append(CardInstance.new(card("flame_edge"), 2))
	var unit := _sim([skilled], "slimes").units[0]
	check(unit.hits_per_turn() > plain.hits_per_turn(), "Swift Strikes makes the hero attack faster")
	check(unit.skill_casts.is_empty(), "passive skills are not cast or fused")
	check(unit.item_on_hit.size() == 1 and unit.item_on_hit[0]["level"] == 2 and unit.item_on_hit[0]["element"] == CardData.Element.FIRE,
		"Flame Edge hits with its own level and element")
	check(card("flame_edge").build_description(1) == "+2 ATTACK per hero level, on attack: Apply 2 Burn", "flame edge text: " + card("flame_edge").build_description(1))


## Cards never run out: what you play goes to the discard and is dealt again, the whole fight.
func _test_deck_comes_back() -> void:
	var run: Node = root.get_node("RunState")
	run.rules = lib.rules
	run.deck.clear()
	for i in 6:
		run.deck.append(CardInstance.new(card("fireball")))
	var owned: Array = run.deck.duplicate()
	var fight: FightDeck = run.fight_deck()
	var played: Dictionary = {}
	for turn in 12:
		for c: CardInstance in fight.hand.duplicate():
			if fight.pay(c):
				fight.put_away(c)
				played[c] = int(played.get(c, 0)) + 1
		fight.end_turn()
		fight.new_hand()
	check(played.size() == 6 and played.values().min() >= 4, "every card comes back several times: %s" % [played.values()])
	check(fight.all_cards().size() == 6 and run.deck == owned, "and none leaves the deck")
	run.deck.clear()


func _test_acts_and_seasons() -> void:
	check(lib.rules.act_names.size() == lib.rules.worlds_per_run, "every world has a name")
	var bosses := lib.encounters.values().filter(func(e: EncounterData) -> bool: return e.kind == EncounterData.Kind.BOSS)
	check(bosses.filter(func(e: EncounterData) -> bool: return e.min_act <= 3).size() >= 3, "enough bosses for act 3")
	var heroes := [_hero("ember_knight", Vector2i(3, 5))]
	var act1 := BattleSim.new(lib.rules, 50, 50, heroes, lib.encounters[&"slimes"], 1, [], 1, 1)
	var act2 := BattleSim.new(lib.rules, 50, 50, heroes, lib.encounters[&"slimes"], 1, [], 1, 2)
	check(act2.units[1].max_hp > act1.units[1].max_hp, "enemies are stronger in act 2: %d vs %d" % [act2.units[1].max_hp, act1.units[1].max_hp])
	check(Leaderboard.season_at(Leaderboard.SEASON_EPOCH) == 1, "season 1 starts at the epoch")
	check(Leaderboard.season_at(Leaderboard.SEASON_EPOCH + 14 * 86400) == 2, "a season lasts 2 weeks")
	check(Leaderboard.season_at(Leaderboard.SEASON_EPOCH + 14 * 86400 - 1) == 1, "season 1 ends just before day 14")


## A passive skill with only flat stats, for tests.
func _plain_gear(attack: int, hp: int) -> CardData:
	var data := CardData.new()
	data.id = &"plain_gear"
	data.kind = CardData.Kind.SKILL
	data.bonus_attack = attack
	data.bonus_hp = hp
	return data


## DevChat notes: fixed notes are marked, and the sync pushes them to their own branch.
func _test_notes() -> void:
	var inbox := '{"time":"a","status":"new","message":"x"}\n{"time":"b","status":"new","message":"y"}\n'
	var out := InboxChatBackend.apply_fixed(inbox, InboxChatBackend.read_lines("a\r\nc\r\n"))
	check(JSON.parse_string(out.split("\n")[0])["status"] == "fixed" and out.split("\n")[1] == inbox.split("\n")[1], "only listed notes are marked fixed")
	var base := OS.get_cache_dir().path_join("autobattler_notes_test")
	OS.execute("rm", ["-rf", base])
	var project := base.path_join("game")
	var notes := project.path_join("feedback")
	DirAccess.make_dir_recursive_absolute(notes.path_join("screenshots"))
	OS.execute("git", ["init", "--quiet", "--bare", base.path_join("remote.git")])
	OS.execute("git", ["init", "--quiet", project])
	OS.execute("git", ["-C", project, "remote", "add", "origin", base.path_join("remote.git")])
	for text in ["one", "two"]:
		var file := FileAccess.open(notes.path_join("inbox.jsonl"), FileAccess.WRITE)
		file.store_string(text)
		file.close()
		check(NotesSync.sync_now(project, notes), "notes sync: " + text)
		OS.execute("rm", ["-rf", notes.path_join(".notes_git")]) # A fresh copy continues the branch.
	var log: Array = []
	OS.execute("git", ["-C", base.path_join("remote.git"), "show", "feedback-notes:inbox.jsonl"], log)
	OS.execute("git", ["-C", base.path_join("remote.git"), "rev-list", "--count", "feedback-notes"], log)
	check(log.size() == 2 and log[0] == "two" and String(log[1]).strip_edges() == "2", "the notes branch has both versions: %s" % [log])
	OS.execute("rm", ["-rf", base])


func _test_descriptions() -> void:
	check(card("fireball").build_description(1) == "Deal 26 damage to enemies in the circle.", "fireball text: " + card("fireball").build_description(1))
	check(card("fireball").build_description(2) == "Deal 40 damage to enemies in the circle.", "fireball Lv2 text")
	check(_plain_gear(4, 0).build_description(2) == "+8 attack", "passive skill Lv2 text")
	check(card("healing_potion").build_description(1).contains("heroes in the circle"), "potion mentions heroes")


func _test_damage_block_thorns() -> void:
	var sim := _sim([_hero("ember_knight", Vector2i(3, 5))], "goblins")
	var knight := sim.units[0]
	var goblin := sim.units[1]
	_clear_defenses(goblin)
	sim.gain_block(goblin)
	sim.deal_damage(knight, goblin, 10)
	check(goblin.hp == goblin.max_hp and goblin.block == 0, "one Block stops one hit")
	sim.deal_damage(knight, goblin, 6)
	check(goblin.hp == goblin.max_hp - 6, "the next one hurts")
	sim.add_status(knight, BattleUnit.Status.THORNS, 3)
	var before := goblin.hp
	sim.deal_damage(goblin, knight, 5)
	check(goblin.hp == before - 3 * BattleUnit.THORNS_POWER, "thorns hurt the attacker")


func _test_units_fight_and_move() -> void:
	var sim := _sim([_hero("tide_guardian", Vector2i(3, 9))], "goblins")
	var guardian := sim.units[0]
	sim.start()
	for i in 30:
		step(sim)
	check(guardian.cell.y < 9, "melee hero walks towards enemies")
	var zone_sim := _sim([_hero("thorn_archer", Vector2i(3, 9))], "goblins")
	var other := _sim([_hero("thorn_archer", Vector2i(3, 5))], "goblins")
	check(zone_sim.units[0].attack > other.units[0].attack, "archer in back zone gets the zone bonus")
	var lv2 := _sim([_hero("ember_knight", Vector2i(3, 5), 2)], "goblins")
	check(lv2.units[0].max_hp > sim.units[0].max_hp, "level 2 hero has more HP")


func _test_energy_regen() -> void:
	var sim := _sim([_hero("tide_guardian", Vector2i(3, 9))], "golem_pair")
	sim.rules = sim.rules.duplicate()
	sim.rules.energy_regen_turns = 1 # Off in the game: energy comes with a new hand.
	sim.start()
	var regen := 0
	for i in 50:
		for e in step(sim):
			if e["type"] == "energy_regen":
				regen += 1
	check(regen == 1, "one energy regen in the first 5 seconds (%d)" % regen)


func _test_no_heroes_hits_player() -> void:
	var sim := _sim([], "goblins")
	sim.start()
	for i in 150:
		step(sim)
	check(sim.commander.hp < 50, "enemies hit the player when there are no heroes")


## Steps until the fight ends or `ticks` pass; returns enemy id -> distance to the player at its first hit.
func _hits_on_player(sim: BattleSim, ticks: int) -> Dictionary:
	var hits: Dictionary = {}
	for i in ticks:
		for event in step(sim):
			if event["type"] == "attack" and event["target"] == "player" and not hits.has(event["unit"]):
				hits[event["unit"]] = BattleSim.cells_apart(sim.find_unit(event["unit"]).cell, BattleSim.PLAYER_CELL)
	return hits


## A fight without heroes against `count` copies of one enemy of the slimes fight.
func _lone_player(count: int, attack_range: int, layout: BoardLayout = null) -> BattleSim:
	var encounter := EncounterData.new()
	var slot: Variant = lib.encounters[&"slimes"].enemies[0]
	for i in count:
		var copy: Variant = slot.duplicate()
		copy.cell = Vector2i(i, 0)
		encounter.enemies.append(copy)
	var sim := BattleSim.new(lib.rules, 5000, 5000, [], encounter, 1, [] as Array[RelicData], 3, 1, null, {}, layout)
	sim.start()
	for enemy in sim.living(BattleSim.Team.ENEMY):
		enemy.attack_range = attack_range
	return sim


func _test_enemies_walk_to_player() -> void:
	check(not BattleSim.is_on_board(BattleSim.PLAYER_CELL) and not BattleSim.is_player_cell(BattleSim.PLAYER_CELL),
		"the player's cell is off the board")
	for attack_range: int in [1, 4]:
		var one := _lone_player(1, attack_range)
		var hits := _hits_on_player(one, 300)
		check(hits.values() == [attack_range], "range %d walks up and hits from there (%s)" % [attack_range, hits])

	var crowd := _lone_player(7, 1)
	check(_hits_on_player(crowd, 600).size() == 7, "a crowd of 7 melee enemies all reach damage on the player")

	for layout_id: StringName in BoardLayout.LAYOUTS:
		for attack_range: int in [1, 3]:
			var sim := _lone_player(7, attack_range, BoardLayout.of(layout_id))
			var hits := _hits_on_player(sim, 10 * sim.turn_ticks() - 1) # World End comes a turn later.
			check(hits.size() == 7, "%s, range %d: everyone reaches you in 10 turns (%d)" % [layout_id, attack_range, hits.size()])

	var rooted := _lone_player(1, 1)
	rooted.add_status(rooted.living(BattleSim.Team.ENEMY)[0], BattleUnit.Status.STUN, 1000)
	check(_hits_on_player(rooted, 100).is_empty() and rooted.commander.hp == 5000, "a stunned far enemy does not hit")


func _test_nothing_left_to_do() -> void:
	var curse: Array[CardInstance] = [CardInstance.new(card("dread"))]
	var spell: Array[CardInstance] = [CardInstance.new(card("dread")), CardInstance.new(card("healing_potion"))]
	var sim := _sim([], "goblins")
	sim.start()
	check(sim.nothing_left_to_do([]) and sim.nothing_left_to_do(curse), "no heroes and no castable cards: nothing left to do")
	check(not sim.nothing_left_to_do(spell), "a castable card is still something to do")
	var team := _sim([_hero("ember_knight", Vector2i(3, 5))], "goblins")
	team.start()
	check(not team.nothing_left_to_do([]), "a living hero keeps the fight going")
	var you := CardInstance.new(card("dread"))
	you.items.append(CardInstance.new(card("fire_attack")))
	var geared := _solo(you)
	geared.start()
	check(not geared.nothing_left_to_do([]), "You with gear keep fighting")

	# Skipping gives exactly the result of watching, also when burning enemies still die.
	for burn: int in [0, 500]:
		var watched := _sim([], "goblins", 4)
		var skipped := _sim([], "goblins", 4)
		for each: BattleSim in [watched, skipped]:
			each.start()
			if burn > 0:
				for enemy in each.living(BattleSim.Team.ENEMY):
					each.add_status(enemy, BattleUnit.Status.BURN, burn)
				each.take_events()
		while not watched.finished:
			step(watched)
		var events := skipped.skip_to_end()
		for i in watched.units.size():
			check(watched.units[i].cell == skipped.units[i].cell, "skipping leaves everyone on the same cell")
		check(skipped.finished and skipped.winner == ("player" if burn > 0 else "enemies"), "skipping ends the fight with the right winner")
		check(skipped.winner == watched.winner and skipped.tick == watched.tick and skipped.commander.hp == watched.commander.hp,
			"skipping matches watching the fight")
		check(events[-1]["type"] == "battle_end", "the end of the fight is the last event")

	var drawing := _sim([], "goblins")
	drawing.start()
	drawing.request_draw(1)
	drawing.skip_to_end()
	check(not drawing.finished, "a drawn card pauses the skipping")


func _test_screen_skips_lost_fight() -> void:
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	run.board.clear()
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	screen.hand.assign([CardInstance.new(card("healing_potion"))])
	screen._start_fight()
	screen._process(0.1)
	check(screen.phase == screen.Phase.FIGHT, "the fight goes on while a card can be cast")
	screen.hand.clear()
	screen._process(0.1)
	check(screen.phase == screen.Phase.FIGHT, "and while You have skills of your own")
	screen.sim.player_skills.clear()
	screen.pile.clear()
	screen.discard.clear()
	screen._process(0.1)
	check(screen.phase == screen.Phase.DONE and screen.sim.winner == "enemies", "the fight ends at once when nothing can be done")
	screen.free()


## The world screen: the four fights side by side, the played heroes, give up and fight.
func _test_map_screen() -> void:
	await process_frame
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	var screen: Control = load("res://scenes/screens/map.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var board_before: Dictionary = run.board.duplicate()
	run.board.clear()
	screen._update_team()
	check(screen._team.get_child_count() == 0, "without a played hero the map shows no portraits")
	if not run.heroes().is_empty():
		run.board[Vector2i(3, 6)] = run.heroes()[0]
		screen._update_team()
		check(screen._team.get_child_count() == 1, "only the played hero is on the map")
		var played: CardInstance = run.heroes()[0]
		var fallen := CardInstance.new(played.data)
		played.wound = 0.25
		fallen.wound = 0.5
		run.deck.append(fallen)
		screen._update_team()
		var frames: Array = screen._team.get_children()
		check(frames.size() == 2 and frames[0].size == frames[1].size, "a wounded hero on the bench shows too, in the same size")
		var hp: Vector2i = load("res://scripts/ui/place_choice.gd").health(played)
		var bar: ProgressBar = frames[0].find_child("HpBar", true, false)
		check(hp.x < hp.y and bar.value == hp.x and bar.max_value == hp.y, "the map shows the HP of a hero")
		run.deck.erase(fallen)
		played.wound = 0.0
	run.board = board_before
	screen._update_team()
	for file in DirAccess.get_files_at("res://data/cards/skills"):
		check(load("res://data/cards/skills/" + file.trim_suffix(".remap")).art != null, "%s has its own picture" % file)
	check(_press(screen, "GiveUp"), "the flag can be pressed")
	var popup := screen.find_child("ConfirmGiveUp", true, false)
	check(popup != null and run.active, "giving up asks first")
	check(_press(popup, "Cancel") and popup.is_queued_for_deletion() and run.active, "keep playing closes the question")
	var first: int = run.available_nodes()[0]
	check(_press(screen, "Fight") and run.current_node == first, "Fight enters the next fight")
	screen.free()


## The Team screen on the map: four tabs that show everything you own and keep gear movable.
## Rewards are the shop's tiles: a click shows one up close, Take gives it.
func _test_loose_icons() -> void:
	for folder: String in ["res://art/cards/spells/", "res://art/skills/", "res://art/relics/set/"]:
		var solid: PackedStringArray = []
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".png"):
				var picture := (load(folder + file) as Texture2D).get_image()
				if picture.get_width() != picture.get_height() or not _has_clear_corner(picture):
					solid.append(file)
		check(solid.is_empty(), "square icons without a background in %s: %s" % [folder, ", ".join(solid)])
	var view: GDScript = load("res://scripts/ui/portrait_view.gd")
	for card: CardData in lib.cards.values():
		if card.kind != CardData.Kind.HERO or UnitSprite.portrait_of(card.unit.art) == null:
			continue
		for area: Vector2 in [Vector2(50, 50), Vector2(340, 532)]:
			var rect: Rect2 = view.hero_rect(UnitSprite.portrait_of(card.unit.art), area)
			var shown: Control = view.create(card.unit, area)
			check(rect.position.x < area.x / 2.0 and shown.get_node("Hero").position.y + shown.get_node("Hero").size.y >= area.y - 1.0,
				"%s stands on the bottom edge" % card.id)
			shown.free()
	check(view.back_of(lib.cards.values().filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)[0].unit,
		CardInstance.Origin.MECH, false).resource_path.ends_with("mech.png"), "a Mech hero stands in the machine hall")


func _has_clear_corner(picture: Image) -> bool:
	var last := picture.get_size() - Vector2i.ONE
	return [Vector2i.ZERO, Vector2i(last.x, 0), Vector2i(0, last.y), last].any(func(at: Vector2i) -> bool:
		return picture.get_pixelv(at).a < 0.1)


func _test_player_selection() -> void:
	var saves := root.get_node("/root/SaveManager")
	var last: String = saves.last_class
	var classes: Array = root.get_node("/root/CardDB").all_classes()
	saves.last_class = String(classes[1].id)
	var screen: Control = load("res://scenes/screens/class_select.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	check(screen.selected == 1, "the last played player stands in the light")
	for i in [0, 1]:
		_press(screen, "Player_%s" % classes[i].id)
		await process_frame
		await process_frame
		check(screen.selected == i and (screen.find_child("Name", true, false) as Label).text == classes[i].display_name,
			"clicking %s chooses it" % classes[i].id)
		check(screen._figures[i].lit and not screen._figures[1 - i].lit, "only the chosen player is lit")
		var info: Control = screen.find_child("Info", true, false)
		var words: Label = info.find_child("Description", true, false)
		check(words.get_line_count() * words.get_line_height() <= 74, "the description of %s fits" % classes[i].id)
		for row: Control in info.find_children("*", "HBoxContainer", false, false):
			check(row.position.x + row.size.x < (info.find_child("Play", true, false) as Control).position.x, "the numbers stay left of the buttons")
		var shown := 0
		for stat: Node in info.find_child("Deck", true, false).get_children():
			shown += (stat.find_child("Value", true, false) as Label).text.to_int()
		check(shown == saves.get_deck(classes[i]).size(), "every card of the deck is counted: %d" % shown)
		_check_on_screen(screen, "player selection")
	_key(KEY_LEFT)
	check(screen.selected == 0, "left chooses the left player")
	_key(KEY_RIGHT)
	check(screen.selected == 1, "right chooses the right player")
	screen.free()
	saves.last_class = last


func _test_team_screen() -> void:
	await process_frame
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	var team_script: GDScript = load("res://scripts/ui/team_screen.gd")
	var map: Control = load("res://scenes/screens/map.tscn").instantiate()
	root.add_child(map)
	await process_frame
	run.add_relic(_test_relic("ui_a", CardData.Rarity.COMMON))
	var openers: Array = [["TeamButton", 0], ["DeckButton", 1], ["ElementsButton", 3], ["Relic_ui_a", 2]]
	for opener: Array in openers:
		check(_press(map, opener[0]), "%s can be pressed" % opener[0])
		var opened := map.find_child("TeamScreen", false, false)
		check(opened != null and opened.tab == opener[1], "%s opens its tab" % opener[0])
		if opened != null:
			opened.free()
	var screen: Control = team_script.open(map)

	# Heroes: one, then twenty.
	for count: int in [1, 20]:
		var first: CardInstance = run.heroes()[0]
		for hero: CardInstance in run.heroes():
			run.deck.erase(hero)
		run.board.clear()
		run.deck.append(first)
		var data: Array[CardData] = _class_heroes()
		for i in count - 1:
			run.deck.append(CardInstance.new(data[i % data.size()]))
		screen.show_tab(0)
		await process_frame
		var shown: int = run.heroes().filter(func(h: CardInstance) -> bool:
			return screen.find_child("Hero_%d" % h.uid, true, false) != null).size()
		check(shown == count and screen.find_child("Hero_%d" % run.you.uid, true, false) != null,
			"%d heroes and you are listed: %d" % [count, shown])
		_check_reachable(screen, "%d heroes" % count)

	# Gear: from the bag to a hero, to you, back to the bag.
	run.player_class = lib.classes[&"mage"] # David wears no items.
	run._update_you_slots()
	var gear := CardInstance.new(_plain_gear(1, 0))
	run.deck.append(gear)
	var tab: Control = screen.heroes_tab
	var hero: CardInstance = run.heroes()[0]
	tab.refresh()
	check(tab.find_child("Gear_%d" % gear.uid, true, false) != null, "the bag lists loose gear")
	_tap(tab, "Gear_%d" % gear.uid)
	_tap(tab, "Hero_%d" % hero.uid)
	check(hero.items.has(gear), "gear goes from the bag to a hero")
	_tap(tab, "Slot_0")
	_tap(tab, "Hero_%d" % run.you.uid)
	check(run.you.items.has(gear) and not hero.items.has(gear), "and from a hero to you")
	_tap(tab, "Hero_%d" % run.you.uid)
	var slot: Object = tab.find_child("Slot_0", true, false)
	slot.right_clicked.emit(slot)
	check(run.you.items.is_empty() and run.bag().has(gear), "right click empties the slot")
	run.player_class = lib.classes[&"warrior"]
	run._update_you_slots()

	# Merging: a Nature hero onto a Mech hero asks in a popup.
	run.merges_left = 1 # A new run has none before its first fight.
	var other: CardInstance = run.heroes()[1]
	hero.origin = CardInstance.Origin.NATURE
	other.origin = CardInstance.Origin.MECH
	run.merges_left = 9
	tab.put_down()
	run.merges_left = 1 # None before the first fight.
	_tap(tab, "Hero_%d" % other.uid)
	_tap(tab, "Hero_%d" % hero.uid)
	var popups := screen.find_children("*", "Control", false, false).filter(
		func(c: Node) -> bool: return c.get_script() == load("res://scripts/ui/merge_popup.gd"))
	check(popups.size() == 1, "a merge can be started")
	for popup: Node in popups:
		popup.free()

	# Every skill text fits its box.
	var too_long: PackedStringArray = []
	for card_data: CardData in _class_heroes():
		var unit := card_data.unit
		var longest := ""
		for level in range(1, lib.rules.max_level + 1):
			for index in HeroSkill.choices(level):
				var text := HeroSkill.describe(unit, index, level, unit.skill_power_at(level))
				if text.length() > longest.length():
					longest = text
		var merged := FusionSkillData.of(unit) # Cast by a merged hero.
		if merged != null and merged.describe(unit, lib.rules.max_level).length() > longest.length():
			longest = merged.describe(unit, lib.rules.max_level)
		tab.set_skill_text(longest, unit.element)
		if not tab.text_fits():
			too_long.append(String(card_data.id))
	check(too_long.is_empty(), "the longest skill texts fit: %s" % ", ".join(too_long))

	# Deck: equal copies share a tile; a big deck scrolls.
	for data: CardData in lib.active_cards().filter(func(c: CardData) -> bool: return c.is_combat_card()):
		run.deck.append(CardInstance.new(data))
		run.deck.append(CardInstance.new(data))
	screen.show_tab(1)
	await process_frame
	var owned: Array = run.deck.filter(func(c: CardInstance) -> bool: return c.data.is_combat_card() or c.data.is_gear())
	var missing: Array = team_script.stacks(owned).filter(func(group: Array) -> bool:
		return screen.find_child("Card_%d" % group[0].uid, true, false) == null)
	check(missing.is_empty() and team_script.stacks(owned).size() < owned.size(), "every card has its tile or shares one")
	_check_reachable(screen, "a big deck")
	_press(screen, "Card_%d" % owned[0].uid)
	var offer := screen.find_child("OfferPopup", false, false)
	check(offer != null and offer.find_child("Buy", true, false) == null, "a card opens without a Buy button")
	offer.free()

	# Relics: none, then many, with a blessing and a curse.
	run.relics.clear()
	run.blessings.clear()
	run.afflictions.clear()
	screen.show_tab(2)
	await process_frame
	check(screen.find_children("Tile_*", "Button", true, false).is_empty(), "no relics, no tiles")
	var had_charms_enabled: bool = lib.rules.charms_enabled
	lib.rules.charms_enabled = true
	run.charms.assign(lib.charms.values().slice(0, 3))
	screen.show_tab(2)
	await process_frame
	var seats: Control = screen.find_child("Charms", true, false)
	check(seats.find_children("Charm_*", "Button", true, false).size() == lib.rules.charm_seats, "a seat per charm on the Relics tab")
	var first: CharmData = run.charms[0]
	seats._drop_on(Vector2.ZERO, {"charm_seat": 0}, 2)
	check(run.charms[2] == first, "dragging a charm moves it")
	await process_frame
	for i in lib.charms.size():
		run.charms.assign([lib.charms.values()[i]])
		seats.refresh()
		_press(seats, "Charm_0")
		var charm_card := screen.find_child("OfferPopup", false, false)
		check(charm_card != null and charm_card.fits(), "charm %s opens and fits" % run.charms[0].id)
		charm_card.free()
	run.charms.clear()
	lib.rules.charms_enabled = had_charms_enabled
	_check_reachable(screen, "0 relics")
	for i in 40:
		run.add_relic(_test_relic("many_%d" % i, CardData.Rarity.COMMON))
	var blessing: RelicData = lib.blessings.values()[0]
	var curse: RelicData = load("res://data/afflictions/frailty.tres")
	run.blessings.append({"relic": blessing, "fights": 2})
	run.afflictions.append(curse)
	screen.show_tab(2)
	await process_frame
	check(screen.find_children("Tile_*", "Button", true, false).size() == 42
		and screen.find_child("Tile_%s" % blessing.id, true, false) != null
		and screen.find_child("Tile_%s" % curse.id, true, false) != null, "40 relics, the blessing and the curse show")
	_check_reachable(screen, "40 relics")

	# Elements: every pair has its combo.
	screen.show_tab(3)
	await process_frame
	var view: Node = screen.find_child("Elements", true, false)
	var view_script: GDScript = load("res://scripts/ui/elements_view.gd")
	var example: Array = view_script.ORDER_EXAMPLE
	var order := TeamMult.new(lib.rules, func(_kind: String, _data: Dictionary) -> void: pass)
	for i in example.size():
		var chain: bool = example[i][1] == CardData.ComboType.CHAIN
		var was := order.value()
		var fits: bool = order.fits(example[i][0]) or not chain
		order.count_card(example[i][0], 1, example[i][1])
		var shown: String = (view.find_child("Gain_%d" % i, true, false) as Label).text
		check(fits and (not chain or is_equal_approx(shown.to_float(), snappedf(order.value() - was, 0.01))),
			"card order example, card %d: %s" % [i, shown])
	var ring: Array = view_script.RING
	for a: int in ring:
		for b: int in ring:
			if a == b:
				continue
			view.select(a)
			view.select(b)
			var combo: SkillComboData = view_script.combo_of(a, b)
			var title: Label = view.find_child("ComboName", true, false)
			check(combo != null and combo.matches(a, b) and title.text == combo.display_name, "combo of %d and %d" % [a, b])

	# Keys: Q and E switch tabs, M still toggles the music, Esc closes.
	var saves := root.get_node("/root/SaveManager")
	var music: bool = saves.music_on
	screen.show_tab(0)
	await process_frame
	_key(KEY_E)
	check(screen.tab == 1, "E goes to the next tab")
	_key(KEY_Q)
	_key(KEY_Q)
	check(screen.tab == 3, "Q goes back and wraps")
	_key(KEY_M)
	check(saves.music_on != music and screen.tab == 3, "M still toggles the music")
	_key(KEY_M)
	_key(KEY_ESCAPE)
	check(screen.is_queued_for_deletion(), "Esc closes")
	map.free()
	run.blessings.clear()
	run.afflictions.clear()


func _tap(node: Node, child: String) -> void:
	var icon: Object = node.find_child(child, true, false)
	check(icon != null, "%s is there" % child)
	if icon != null:
		icon.clicked.emit(icon)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)


## Every button is on the screen, or in a scroll area that is.
func _check_reachable(screen: Control, what: String) -> void:
	var area := Rect2(0, 0, 1280, 720)
	var out: PackedStringArray = []
	for node: Control in screen.find_children("*", "Control", true, false):
		if not (node is BaseButton or node is ScrollContainer or node.has_signal("right_clicked")) or not node.is_visible_in_tree():
			continue
		var parent := node.get_parent()
		while parent != screen and not parent is ScrollContainer:
			parent = parent.get_parent()
		if parent == screen and not area.encloses(node.get_global_rect()):
			out.append("%s %s" % [node.name, node.get_global_rect()])
	check(out.is_empty(), "%s stays on screen: %s" % [what, ", ".join(out)])


func _test_spell_screens() -> void:
	await process_frame
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	check(ui.spell_group_of(card("poison_cloud")) == CardData.SpellGroup.DEBUFF
		and ui.spell_group_of(card("war_cry")) == CardData.SpellGroup.BUFF
		and ui.spell_group_of(card("healing_potion")) == CardData.SpellGroup.HEALING
		and ui.spell_group_of(card("life_drain")) == CardData.SpellGroup.DAMAGE, "older spells get a group from their effects")
	var view_script: GDScript = load("res://scripts/ui/card_view.gd")
	var view: Control = view_script.new().setup(card("battle_hymn"), 4, true, true)
	root.add_child(view)
	check(view.find_child("TextPlate", true, false) != null and view.find_child("Rarity", true, false) != null,
		"a long spell text gets a taller box, the rarity shows")
	view.free()
	var builder: Control = load("res://scripts/screens/deck_builder_screen.gd").new()
	root.add_child(builder)
	builder._set_filter("Spells")
	builder._set_group(CardData.SpellGroup.DAMAGE)
	builder._set_element(CardData.Element.FIRE)
	var shown: Array = builder._views.keys().filter(func(c: CardData) -> bool: return builder._views[c].visible)
	var fits := func(c: CardData) -> bool:
		return c.is_castable() and c.element == CardData.Element.FIRE and ui.spell_group_of(c) == CardData.SpellGroup.DAMAGE
	check(not shown.is_empty() and shown.all(fits), "spell sub-filters")
	builder.free()
	var token: GDScript = load("res://scripts/ui/unit_token.gd")
	check(token.short_note("+12 Strength, +10% damage taken, +15% Crit") == "+12 Strength\n+10% taken +1", "short buff notes")


func _clear_defenses(unit: BattleUnit) -> void:
	unit.block = 0
	unit.start_block = 0.0
	unit.element = CardData.Element.NEUTRAL
	unit.skill_factor = 1.0


## Strength, starting Block, the same element, Weak / Shock / Stun and the preview of a hit.
func _test_twelve_terms() -> void:
	var sim := _sim([_hero("mosswarden", Vector2i(3, 5), 2)], "slimes")
	var hero := sim.units[0]
	var start: float = hero.data.block as float
	check(hero.block == 0 and is_equal_approx(hero.start_block, start) and start == 1.0, "1 Block at every level: %f" % hero.start_block)
	sim.start()
	check(hero.block == int(start + 0.001), "starts the fight with Block: %d" % hero.block)

	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	_clear_defenses(foe)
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
	check(hit.call(true) == 125 and hit.call(false) == 125, "Strength counts on attacks and spells")
	sim.lose_hp(foe, 10, "Burn", hero)
	check(foe.hp == 100000 - 260, "but not on Burn")
	sim.add_status(hero, BattleUnit.Status.WEAK, 2)
	check(hit.call(true) == 81, "Weak deals 35% less")
	hero.statuses.clear()
	hero.strength = 0
	sim.add_status(foe, BattleUnit.Status.SHOCK, 2)
	check(hit.call(true) == 125, "Shock takes 25% more")
	foe.statuses.clear()
	sim.add_status(foe, BattleUnit.Status.STUN, 2)
	check(foe.stun_ticks == sim.turn_ticks(), "Stun is counted in half turns")
	sim.cleanse(foe)
	check(foe.stun_ticks == 0, "and can be removed")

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
	check(struck != null and shown.has(foe.id) and shown[foe.id]["lost"] == hp - foe.hp,
		"the preview equals the hit: %s, lost %d" % [shown.get(foe.id, {}), hp - foe.hp])


func _test_combat_stats() -> void:
	var sim := _sim([_hero("flame_mage", Vector2i(3, 8))], "slimes")
	sim.start()
	var mage := sim.units[0]
	var slime := sim.units[1]
	_clear_defenses(slime)
	_clear_defenses(mage)
	mage.element = CardData.Element.FIRE
	mage.crit_chance = 0
	var before := slime.hp
	slime.element = CardData.Element.FIRE
	sim.deal_damage(mage, slime, 10)
	check(before - slime.hp == 8, "an element hits its own at 80%%: %d" % (before - slime.hp))
	slime.element = CardData.Element.NEUTRAL
	mage.strength = 30
	before = slime.hp
	sim.deal_damage(mage, slime, 10)
	check(before - slime.hp == 13, "30 Strength adds 30%% on a spell or skill: %d" % (before - slime.hp))
	mage.strength = -200
	before = slime.hp
	sim.deal_damage(mage, slime, 10)
	check(before == slime.hp, "Strength never goes below no damage")
	mage.strength = 0
	# Crits on basic attacks only.
	_clear_defenses(slime)
	mage.crit_chance = 100
	slime.hp = slime.max_hp
	before = slime.hp
	sim.deal_damage(mage, slime, 10, true)
	check(before - slime.hp == int(round(10 * lib.rules.crit_multiplier)), "a crit deals crit_multiplier damage")


func _test_spells_and_relics() -> void:
	var sim := _sim([], "slimes")
	sim.start()
	var slime := sim.units[0]
	var fireball := CardInstance.new(card("fireball"))
	for u in sim.units:
		_clear_defenses(u)
	sim.play_spell(fireball, null, Vector2(slime.cell))
	check(slime.hp == slime.max_hp - 26, "fireball hits a slime for 26")
	var relics: Array[RelicData] = [lib.relics[&"phoenix_feather"]]
	var fire_sim := _sim([], "golem_pair", 1, relics)
	fire_sim.start()
	for u in fire_sim.units:
		_clear_defenses(u)
	for i in range(1, fire_sim.units.size()):
		fire_sim.units[i].cell = Vector2i(i - 1, 0)
	fire_sim.units[0].cell = Vector2i(3, 4)
	fire_sim.play_spell(fireball, null, Vector2(3, 4))
	var lost := 0
	for u in fire_sim.units:
		lost += u.max_hp - u.hp
	check(lost == 26, "phoenix feather adds no damage: %d" % lost)
	check(fire_sim.units.any(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.BURN) == 2), "phoenix feather gives Burn")
	var guard_relic: Array[RelicData] = [lib.relics[&"bulwark_banner"]]
	var banner := _sim([_hero("tide_guardian", Vector2i(3, 5))], "slimes", 1, guard_relic)
	check(banner.units[0].max_hp == 260, "bulwark banner gives guardians 30%% HP: %d" % banner.units[0].max_hp)
	# Win with spells only.
	var only_spells := _sim([], "slimes", 3)
	only_spells.start()
	var casts := 0
	while not only_spells.finished and casts < 200: # HP grew with the slower fights.
		only_spells.play_spell(CardInstance.new(card("fireball")))
		casts += 1
	check(only_spells.winner == "player", "you can win with spells only (%d casts)" % casts)


func _test_deterministic() -> void:
	var a := _sim([_hero("ember_knight", Vector2i(3, 5)), _hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
	var b := _sim([_hero("ember_knight", Vector2i(3, 5)), _hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
	a.run_to_end()
	b.run_to_end()
	check(a.tick == b.tick and a.commander.hp == b.commander.hp, "same seed gives the same fight")


func _test_fight_stats() -> void:
	for id: StringName in lib.encounters:
		var hero := _hero("thorn_archer", Vector2i(3, 8), 3)
		hero["card"].items.append(CardInstance.new(card("venom_edge")))
		hero["card"].items.append(CardInstance.new(card("fire_nova")))
		var sim := _sim([_hero("ember_knight", Vector2i(3, 5)), hero], String(id), 5)
		sim.start()
		sim.add_status(sim.commander, BattleUnit.Status.THORNS, 3)
		# Enemy HP + block lost, read from the events (amounts clamped to the HP left).
		var left := {}
		for unit in sim.units:
			left[unit.id] = unit.hp
		var lost := 0
		var world_ended := 0
		var spells := 0
		while not sim.finished:
			var events := step(sim)
			if sim.tick % 40 == 0 and spells < 4:
				spells += 1
				sim.play_spell(CardInstance.new(card("fireball")))
				events.append_array(sim.take_events())
			for event in events:
				if event["type"] == "trick" and event["step"] == &"bomb":
					left[event["target"]] = event["hp"]
				if event["type"] in ["damage", "lose_hp", "heal"]:
					var target: String = event["target"]
					if not target.begins_with("enemy"):
						continue
					if event.get("cause", "") == "WISPHALO": # Nobody's damage, nobody's kill.
						world_ended += int(event["hp"] == 0)
					elif event["type"] != "heal":
						lost += left[target] - event["hp"] + event.get("blocked", 0)
					left[target] = event["hp"]
		var rows := sim.team_stats()
		var total := 0
		var kills := 0
		for i in rows.size():
			total += rows[i]["damage"]
			kills += rows[i]["kills"]
			var typed := 0
			for type: StringName in rows[i]["by_type"]:
				check(BattleSim.DAMAGE_TYPES.has(type), "%s: known damage type %s" % [id, type])
				typed += rows[i]["by_type"][type]
			check(typed == rows[i]["damage"], "%s: damage per type adds up" % id)
			check(i == 0 or rows[i - 1]["damage"] >= rows[i]["damage"], "%s: stats sorted by damage" % id)
		var dead := sim.units.filter(func(u: BattleUnit) -> bool:
			return u.team == BattleSim.Team.ENEMY and not u.is_alive() and left[u.id] <= 0).size() # A bomb that went off was not killed.
		check(total == lost and total > 0, "%s: damage stats %d match enemy losses %d" % [id, total, lost])
		check(kills == dead - world_ended, "%s: kills %d match dead enemies %d" % [id, kills, dead])
		check(rows.size() == 3, "stats cover both heroes and You")

	# Damage over time goes to whoever applied it, with no overkill.
	var sim := _sim([_hero("ember_knight", Vector2i(3, 9))], "slimes")
	var slime := sim.units[1]
	slime.hp = 2
	sim.play_spell(CardInstance.new(card("fireball")))
	check(sim.commander.stats["damage"] > 0, "spell damage goes to You")
	check(sim.commander.stats["by_type"].get(&"fire", 0) == sim.commander.stats["damage"], "Fireball counts as fire damage")
	var burner := sim.units[0]
	var other := sim.units[2]
	other.hp = 3
	sim._caster = burner
	sim.add_status(other, BattleUnit.Status.BURN, 9)
	sim._caster = null
	sim._turn_statuses(other)
	check(burner.stats["damage"] == 3 and burner.stats["kills"] == 1, "burn credits its applier without overkill")


## Fights one encounter with gear skills, a passive skill, spells and relics; fireball every 4 s.
func _source_fight(id: String, seed_value: int) -> BattleSim:
	var archer := _hero("thorn_archer", Vector2i(3, 8), 3)
	archer["card"].items.append(CardInstance.new(card("venom_edge")))
	archer["card"].items.append(CardInstance.new(card("fire_nova")))
	var relics: Array[RelicData] = []
	for relic_id: StringName in lib.relics:
		if relics.size() < 40 and (seed_value + relics.size()) % 2 == 0:
			relics.append(lib.relics[relic_id])
	var sim := _sim([_hero("ember_knight", Vector2i(3, 5), 2), archer], id, seed_value, relics)
	sim.start()
	var spells := 0
	while not sim.finished:
		step(sim)
		if sim.tick % 40 == 0 and spells < 4:
			spells += 1
			sim.play_spell(CardInstance.new(card("fireball")))
	return sim


func _test_source_stats() -> void:
	var seed_value := 0
	for id: StringName in lib.encounters:
		seed_value += 1
		var sim := _source_fight(String(id), seed_value)
		var rows := sim.source_stats()
		for key: String in ["damage", "healing", "shield"]:
			var by_unit := 0
			for row in sim.team_stats():
				by_unit += row[key]
			var by_source := 0
			for row in rows:
				by_source += row[key]
			check(by_unit == by_source, "%s: source %s %d matches unit totals %d" % [id, key, by_source, by_unit])
		for i in rows.size():
			var row := rows[i]
			var typed := 0
			for type: StringName in row["by_type"]:
				typed += row["by_type"][type]
			check(typed == row["damage"], "%s: %s damage per type adds up" % [id, row["name"]])
			check(row["strong"] + row["weak"] <= row["damage"], "%s: %s strong + weak within damage" % [id, row["name"]])
			check(i == 0 or rows[i - 1]["damage"] + rows[i - 1]["healing"] + rows[i - 1]["shield"]
				>= row["damage"] + row["healing"] + row["shield"], "%s: source stats sorted" % id)
		check(rows.any(func(r: Dictionary) -> bool: return r["kind"] == &"spell" and r["id"] == &"fireball"),
			"%s: played spell has a row" % id)
		check(rows.any(func(r: Dictionary) -> bool: return r["kind"] == &"skill"), "%s: equipped skill has a row" % id)
		check(_plain_rows(rows) == _plain_rows(_source_fight(String(id), seed_value).source_stats()),
			"%s: same seed gives the same source stats" % id)

	# A skill that is never cast still has its row.
	var idle := _hero("thorn_archer", Vector2i(3, 8))
	idle["card"].items.append(CardInstance.new(card("fire_nova")))
	var fresh := _sim([idle], "slimes")
	var nova := fresh.source_stats().filter(func(r: Dictionary) -> bool: return r["id"] == &"fire_nova")
	check(nova.size() == 1 and nova[0]["uses"] == 0 and nova[0]["damage"] == 0, "uncast skill has a zero row")

	# Damage over time goes to the source that applied the status.
	for status: BattleUnit.Status in [BattleUnit.Status.POISON, BattleUnit.Status.BURN]:
		var sim := _sim([], "slimes")
		sim.start()
		for unit in sim.units:
			unit.block = 0
		var effect := _make(ApplyStatusEffect.new(), {"status": status, "stacks": 4, "target": Effect.Target.ALL_ENEMIES})
		sim.play_spell(_spell_of([effect]))
		_wait(sim, sim.turn_ticks())
		var spell := sim.source_stats().filter(func(r: Dictionary) -> bool: return r["kind"] == &"spell")
		check(spell.size() == 1 and spell[0]["damage"] > 0 and spell[0]["uses"] == 1,
			"%s is booked on the spell that applied it" % BattleUnit.STATUS_NAMES[status])


func _plain_rows(rows: Array[Dictionary]) -> Array:
	return rows.map(func(r: Dictionary) -> Array: return [r["kind"], r["id"], r["unit"].id, r["damage"], r["healing"],
		r["shield"], r["uses"], r["strong"], r["weak"], r["by_type"]])


## What the victory screen lists as working and not working.
func _test_victory_judging() -> void:
	var panel: GDScript = load("res://scripts/ui/victory_panel.gd")
	var damage_spell := card("fireball")
	var buff_spell: CardData
	for data: CardData in lib.cards.values():
		if data.kind == CardData.Kind.SPELL and not data.effects.is_empty() and not panel.intends_numbers(data.effects):
			buff_spell = data
			break
	check(buff_spell != null and panel.intends_numbers(damage_spell.effects), "a damage spell and a buff spell exist")
	var row := func(kind: StringName, id: StringName, damage: int, weak: int = 0) -> Dictionary:
		return {"kind": kind, "id": id, "name": String(id), "unit": null, "damage": damage, "healing": 0, "shield": 0,
			"uses": 1, "strong": 0, "weak": weak, "by_type": {&"fire": damage}}
	var rows: Array[Dictionary] = [row.call(&"attack", &"", 100), row.call(&"spell", damage_spell.id, 0),
		row.call(&"spell", buff_spell.id, 0), row.call(&"other", &"", 0), row.call(&"reaction", &"x", 40, 30)]
	var bad: Array = panel.failed(rows, lib).map(func(e: Dictionary) -> Array: return [e["row"]["id"], e["resisted"]])
	check(bad == [[damage_spell.id, false], [&"x", true]], "only the empty damage spell and the resisted source are bad: %s" % [bad])
	var good: Array = panel.worked(rows, lib).map(func(r: Dictionary) -> StringName: return r["kind"])
	check(good == [&"attack"], "zeros and resisted rows are not listed as working: %s" % [good])
	check(panel.failed([row.call(&"attack", &"", 20), row.call(&"reaction", &"x", 90, 80)] as Array[Dictionary], lib).is_empty(),
		"a resisted source above the average still worked")
	var pool: Array = panel.pooled([row.call(&"attack", &"", 20), rows[4], row.call(&"attack", &"", 5), rows[4]] as Array[Dictionary])
	check(pool.size() == 2 and pool[0]["damage"] == 25 and pool[0]["by_type"][&"fire"] == 25 and pool[1]["damage"] == 80,
		"basic attacks share one row, and so does each reaction")
	check(panel.resisting(rows[4], [CardData.Element.FIRE], lib.rules) == CardData.Element.FIRE, "fire resists fire")


## The screen opens after every fight; OK pays the gold once and goes on.
func _test_victory_screen() -> void:
	var bus := root.get_node("EventBus")
	for won: bool in [true, false]:
		var run := _fresh_run()
		run.start_run(lib.classes[&"warrior"], 5)
		_starters(run)
		for id: int in run.map.size():
			if run.map[id].type == MapNode.Type.FIGHT:
				run.current_node = id
				break
		run.board.clear()
		var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
		root.add_child(screen)
		await process_frame
		screen._start_fight()
		var seen: Array[String] = []
		var listen := func(screen_name: String) -> void: seen.append(screen_name)
		bus.screen_requested.connect(listen)
		var gold_before: int = run.gold
		screen._end_battle({"winner": "player" if won else "enemies", "player_hp": run.hp if won else 0, "seconds": 3.0})
		screen.skip_outro()
		var panel: Control = screen.get_node_or_null("VictoryPanel")
		check(panel != null, "the victory screen opens after a %s fight" % ("won" if won else "lost"))
		check(run.gold == gold_before and seen.is_empty(), "nothing is paid before OK")
		var reward: int = run.roll_battle_gold() + run.interest() + run.fast_gold(screen.sim.turn) if won else 0
		panel.confirm()
		panel.confirm()
		panel.confirm()
		check(run.gold == gold_before + reward and seen == (["shop"] if won else ["result"]),
			"OK pays once and goes on: gold %d, %s" % [run.gold - gold_before, seen])
		bus.screen_requested.disconnect(listen)
		screen.free()


func _test_board_geometry() -> void:
	var view: GDScript = load("res://scripts/ui/board_view.gd")
	var none := Vector2i(-1, -1)
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var center: Vector2 = view.cell_center(Vector2i(x, y))
			for offset: Vector2 in [Vector2.ZERO, Vector2(55, 0), Vector2(-55, 0), Vector2(0, 27), Vector2(0, -27)]:
				check(view.point_to_cell(center + offset) == Vector2i(x, y), "point %s of cell %d,%d maps back" % [offset, x, y])
	# The floor corners are top (730,124), right (1150,334), bottom (550,634), left (130,424).
	check(view.cell_top(Vector2i(7, 0)) == Vector2(1150, 334) and view.cell_top(Vector2i(7, 10)) == Vector2(550, 634)
		and view.cell_top(Vector2i(0, 10)) == Vector2(130, 424), "floor corners")
	for point: Vector2 in [Vector2(730, 120), Vector2(1156, 334), Vector2(550, 640), Vector2(124, 424),
			Vector2(200, 200), Vector2(1100, 600), Vector2.ZERO]:
		check(view.point_to_cell(point) == none, "%s is outside the floor" % point)
	for id: StringName in BoardLayout.LAYOUTS:
		var island: StringName = BoardLayout.of(id).island
		check(view.ISLANDS.has(island) and ResourceLoader.exists(view.ISLANDS[island]["texture"]), "island %s has art" % island)
	check(BoardLayout.for_fight(3, 1).id == &"spire" and BoardLayout.for_fight(3, 2).id == &"frost"
		and BoardLayout.for_fight(7, 3).id == &"spire_cross", "fights take turns between the islands of a world")


func _test_unit_sprite() -> void:
	var from := Vector2i(3, 5)
	var expected := {Vector2i(1, 1): "south", Vector2i(1, 0): "south-east", Vector2i(1, -1): "east",
		Vector2i(0, -1): "north-east", Vector2i(-1, -1): "north", Vector2i(-1, 0): "north-west",
		Vector2i(-1, 1): "west", Vector2i(0, 1): "south-west", Vector2i(3, -4): "east", Vector2i(1, -5): "north-east"}
	for delta: Vector2i in expected:
		var got := UnitSprite.direction_for(from, from + delta)
		check(got == expected[delta], "direction of %s is %s, got %s" % [delta, expected[delta], got])

	var dir := "res://tests/fixtures/unit_art/"
	var art: Texture2D = load(dir + "south.png")
	var merged: Texture2D = load(dir + "hybrid/south.png")
	check(UnitSprite.look_art(art, 1, "hybrid/other") == merged, "hybrid picture of a unit that has one")
	var plain: Texture2D = load("res://art/fx/slime_idle_sheet.png")
	check(UnitSprite.look_art(plain, 4, "hybrid/other") == plain and UnitSprite.look_art(null, 4, "hybrid/other") == null, "hybrid picture falls back")

	# Loaded at run time: UnitToken uses UiKit, which needs the autoloads.
	var token: Control = load("res://scripts/ui/unit_token.gd").new()
	token.setup("Fixture", CardData.Element.EARTH, art, 1, false)
	token.cell = from
	var sprite: UnitSprite = token.get_child(0)
	var foot := sprite.position
	check(token.facing == "north-east" and sprite.picture() == load(dir + "north-east.png"), "heroes face north-east")
	token.look_at_cell(from + Vector2i(1, 1))
	check(token.facing == "south" and sprite.shown_texture() == art and sprite.position == foot, "the token turns in place")
	token.look_at_cell(from)
	token.look_at_cell(Vector2i(-1, -1))
	check(token.facing == "south", "no target keeps the facing")
	token.play_attack(from + Vector2i(1, -1), 1.0)
	check(sprite.animation == &"attack" and sprite.shown_texture() is AtlasTexture, "attack sheet plays")
	sprite.advance(1.0)
	check(sprite.animation == &"" and sprite.shown_texture() == load(dir + "east.png"), "back to the picture")
	token.play_cast(Vector2i(-1, -1), 2.0)
	token.play_attack(from + Vector2i(1, 1), 1.0)
	check(sprite.animation == &"cast" and token.facing == "east", "an attack does not cut off a cast")
	sprite.advance(1.0)
	token.play_walk(from + Vector2i(1, 1), 1.0)
	sprite.advance(UnitSprite.WALK_FRAME_TIME * 10.5)
	check(sprite.animation == &"walk" and _walk_cell(sprite) == Vector2(2, 0), "the walk loops past 8 frames")
	token.play_walk(from + Vector2i(1, -1), 1.0)
	check(_walk_cell(sprite) == Vector2(2, 2), "turning and walking on keep the frame")
	token.play_attack(Vector2i(-1, -1), 1.0)
	check(sprite.animation == &"attack", "an attack interrupts the walk")
	sprite.advance(1.0)
	check(sprite.animation == &"", "the walk has ended after the attack")
	token.play_walk(Vector2i(-1, -1), 1.0)
	token.stop_walk()
	check(sprite.animation == &"" and sprite.shown_texture() == load(dir + "east.png"), "stopping returns to the picture")
	token.set_origin(CardInstance.Origin.HYBRID)
	token.play_walk(Vector2i(-1, -1), 1.0)
	check(sprite.animation == &"", "without a walk sheet nothing changes")
	check(sprite.default_picture() == load(dir + "hybrid/north-east.png"), "a hybrid hero shows the hybrid art")
	check(not sprite.has_sheet(&"cast"), "no sheet of the normal look on a hybrid")
	token.free()


## Only level2/ exists next to hybrid/ in the fixtures.
func _test_unit_looks() -> void:
	var dir := "res://tests/fixtures/unit_art/"
	var art: Texture2D = load(dir + "south.png")
	var second: Texture2D = load(dir + "level2/south.png")
	for level in range(1, 5):
		check(UnitSprite.look_art(art, level, "") == (art if level == 1 else second), "look at level %d" % level)
		check(UnitSprite.look_art(art, level, "hybrid/other") == load(dir + "hybrid/south.png"), "hybrid wins at level %d" % level)
	var token: Control = load("res://scripts/ui/unit_token.gd").new()
	token.setup("Fixture", CardData.Element.EARTH, art, 3, false)
	var sprite: UnitSprite = token.get_child(0)
	check(sprite.default_picture() == load(dir + "level2/north-east.png"), "the token shows the level look")
	check(not sprite.has_sheet(&"attack") and not sprite.has_sheet(&"walk"), "no sheets of another look")
	token.set_origin(CardInstance.Origin.HYBRID)
	check(sprite.default_picture() == load(dir + "hybrid/north-east.png"), "a merged level 3 hero looks hybrid")
	token.free()
	var bare: Texture2D = load("res://art/fx/slime_idle_sheet.png")
	check(UnitSprite.look_art(bare, 4, "") == bare, "no folders, no other look")
	check(UnitSprite.portrait_of(art) == load(dir + "portrait.png"), "portrait next to the art")
	check(UnitSprite.portrait_of(art, "hybrid") == load(dir + "portrait.png"), "a hybrid without its own portrait keeps the normal one")
	var bloom := "res://art/units/bloom_engine/"
	check(UnitSprite.portrait_of(load(bloom + "south.png"), "hybrid") == load(bloom + "hybrid/portrait.png"), "merged Bloom Engine has her mech portrait")
	_check_merged_colors(bloom)
	check(UnitSprite.portrait_of(bare) == null and UnitSprite.portrait_of(null) == null, "no portrait")


## Merged Bloom Engine takes the colours of every Mech in play; Titan Relay and unknown ones keep hybrid/.
func _check_merged_colors(bloom: String) -> void:
	var art: Texture2D = load(bloom + "south.png")
	var hero := CardInstance.new(lib.cards[&"bloom_engine"])
	check(UnitSprite.merged_look(hero) == "" and UnitSprite.merged_look(null) == "", "no merged look before the merge")
	hero.origin = CardInstance.Origin.HYBRID
	check(UnitSprite.merged_look(hero) == "hybrid", "a merged hero without its other half shows hybrid/")
	for card: CardData in lib.cards.values():
		if card.kind != CardData.Kind.HERO or card.shelved or card.unit == null or card.unit.hero_type != UnitData.HeroType.MECH:
			continue
		hero.part = card
		var merged := UnitSprite.merged_look(hero)
		var folder := bloom + ("hybrid/" if card.id == &"titan_relay" else "hybrid/%s/" % card.unit.id)
		check(UnitSprite.look_art(art, 2, merged) == load(folder + "south.png"), "mech colours of %s" % card.id)
		check(UnitSprite.portrait_of(art, merged) == load(folder + "portrait.png"), "mech portrait of %s" % card.id)
		for sheet: String in ["walk", "attack", "cast"]:
			check(ResourceLoader.exists(folder + sheet + ".png"), "%s sheet of %s" % [sheet, card.id])
	check(UnitSprite.look_art(art, 2, "hybrid/unknown") == load(bloom + "hybrid/south.png"), "an unknown other half keeps hybrid/")


## Column and row of the sheet cell on screen.
func _walk_cell(sprite: UnitSprite) -> Vector2:
	var atlas: AtlasTexture = sprite.shown_texture()
	return atlas.region.position / atlas.region.size


## Every enemy has art with all directions, sheets of the right shape and face the heroes.
func _test_enemy_art() -> void:
	for file in ResourceLoader.list_directory("res://data/units/enemies"):
		var id := file.get_basename()
		var unit: UnitData = load("res://data/units/enemies/" + file)
		check(UnitSprite.has_directions(unit.art), "%s has direction pictures" % id)
		if unit.art == null or unit.attack <= 0: # A bomb only lies there.
			continue
		var dir := unit.art.resource_path.get_base_dir()
		var single := UnitSprite.is_single_facing(dir) # Final bosses: one picture, one-row sheets.
		for direction: String in ([UnitSprite.SINGLE_FACING] if single else UnitSprite.DIRECTIONS):
			check(ResourceLoader.exists(dir.path_join(direction + ".png")), "%s has a %s picture" % [id, direction])
		var sheets: Array[String] = ["attack"]
		if unit.ability_mana > 0 and not unit.ability_effects.is_empty():
			sheets.append("cast")
		for sheet in sheets:
			var path := dir.path_join(sheet + ".png")
			check(ResourceLoader.exists(path), "%s has a %s sheet" % [id, sheet])
			if ResourceLoader.exists(path):
				var texture: Texture2D = load(path)
				check(texture.get_width() % UnitSprite.FRAMES == 0
					and texture.get_width() == texture.get_height() * (UnitSprite.FRAMES if single else 1),
					"%s %s sheet has 8 square cells per row" % [id, sheet])
		var token: Control = load("res://scripts/ui/unit_token.gd").new()
		token.setup(unit.display_name, unit.element, unit.art, 1, true)
		check(token.facing == "south-west" and token.has_attack_sheet(), "%s faces the heroes and can attack" % id)
		token.free()


## Every enemy that leads a boss fight is larger on the board, feet still on its cell.
func _test_boss_size() -> void:
	for file in ResourceLoader.list_directory("res://data/encounters"):
		var encounter: EncounterData = load("res://data/encounters/" + file)
		if encounter.kind != EncounterData.Kind.BOSS:
			continue
		var boss: UnitData = encounter.enemies[0].unit
		check(boss.board_scale > 1.0, "%s is larger than other units" % boss.id)
		var tokens: Array[Control] = []
		for size: float in [1.0, boss.board_scale]:
			var token: Control = load("res://scripts/ui/unit_token.gd").new()
			token.body_scale = size
			token.setup(boss.display_name, boss.element, boss.art, 1, true)
			tokens.append(token)
		check(tokens[1].size.is_equal_approx(tokens[0].size * boss.board_scale), "%s body grows with its scale" % boss.id)
		check(tokens[1].foot() == Vector2(tokens[1].size.x / 2.0, tokens[1].size.y), "%s stands on its feet" % boss.id)
		for token in tokens:
			token.free()


func _test_aim_geometry() -> void:
	var view: GDScript = load("res://scripts/ui/board_view.gd")
	for y in BattleSim.BOARD_HEIGHT:
		for x in BattleSim.BOARD_WIDTH:
			var center: Vector2 = view.cell_center(Vector2i(x, y))
			check(view.aim_to_point(Vector2(x, y)) == center and view.point_to_aim(center).is_equal_approx(Vector2(x, y)),
				"aim %d,%d is the cell center" % [x, y])
	var aim := Vector2(2.3, 6.75)
	check(view.point_to_aim(view.aim_to_point(aim)).is_equal_approx(aim), "aim and point are inverses")
	var circle: GDScript = load("res://scripts/ui/aim_circle.gd")
	var axes: Vector2 = circle.half_axes(2.0)
	check(axes.distance_to(Vector2(169.71, 84.85)) < 0.1, "circle half axes: %s" % axes)
	# The ellipse's rim is exactly `radius` cells from the aim.
	for i in 8:
		var t := TAU * i / 8
		var rim: Vector2 = view.aim_to_point(aim) + Vector2(cos(t), sin(t)) * axes
		check(absf(view.point_to_aim(rim).distance_to(aim) - 2.0) < 0.001, "rim point %d is 2 cells out" % i)
	# The drawn cone holds exactly the cells the sim hits.
	var sim := _sim([], "imps")
	var apex := Vector2(3, 6)
	var unit := BattleUnit.new()
	for at: Vector2 in [Vector2(3, 2), Vector2(6, 3), Vector2(1, 8), apex]:
		var cells: PackedVector2Array = circle.cone_area(apex, at, 4.3)
		for y in BattleSim.BOARD_HEIGHT:
			for x in BattleSim.BOARD_WIDTH:
				unit.cell = Vector2i(x, y)
				var spot := Vector2(x, y)
				var direction := at - apex if at != apex else Vector2.UP
				# Cells on an edge are left out: rounding decides them.
				if spot == apex or absf(spot.distance_to(apex) - 4.3) < 0.05 \
						or absf(rad_to_deg(absf(direction.angle_to(spot - apex))) - BattleSim.CONE_HALF_ANGLE) < 1.0:
					continue
				var hit := not sim._in_area([unit] as Array[BattleUnit], at, 4.3, CardData.AimShape.CONE, apex).is_empty()
				check(Geometry2D.is_point_in_polygon(spot, cells) == hit, "cone to %s: cell %s" % [at, spot])
	var rects: Array[Rect2] = [Rect2(0, 100, 50, 12), Rect2(30, 90, 50, 30), Rect2(200, 100, 50, 12)]
	var lifts: PackedFloat32Array = view.stack_huds(rects)
	check(lifts[0] == 0.0 and lifts[2] == 0.0 and lifts[1] > 0.0 and lifts[1] <= view.MAX_HUD_LIFT
		and not rects[0].intersects(Rect2(rects[1].position - Vector2(0, lifts[1]), rects[1].size)),
		"overlapping bars move up, others stay: %s" % [lifts])


func _test_damage_bar() -> void:
	var panel: GDScript = load("res://scripts/ui/fight_stats_panel.gd")
	var parts: Array = panel.segments({&"poison": 3, &"fire": 5, &"physical": 7, &"water": 0})
	check(parts == [{"type": &"physical", "value": 7}, {"type": &"fire", "value": 5}, {"type": &"poison", "value": 3}],
		"stacked bar segments follow the damage type order: %s" % [parts])
	var colors := {}
	for type: StringName in BattleSim.DAMAGE_TYPES:
		colors[panel.type_color(type)] = true
	check(colors.size() == BattleSim.DAMAGE_TYPES.size(), "every damage type has its own color")


func _test_ui_style() -> void:
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var sizes := [11, 14, 15, 17, 22, 40].map(func(s: int) -> int: return ui.font_size(s))
	check(sizes == [15, 15, 15, 17, 22, 40], "font sizes keep a readable minimum: %s" % [sizes])
	for symbol in "·−—∞→":
		check(ui.text_font().has_char(symbol.unicode_at(0)) or ThemeDB.fallback_font.has_char(symbol.unicode_at(0)) or symbol == "→",
			"symbol can be drawn: " + symbol)
	check(ui.label("x", 17).get_theme_font_size("font_size") == 17, "labels keep the asked size")
	check(ui.title("x").get_theme_font("font") == ui.title_font(), "screen titles use the pixel font")
	check(ui.label("x", 24).get_theme_font("font") == ui.heading_font(), "headings are SemiBold")
	var thin: StyleBox = ui.panel_style(ui.PANEL, ui.TRIM, 1)
	var heavy: StyleBox = ui.panel_style(ui.PANEL, ui.TRIM, 4)
	check(thin.thickness() < heavy.thickness(), "a selected frame is heavier")
	check(heavy.get_margin(SIDE_LEFT) >= heavy.thickness(), "content stays inside the frame")
	var rarity := Color("5aaef2")
	var framed: StyleBox = ui.panel_style(ui.PANEL, rarity)
	check(framed.mid == rarity and framed.light != framed.dark, "a colored border keeps its color")
	var theme: Theme = load("res://scripts/ui/teal_theme.gd").install()
	check(theme.default_font_size == 17 and theme.get_type_variation_base("PrimaryButton") == &"Button", "shared theme")
	check(ThemeDB.get_default_theme().default_font == ui.text_font(), "the theme reaches every control")


func _test_rules_text() -> void:
	var rules: GDScript = load("res://scripts/ui/rich_text.gd")
	var water := CardData.Element.WATER
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var chips: Dictionary = load("res://scripts/ui/unit_token.gd").STATUS_COLORS
	var code: String = rules.bbcode("Deal 14 Water damage to the front enemy.", water)
	check(code.contains("14[/color][/b][img=") and code.contains("icon_water.png[/img] damage") and not code.contains("Water"),
		"element damage is a colored number with its icon: " + code)
	check(code.contains(rules.ELEMENT_TEXT[water].to_html(false)), "damage number in the element color")
	code = rules.bbcode("Deal 14 damage.", CardData.Element.FIRE)
	check(code.contains("icon_fire.png"), "damage without element uses the card's element: " + code)
	code = rules.bbcode("Deal 14 damage.")
	check(not code.contains("[img") and code.contains("14"), "neutral damage has no icon: " + code)
	code = rules.bbcode("Heal 12 on the weakest hero.")
	check(code.contains("[color=#%s]12" % rules.HEAL.to_html(false)), "heal number is green: " + code)
	code = rules.bbcode("Give 9 block to all heroes. +12 mana for the others.")
	check(code.contains(rules.BLOCK.to_html(false)) and code.contains(rules.MANA.to_html(false)), "block and mana colors: " + code)
	code = rules.bbcode("Apply 3 Burn. Weak for 2s.")
	check(code.contains(rules.readable(chips[BattleUnit.Status.BURN]).to_html(false)) and code.contains(rules.VALUE.to_html(false)),
		"statuses take their chip color, seconds are highlighted: " + code)
	check(rules.bbcode("Gain +20% attack speed.") == "Gain [color=#%s]+20%%[/color] attack speed." % rules.VALUE.to_html(false), "percentages are highlighted")
	check(rules.bbcode("No numbers here.") == "No numbers here.", "plain text stays plain")
	check(rules.bbcode("[b]x[/b]") == "[lb]b]x[lb]/b]", "brackets are escaped")
	var keep: String = rules.bbcode("Water Lance: 16 damage", water, 16, true)
	check(keep.begins_with("[b]Water Lance[/b]: "), "skill names keep their words: " + keep)
	for element: int in rules.ELEMENT_TEXT:
		check(rules.contrast(rules.ELEMENT_TEXT[element], ui.DEEP_TEAL) >= 4.5, "element text contrast %d" % element)
	for status: int in chips:
		check(rules.contrast(rules.readable(chips[status]), ui.DEEP_TEAL) >= 4.5, "status contrast %d" % status)
	var label: RichTextLabel = rules.create("Deal 3 damage.", water, 200)
	check(label.mouse_filter == Control.MOUSE_FILTER_IGNORE and label.fit_content, "rules text lets the mouse through")
	label.free()


func _test_hit_count_passives() -> void:
	check(card("fire_attack").build_description(1) == "+5 ATTACK per hero level. Basic attacks deal +8 Fire damage per hero level.",
		"fire attack text: " + card("fire_attack").build_description(1))
	check(card("concussion").build_description(2) == "+6 ATTACK per hero level, after every 10 attacks, the next one Stuns for 1 turn",
		"concussion text: " + card("concussion").build_description(2))
	var hero := _hero("ember_knight", Vector2i(3, 5))
	hero["card"].items.append(CardInstance.new(card("concussion")))
	var sim := _sim([hero], "golem_pair")
	var knight := sim.units[0]
	var foe := sim.units[1]
	knight.max_mana = 0
	knight.on_hit_effects.clear()
	knight.crit_chance = 0
	_clear_defenses(foe)
	foe.hp = 100000
	for i in range(1, 12):
		sim._attack(knight, foe)
		check((foe.stun_ticks > 0) == (i == 11), "concussion stuns on attack 11 only (%d)" % i)
	check(foe.stun_ticks == 50, "stun lasts a turn")
	foe.max_mana = 100
	foe.mana = 0
	sim.gain_mana(foe, 10)
	check(foe.mana == 0, "no mana while stunned")
	var cell := foe.cell
	foe.attack_cooldown = 0
	foe.move_cooldown = 0
	for i in 50:
		sim._act(foe)
	check(foe.cell == cell and foe.attack_cooldown == 0 and foe.stun_ticks == 0, "a stunned unit does nothing, then recovers")
	sim.stun(foe, 15)
	check(foe.stun_ticks == 0, "no stun right after a stun")
	var boss := _sim([], "worldeater").units[0]
	check(boss.is_boss, "the boss is marked")
	sim.stun(boss, 20)
	check(boss.stun_ticks == 10, "bosses take half stun")


func _test_every_encounter_ends() -> void:
	for id: StringName in lib.encounters:
		var sim := _sim([_hero("ember_knight", Vector2i(3, 5)), _hero("thorn_archer", Vector2i(3, 9))], String(id), 7)
		sim.run_to_end()
		check(sim.finished, "%s ends" % id)


## RunState with an empty deck and a fresh `you`, without starting a real run.
func _fresh_run() -> Node:
	var card_db := root.get_node("CardDB")
	if card_db.library.encounters.is_empty():
		card_db.reload()
	var run: Node = root.get_node("RunState")
	run.rules = lib.rules
	run.player_class = null
	run.hp = 50
	run.max_hp = 50
	run.act = 1
	run.current_node = -1
	run.seed_value = 7
	run.deck.clear()
	run.board.clear()
	run.relics.clear()
	run.relic_stacks.clear()
	run.charms.clear()
	run.charm_offer.clear()
	run.bosses_beaten = 0
	run._team_fingerprint = ""
	run.afflictions.clear()
	run.blessings.clear()
	run.pending_level_ups.clear()
	run._acquired_heroes.clear()
	run._rest_key = Vector2i(-1, -1)
	run.you = CardInstance.new()
	run.you.is_you = true
	run._update_you_slots()
	return run


func _test_you_and_gem_lock() -> void:
	var run := _fresh_run()
	var you: CardInstance = run.you
	check(you.slots == lib.rules.you_slots and you.items.is_empty(), "you start with empty slots")
	var knight := CardInstance.new(card("ember_knight"))
	var nova := CardInstance.new(card("fire_nova"))
	var spike := CardInstance.new(card("test_spike"))
	var frost := CardInstance.new(card("frost_shard"))
	run.deck.assign([knight, nova, spike, frost])
	check(run.equip(nova, you) and run.holder_of(nova) == you and not run.bag().has(nova), "you can hold a skill")
	check(run.equip(spike, knight) and run.equip(nova, knight) and run.holder_of(spike) == you, "a hero and you swap gear")
	check(run.preview_unit(you).is_commander, "your preview is the commander")
	run.place_hero(knight, Vector2i(3, 5))
	run.lock_gear()
	check(nova.locked and spike.locked and not frost.locked, "a fight locks worn gear")
	check(not run.unequip(nova) and not run.equip(nova, you) and not run.equip(frost, knight), "locked gear can't move or be replaced")
	check(run.equip(frost, you) and run.unequip(frost), "a free slot still works")
	run.unlock_gear()
	check(run.unequip(spike), "unlocked gear comes off")
	run.lock_gear()
	run.remove_card(knight)
	check(run.bag().has(nova) and not nova.locked, "a removed hero leaves its gear unlocked")
	run.equip(spike, you)
	run.lock_gear()
	run.start_next_act()
	check(not spike.locked and you.slots == lib.rules.you_slots + 1, "a new world unlocks gear and adds a slot")
	run.act = 9
	run._update_you_slots()
	check(you.slots == lib.rules.you_max_slots, "your slots are capped")
	var belt: RelicData = lib.relics[&"spare_belt"]
	var no_heroes: Array[CardInstance] = []
	run.player_class = lib.classes[&"mage"]
	check(run._relic_useful(belt, no_heroes), "the Mage is offered a slot relic")
	# David: no slots, what You wore goes back to the bag (also an old save, settle_class on load).
	var worn: CardInstance = you.items[0]
	worn.locked = true
	run.player_class = lib.classes[&"warrior"]
	run.settle_class()
	check(you.slots == 0 and you.items.is_empty() and run.bag().has(worn) and not worn.locked,
			"David's items go back to the bag")
	check(not run.equip(worn, you) and not run.equip(worn, you, 0) and run.gear_refusal(worn, you) != "",
			"David can't wear items")
	run.add_relic(belt)
	check(you.slots == 0, "a slot relic gives David no slot")
	run.relics.clear()
	check(not run._relic_useful(belt, no_heroes), "David is not offered a slot relic")
	run.player_class = null
	run.map.clear()
	run.act = 1


func _test_origins_and_merging() -> void:
	var run := _fresh_run()
	var knight_data := card("ember_knight")
	var offered: CardInstance.Origin = run.offered_origin(knight_data)
	check(offered != CardInstance.Origin.NONE and run.offered_origin(knight_data) == offered, "the offered origin is stable")
	check(run.offered_origin(card("fireball")) == CardInstance.Origin.NONE, "only heroes have an origin")
	run.acquire(knight_data)
	var first: CardInstance = run.heroes()[0]
	check(first.origin == offered, "you get the offered origin")
	for i in 30:
		var next: CardInstance.Origin = run.offered_origin(knight_data)
		var expected: int = run.level_after_acquire(knight_data)
		var target: CardInstance = run.find_instance(knight_data)
		if target != null and expected > lib.rules.max_level:
			check(not run.can_acquire(knight_data), "a maxed hero can't be taken")
		run.acquire(knight_data)
		if run.heroes().size() == 2:
			check(next != offered and expected == 1, "the opposite origin is a separate hero")
			break
		check(next == offered, "the same origin levels up")
		first.level = 1
	check(run.heroes().size() == 2, "both origins get offered")

	var keep: CardInstance = run.heroes()[0]
	var other: CardInstance = run.heroes()[1]
	var sword := CardInstance.new(card("flame_edge"))
	run.deck.append(sword)
	run.equip(sword, other)
	other.level = 3
	other.perks.append(lib.perks[&"toughness"])
	keep.wound = 0.3
	run.place_hero(other, Vector2i(3, 5))
	run.lock_gear()
	run.merges_left = 9
	check(run.can_merge_heroes(keep, other) and not run.can_merge_heroes(keep, keep), "Nature and Mech can merge")
	var preview: CardInstance = run.merge_preview(keep, other)
	check(preview.origin == CardInstance.Origin.HYBRID and preview.level == 4 and keep.part == null and run.heroes().size() == 2,
		"a preview changes nothing")
	run.merge_heroes(keep, other)
	check(keep.origin == CardInstance.Origin.HYBRID and keep.part == knight_data and keep.part_level == 3 and keep.level == 4,
		"the kept hero becomes a hybrid, one level above the highest")
	check(run.has_pending_level_up(), "merging gives a perk pick")
	run.pending_level_ups.clear()
	check(keep.perks.size() >= 1 and keep.wound == 0.3 and run.heroes() == [keep] and run.board == {Vector2i(3, 5): keep},
		"perks add up, the other leaves its place")
	check(run.bag().has(sword) and not sword.locked, "the other hero's gear returns unlocked")
	check(keep.get_description().contains("\n"), "hybrid text: " + keep.get_description())
	check(not run.can_merge_heroes(keep, CardInstance.new(knight_data)), "a hybrid can't merge again")
	keep.level = 1
	check(run.can_acquire(keep.data), "the merged hero stays in the pool")
	run.acquire(keep.data)
	check(run.heroes().size() == 1 and keep.level == 2, "taking the merged hero levels it")
	keep.part = card("bloom_engine") # The halves of two different heroes.
	check(not run.can_acquire(keep.part), "the other half is gone from the pool")
	keep.part = knight_data
	check(run.summary().is_empty() == false, "summary runs")
	run.deck.clear()
	run.pending_level_ups.clear()


func _test_merge_takes_board_spot() -> void:
	var run := _fresh_run()
	var bench := CardInstance.new(card("ember_knight"))
	bench.origin = CardInstance.Origin.NATURE
	var placed := CardInstance.new(card("grove_warden"))
	placed.origin = CardInstance.Origin.MECH
	run.deck.assign([bench, placed])
	run.place_hero(placed, Vector2i(2, 6))
	run.merges_left = 9
	run.merge_heroes(bench, placed)
	check(run.board == {Vector2i(2, 6): bench}, "a kept bench hero takes the board spot")
	run.deck.clear()
	run.board.clear()
	run.pending_level_ups.clear()


func _test_merge_part_pick() -> void:
	var run := _fresh_run()
	var keep := CardInstance.new(card("emberroot"), 2)
	keep.origin = CardInstance.Origin.NATURE
	var other := CardInstance.new(card("hydra_drive"), 2)
	other.origin = CardInstance.Origin.MECH
	other.skill_picks = {"2": [3, 4, 5]}
	run.deck.assign([keep, other])
	run.merges_left = 9
	var preview: CardInstance = run.merge_preview(keep, other)
	check(preview.level == 3 and preview.active_skills(true) == HeroSkill.choices(3), "a merge gives every skill of the other hero")
	check(run.merge_preview(keep, other, [7, 9] as Array[int]).active_skills(true) == [6, 8, 10] and keep.skill_picks.is_empty(),
		"without what you click away, and a preview changes nothing")
	check(run.merge_preview(keep, other, [1] as Array[int]).active_skills(true).size() == 5, "a skill of another level can't be dropped")
	check(run.merge_preview(keep, other, HeroSkill.choices(3)).active_skills(true).is_empty(), "all of them can go")
	var lines: PackedStringArray = preview.skill_lines()
	var fusion: FusionSkillData = root.get_node("CardDB").fusion_of(keep.data.unit)
	check(lines.size() == HeroSkill.PICKS + 5 + 2 and lines[0].begins_with(fusion.display_name + ": ")
		and lines[4].begins_with("Merged with") and preview.get_description().contains("Merged with"), "hybrid text: " + preview.get_description())
	run.pending_level_ups.assign([{"card": other, "options": []}, {"card": keep, "detonates": [6, 11, 14]}])
	run.merge_heroes(keep, other, [6] as Array[int], 11)
	check(run.pending_level_ups.size() == 1 and run.pending_level_ups[0]["card"] == keep and run.pending_level_ups[0].has("options"),
		"no perk pick for a fusion skill; a pending one moves along, the Detonate is chosen")
	check(keep.active_skills(true) == [7, 8, 9, 10] and keep.active_skills(false) == [11, 9, 10], "the merge takes the choices")
	keep.pick_skill(6, true)
	keep.pick_skill(7, true)
	check(keep.active_skills(true) == [6, 8, 9, 10], "they go on and off later too")
	keep.level = 4
	check(keep.active_skills(true) == HeroSkill.choices(4) and keep.active_skills(false) == [11, 12, 14], "a new level brings all of the new skills")
	keep.skill_picks["4p"] = [12] # An old save with one.
	check(keep.active_skills(true) == [12], "an old save keeps its one")
	run.deck.clear()
	run.pending_level_ups.clear()


func _test_skill_fusing() -> void:
	var run := _fresh_run()
	var nova := CardInstance.new(card("fire_nova"))
	var spike := CardInstance.new(card("test_spike"), 2)
	var knight := CardInstance.new(card("ember_knight"))
	run.deck.assign([nova, spike, knight])
	run.equip(spike, run.you)
	check(not run.can_fuse_skills(nova, spike), "only skills in the bag fuse")
	run.unequip(spike)
	run.merges_left = 9
	check(run.merge_preview(nova, spike).part == spike.data and nova.part == null, "fuse preview changes nothing")
	run.fuse_skills(nova, spike)
	check(nova.part == spike.data and nova.level == 3 and nova.part_level == 3 and run.bag() == [nova],
		"two skills become one, one level above the highest")
	check(run.has_pending_level_up(), "fusing gives a perk pick")
	check(nova.get_display_name() == "Magma Eruption Lv3", "named after the combo: " + nova.get_display_name())
	check(nova.get_description().contains("Magma Eruption"), "fused text: " + nova.get_description())
	check(not run.can_acquire(spike.data) and not run.can_acquire(nova.data), "both halves are still owned")
	check(nova.get_display_name().ends_with("Lv3"), "a combo shows its weakest half")
	var fresh := CardInstance.new(card("fire_nova"))
	var other := CardInstance.new(card("test_spike"))
	run.deck.assign([fresh, other])
	run.fuse_skills(fresh, other)
	check(fresh.level == 2 and fresh.part_level == 2, "two level 1 skills give a level 2 skill")
	run.deck.clear()
	run.pending_level_ups.clear()


func _test_campfire_rotation() -> void:
	var run := _fresh_run()
	var knight := CardInstance.new(card("ember_knight"))
	var nova := CardInstance.new(card("fire_nova"))
	run.deck.assign([knight, nova, CardInstance.new(card("fireball"))])
	run.equip(nova, knight)
	run.place_hero(knight, Vector2i(3, 5))
	run.lock_gear()
	var seen := {}
	for node in 40:
		run.current_node = node
		var options: Array[StringName] = run.rest_options()
		check(options[0] == &"rest" and options.size() == 1 + int(run.can_recruit()) + lib.rules.rest_extra_options, "campfire %d: %s" % [node, options])
		check(run.rest_options() == options, "campfire options stay the same")
		for option in options:
			seen[option] = true
	check(seen.has(&"free_gems") and seen.has(&"study") and seen.has(&"remove"), "options rotate: %s" % [seen.keys()])
	check(not seen.has(&"purify"), "useless options are not offered")
	run.current_node = -1
	run.deck.clear()
	run.board.clear()


## Chain, Bridge and Detonate: what they do to the Mult and which pair skill they set off.
func _test_combo_types() -> void:
	var fire := CardData.Element.FIRE
	var water := CardData.Element.WATER
	var earth := CardData.Element.EARTH
	var bridge := CardData.ComboType.BRIDGE
	var detonate := CardData.ComboType.DETONATE
	var ring := CardData.ELEMENTS
	for a: int in ring:
		for b: int in ring:
			var odd := a != b and not TeamMult.opposites(a, b)
			check(lib.bridges.values().filter(func(p: SkillComboData) -> bool: return p.matches(a, b)).size() == int(odd),
				"one Bridge effect for every pair that doesn't fit")
	for card: CardData in lib.active_cards():
		check(card.element != CardData.Element.NEUTRAL or card.is_totem() or card.id == &"strike", "%s has an element" % card.id)
	var mult := TeamMult.new(lib.rules, func(_type: String, _data: Dictionary) -> void: pass)
	mult.count_card(earth, 1, bridge)
	check(not mult.bridged and mult.last_element == CardData.Element.NEUTRAL, "a Bridge without a combo starts nothing")
	mult.count_card(fire, 1)
	mult.count_card(water, 1, bridge)
	check(mult.bridged and mult.last_element == fire and is_equal_approx(mult.value(), 1.2 + lib.rules.mult_bridge_card * 2.0), "a Bridge keeps the Mult and adds a little")
	check(mult.fits(earth) and mult.link_of(earth) == {"kind": &"bridge", "from": fire, "to": earth} and mult.link_of(water).is_empty(),
		"after a Bridge everything fits, opposites need no link")
	mult.count_card(earth, 1)
	check(is_equal_approx(mult.value(), 1.2 + lib.rules.mult_bridge_card * 2.0 + lib.rules.mult_bridge) and not mult.bridged and mult.streak == 2, "a new element over a Bridge")
	check(mult.link_of(fire)["kind"] == &"break" and mult.link_of(fire, detonate).is_empty(), "only a Chain card breaks")
	var before := mult.value()
	mult.count_card(water, 1, detonate)
	check(is_equal_approx(mult.hit_value(), before * lib.rules.detonate_factor), "a Detonate hits with double the Mult")
	mult.end_detonate()
	check(mult.value() == 1.0 and mult.hit_value() == 1.0 and mult.streak == 0
		and mult.last_element == CardData.Element.NEUTRAL, "after it the combo starts over")

	# In a fight: the card announces the pair skill, and it is cast.
	for types: Array in [[CardData.ComboType.CHAIN, &"break"], [bridge, &"bridge"], [detonate, &""]]:
		var sim := _spell_sim()
		for unit in sim.units:
			unit.max_hp = 5000
			unit.hp = 4000
		var card := func(element: int, type: int) -> CardInstance:
			var made := _spell_of([_make(DamageEffect.new(), {"amount": 10, "target": Effect.Target.ALL_ENEMIES})])
			made.data.element = element
			made.data.combo_type = type
			return made
		sim.play_spell(card.call(fire, CardData.ComboType.CHAIN))
		if types[0] == bridge:
			sim.play_spell(card.call(water, bridge))
		var last: CardInstance = card.call(earth, detonate if types[0] == detonate else CardData.ComboType.CHAIN)
		var outlook := sim.outlook(last)
		sim.take_events()
		var hp := sim.units[2].hp
		sim.play_spell(last)
		var cast := sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "skill" and e.has("kind"))
		check(outlook["kind"] == types[1] and cast.size() == int(types[1] != &"") and is_equal_approx(sim.mult.value(), outlook["after"]),
			"the outlook tells what happens: %s" % types[1])
		if not cast.is_empty():
			check(cast[0]["name"] == outlook["skill_name"] and cast[0]["name"] == ("Magma Eruption" if types[1] == &"break" else "Molten Shell")
				and outlook["skill_text"] != "", "Fire and Earth cast %s" % cast[0]["name"])
		if types[1] == &"bridge":
			check(sim.units[0].block > 0, "a Bridge effect helps your heroes")
		else:
			check(sim.units[2].hp < hp and outlook["breaks"] == (types[1] == &"break"), "%s hurts" % types[1])
	check(HeroSkill.combo_type(4) == bridge and HeroSkill.combo_type(11) == detonate and HeroSkill.combo_type(0) == CardData.ComboType.CHAIN,
		"hero skills have a type by slot")


## Your own two skills charge during the fight, cost nothing and count in the order.
func _test_player_skills() -> void:
	for player_class: PlayerClassData in lib.classes.values():
		var types := player_class.skills.map(func(c: CardData) -> int: return c.combo_type)
		check(types.size() == 2 and types.has(CardData.ComboType.DETONATE) and types.has(CardData.ComboType.BRIDGE),
			"%s starts with a Detonate and a Bridge" % player_class.id)
		for data in player_class.skills:
			check(lib.player_skills.get(data.id) == data and not lib.cards.has(data.id) and (data.player_charge_turns() > 0) != data.ultimate
				and data.element != CardData.Element.NEUTRAL and data.build_description() != "", "player skill %s is complete" % data.id)

	var sim := _spell_sim()
	check(sim.player_skill_cards().is_empty() and not sim.play_player_skill(0), "no skills without a class")
	sim.use_player_skills((lib.classes[&"warrior"] as PlayerClassData).skills)
	var horn := sim.player_skills[1]
	check(not sim.play_player_skill(1) and is_equal_approx(sim.player_skill_cards()[1]["charge"], float(lib.rules.player_skill_start_turns) / horn.data.player_charge_turns()),
		"a signature starts partly charged")
	check(not sim.play_player_skill(0) and sim.player_skill_cards()[0]["charge"] == 0.0 and sim.player_skill_cards()[0]["ultimate"], "an ultimate starts empty")
	for unit in sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
		unit.start_block = 0.0
	sim.start()
	var ready := []
	for i in horn.data.player_charge_turns() - lib.rules.player_skill_start_turns:
		for event in sim.run_turn():
			if event["type"] == "player_skill_ready":
				ready.append(event["index"])
	var row := sim.player_skill_cards()[1]
	check(row["ready"] and row["charge"] == 1.0 and row["turns"] == 0 and ready.count(1) == 1, "ready once charged, and says so once")
	sim.ultimate_charge = 100.0
	sim.mult.count_card(CardData.Element.FIRE, 1)
	sim.mult.count_card(CardData.Element.WATER, 1)
	var value := sim.mult.value()
	var after: float = sim.outlook(sim.player_skills[1])["after"]
	check(is_equal_approx(after, value + lib.rules.mult_bridge_card) and sim.play_player_skill(1) and is_equal_approx(sim.mult.value(), after)
		and sim.mult.bridged, "the Bridge keeps the Mult and adds a little")
	value = after
	var hp := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> int: return u.hp)
	check(sim.play_player_skill(0) and sim.mult.value() == 1.0, "the Detonate ends it")
	var hurt := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> int: return u.hp)
	var lost := 0
	for i in hp.size():
		lost += hp[i] - hurt[i]
	check(lost >= int(45 * value * lib.rules.detonate_factor * 0.5), "and hits hard: %d" % lost)
	check(not sim.play_player_skill(0) and not sim.player_skill_cards()[0]["ready"], "then it charges again")
	var later := BattleSim.new(lib.rules, 50, 50, [], lib.encounters[&"slimes"], 1, [] as Array[RelicData], 1, 3)
	later.use_player_skills((lib.classes[&"mage"] as PlayerClassData).skills)
	check(later.player_skills[0].level == 3, "they grow with the world")


func _test_bridge_card_mult() -> void:
	var fire := CardData.Element.FIRE
	var bridge := CardData.ComboType.BRIDGE
	var emit := func(_type: String, _data: Dictionary) -> void: pass
	var small := lib.rules.mult_bridge_card
	var mult := TeamMult.new(lib.rules, emit)
	check(small > 0.0 and is_equal_approx(mult.preview(fire, 1, bridge), 1.0 + small) and mult.value() == 1.0, "the preview shows the Bridge gain")
	mult.count_card(fire, 1, bridge)
	check(is_equal_approx(mult.value(), 1.0 + small), "a Bridge gives a little, also without a combo")
	mult.scale_gains(2.0)
	check(is_equal_approx(mult.preview(fire, 1, bridge), 1.0 + small * 3.0), "it grows with the world")
	mult.muted_element = fire
	check(is_equal_approx(mult.preview(fire, 1, bridge), mult.value()), "a muted element gives nothing")
	mult.bridge_pays = true
	check(is_equal_approx(mult.preview(fire, 1, bridge), mult.value()), "also with Halo Bridge")
	mult.muted_element = -1
	check(mult.preview(fire, 1, bridge) - mult.value() > small * 2.0, "Halo Bridge still gives the most")


## Come at Me: the harmful skills of enemies and bosses hit You instead of your heroes, once per skill.
func _test_come_at_me_skills() -> void:
	var come: CardData = lib.player_skills[&"iron_thorns"]
	var sim := _spell_sim()
	sim.use_player_skills([come] as Array[CardData])
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	foe.ability_effects.assign([_make(DamageEffect.new(), {"amount": 40, "target": Effect.Target.ALL_ENEMIES}),
		_make(DamageEffect.new(), {"amount": 10, "target": Effect.Target.RANDOM_ENEMY}),
		_make(ApplyStatusEffect.new(), {"status": BattleUnit.Status.POISON, "stacks": 2, "target": Effect.Target.ALL_ENEMIES})])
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
	check(planned.size() == 1 and planned[0]["unit"] == sim.commander, "the plan shows the skill on You")
	var foe_hp := foe.hp
	sim.take_events()
	sim.cast_all(foe)
	var hits := _events_of(sim.take_events(), "damage").filter(func(e: Dictionary) -> bool: return e["source"] == foe.id)
	check(hits.size() == 2 and hits.all(func(e: Dictionary) -> bool: return e["target"] == sim.commander.id),
		"a skill on all and a random one hit You, once each")
	check(heroes.map(func(u: BattleUnit) -> int: return u.hp) == hp
		and heroes.all(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) == 0),
		"and nothing reaches the heroes")
	check(sim.commander.get_status(BattleUnit.Status.POISON) == 2, "its debuff lands on You")
	check(hits.size() == 2 and hits[0]["amount"] + hits[0]["blocked"] + hits[1]["amount"] + hits[1]["blocked"]
		== planned[0]["damage"], "the less applies, as the plan says")
	check(foe.hp < foe_hp, "and the skill is hit back")

	var boss: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	var skills := BossSkills.new()
	skills.boss = boss
	for id: StringName in [&"duel", &"molten_shell", &"magma_breath"]:
		var skill := BossSkillData.new()
		skill.id = id
		var planned_on := skills.planned_hits(sim, skill)
		check(planned_on.size() == 1 and planned_on[0][0] == sim.commander, "%s goes for You" % id)
	sim.skill_rules.on_turn_end(sim)
	sim.cast_all(boss)
	foe.mana = foe.max_mana
	sim.cast_all(foe)
	check(heroes.any(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) > 0), "after the turn the heroes are hit again")


func _test_player_skill_bar() -> void:
	root.size = Vector2i(1280, 720)
	var screen := await _battle_screen(0, {Vector2i(3, 6): CardInstance.new(card("aegis_01"))})
	screen.call("_start_fight")
	var bar: Control = screen.get("_player_tiles")
	var sim: BattleSim = screen.get("sim")
	check(bar.count() == 2 and not bar.is_ready(0) and not screen.play_player_skill(0), "two own skills stand on the field, empty")
	_check_on_screen(bar, "own skills")
	sim.ultimate_charge = 100.0
	sim._player_charge[1] = sim.player_skills[1].data.player_charge_turns()
	screen.call("_after_events")
	check(bar.is_ready(0) and bar.is_ready(1), "they fill up")
	_key(KEY_W)
	_key(KEY_W) # The first press waits for a hero, the second leaves the choice to the skill.
	check(not sim.player_skill_cards()[1]["ready"] and not bar.is_ready(1), "W plays the second")
	for foe: BattleUnit in sim.living(BattleSim.Team.ENEMY):
		foe.max_hp = 100000
		foe.hp = 100000
		foe.block = 0
	sim.living(BattleSim.Team.ENEMY)[0].cell = Vector2i(0, 8)
	check(screen.play_player_skill(0) and not sim.player_skill_cards()[0]["ready"], "the Detonate goes off at once, without aiming")
	check(sim.living(BattleSim.Team.ENEMY).all(func(u: BattleUnit) -> bool: return u.hp < u.max_hp), "and hits the whole field, your half too")
	screen.free()


## One list per world for enemy HP and attack (GameRules.enemy_hp_start and on).
func _test_enemy_lists() -> void:
	var rules: GameRules = lib.rules
	for worlds: int in [2, 3, 4]:
		var three: GameRules = rules.duplicate()
		three.worlds_per_run = worlds
		for curve: Callable in [BattleSim.enemy_hp_curve, BattleSim.enemy_attack_curve]:
			var last := 0.0
			var rising := true
			for act in range(1, worlds + 3):
				var floors: int = three.map_floors
				for floor_no in range(1, floors + 1):
					var value: float = curve.call(three, floor_no, act)
					rising = rising and value >= last - 0.0001
					last = value
			check(rising, "enemy numbers only go up with %d worlds (%s)" % [worlds, curve.get_method()])
	var last: int = rules.map_floors
	var end: float = rules.enemy_hp_end[rules.worlds_per_run - 1]
	check(is_equal_approx(BattleSim.enemy_hp_curve(rules, 1, 1), rules.enemy_hp_start[0])
		and is_equal_approx(BattleSim.enemy_hp_curve(rules, last, 1), rules.enemy_hp_end[0])
		and is_equal_approx(BattleSim.enemy_attack_curve(rules, 1, 2), rules.enemy_attack_start[1])
		and is_equal_approx(BattleSim.enemy_attack_curve(rules, last, 2), rules.enemy_attack_end[1]), "a world runs from its start to its end")
	check(BattleSim.enemy_attack_curve(rules, 1, 2) >= BattleSim.enemy_attack_curve(rules, last, 1) - 0.0001, "attack does not drop into world 2")
	check(is_equal_approx(BattleSim.enemy_hp_curve(rules, 2, rules.worlds_per_run + 1), end * pow(rules.eternal_hp_growth, 2))
		and is_equal_approx(BattleSim.enemy_hp_curve(rules, 1, rules.worlds_per_run + 2), end * pow(rules.eternal_hp_growth, last + 1)),
		"Eternal grows per floor from the end of the last world")


func _test_mult_damage() -> void:
	var sim := _spell_sim()
	var foe := sim.units[2]
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 1000
	sim.mult.multiply(2.0, &"test")
	sim.take_events()
	sim._current_element = CardData.Element.NEUTRAL
	foe.block = 1
	sim.deal_damage(sim.commander, foe, 10)
	check(foe.hp == 1000 and foe.block == 0 and foe.stats["blocked"] == 20, "Block stops the whole multiplied hit")
	sim.deal_damage(sim.commander, foe, 10)
	check(foe.hp == 1000 - 20, "a hit is multiplied once")
	for cause: String in ["Burn", "Poison", "Thorns", "Overcharge"]:
		foe.hp = 1000
		sim.lose_hp(foe, 10, cause)
		check(foe.hp == 980, cause + " on enemies is multiplied")
	for cause: String in ["Ember", "Execute"]:
		foe.hp = 1000
		sim.lose_hp(foe, 10, cause)
		check(foe.hp == 990, cause + " is not multiplied")
	foe.hp = 1000
	sim.lose_hp(foe, 10, "Poison", null, false)
	check(foe.hp == 990, "percent of max HP is not multiplied")
	var hero := sim.units[0]
	sim.lose_hp(hero, 10, "Burn")
	check(hero.hp == 990, "your side takes no Mult")
	sim.heal(hero, 4)
	hero.block = 0
	sim.gain_block(hero)
	check(hero.hp == 994 and hero.block == 1, "healing and block are not multiplied")
	for i in 5:
		sim.gain_block(hero)
		sim.gain_block(foe)
	check(hero.block == 3 and foe.block == 3, "everybody holds at most 3 Block")
	# Lifesteal works with the amount before the Mult.
	sim.add_mod(hero, "test", {"lifesteal": 50.0}, 60.0)
	hero.hp = 900
	foe.hp = 1000
	foe.block = 0
	_clear_defenses(foe)
	sim.deal_damage(hero, foe, 20)
	var dealt := 1000 - foe.hp
	check(hero.hp - 900 == dealt / 4, "lifesteal ignores the Mult: %d of %d" % [hero.hp - 900, dealt])
	_test_enemy_lists()
	# Davy, 2026-12-24: no wall at the start of world 2.
	var last := _sim([], "slimes", 1, [], 9).units[0].max_hp
	var next_world := _world_two([], "slimes").units[0].max_hp
	check(next_world > last and next_world < last * 2, "enemy HP grows gently into world 2: %d -> %d" % [last, next_world])
	# Davy, 2026-12-24: a level 4 hero does not die at the start of world 2, even when no card is played.
	for id: String in ["swamp", "goblins", "graveyard"]:
		var fight := _world_two([_hero("bloom_engine", Vector2i(3, 5), 4)], id)
		fight.start()
		while not fight.finished and fight.turn <= 3:
			if fight.planning:
				fight.end_turn()
			fight.step()
		check(fight.units[0].is_alive(), "a level 4 hero stands after 3 turns of %s in world 2 (fell in %d)" % [id, fight.turn])
	# Davy, 2026-12-24: the first card takes 10 to 20% of an enemy.
	var first := _sim([], "goblins")
	var strike: DamageEffect = card("fire_strike").effects[0]
	var bite: float = 100.0 * strike.get_amount(0) * (lib.classes[&"warrior"] as PlayerClassData).card_power(1) / first.units[0].max_hp
	check(bite >= 10.0 and bite <= 20.0, "the first Flame Strike takes %.1f%% of a goblin" % bite)


## The first fight of world 2.
func _world_two(heroes: Array, encounter_id: String) -> BattleSim:
	return BattleSim.new(lib.rules, 700, 700, heroes, lib.encounters[StringName(encounter_id)], 1, [], 1, 2)


func _test_mult_gain() -> void:
	var sim := _spell_sim()
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 1000
	var bolt := _spell_of([_make(DamageEffect.new(), {"amount": 5, "target": Effect.Target.ALL_ENEMIES})])
	bolt.data.element = CardData.Element.EARTH
	for unit in sim.living(BattleSim.Team.ENEMY):
		unit.mark = CardData.Element.FIRE
	var expected := sim.mult_gain(bolt)
	var state := sim.rng.state
	var hp := sim.units[2].hp
	check(is_equal_approx(expected, lib.rules.mult_same) and sim.rng.state == state and sim.units[2].hp == hp
		and sim.units[2].mark == CardData.Element.FIRE and sim.mult.value() == 1.0, "mult_gain changes nothing")
	sim.take_events()
	sim.play_spell(bolt)
	check(is_equal_approx(sim.mult.value() - 1.0, expected), "mult_gain is what happens, reactions add nothing")
	var events := sim.take_events()
	var types := events.map(func(e: Dictionary) -> String: return e["type"])
	check(types.find("mult") < types.find("damage"), "a card counts before its effects")


## Two level 2 class heroes that cast when their bar is filled by hand; skill cards on.
func _card_sim() -> BattleSim:
	var heroes := _class_heroes()
	var sim := _sim([{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(2, 5)},
		{"card": CardInstance.new(heroes[1], 2), "cell": Vector2i(4, 5)}], "slimes", 3)
	for unit in sim.units:
		unit.max_hp = 1000
		unit.hp = 1000
		unit.start_block = 0.0
	sim.start()
	sim.hold_skills = true
	return sim


func _fill(sim: BattleSim, unit: BattleUnit) -> void:
	unit.mana = 0
	unit.charge_carry = 0
	sim.gain_mana(unit, unit.max_mana)


func _test_skill_cards() -> void:
	var sim := _card_sim()
	var hero := sim.units[0]
	var other := sim.units[1]
	var next := hero.next_skill
	_fill(sim, hero)
	var events := sim.take_events()
	var cards := sim.ready_skills()
	check(cards.size() == 1 and cards[0]["unit"] == hero and cards[0]["playable"] and cards[0]["time_left"] == 1.0
		and cards[0]["element"] == int(hero.element) and cards[0]["name"] == sim.next_cast(hero)["name"]
		and _events_of(events, "skill_ready").size() == 1 and _events_of(events, "skill").is_empty()
		and hero.next_skill == next and hero.mana == hero.max_mana, "a full bar waits as a skill card")
	sim.add_mana(hero, 5)
	check(hero.mana == hero.max_mana and sim.ready_skills().size() == 1 and sim.take_events().is_empty(), "mana of a waiting hero is saved")
	var expected := sim.mult_gain_skill(hero)
	var state := sim.rng.state
	check(expected > 0.19 and sim.mult_gain_skill(hero) == expected and sim.rng.state == state and sim.mult.value() == 1.0
		and sim.mult_gain_skill(other) == 0.0, "mult_gain_skill changes nothing")
	check(not cast_skill(sim, other) and cast_skill(sim, hero) and not cast_skill(sim, hero), "play_skill plays a waiting card once")
	events = sim.take_events()
	var types := events.map(func(e: Dictionary) -> String: return e["type"])
	check(sim.mult.best >= 1.1 and sim.mult.last_element == int(hero.element) and hero.mana == 5 and hero.next_skill == next + 1
		and _events_of(events, "skill_gone")[0]["played"] and types.find("mult") < types.find("skill"),
		"a played skill card counts before its skill")

	# Not played: it casts alone, without Mult and without touching the order.
	sim = _card_sim()
	hero = sim.units[0]
	_fill(sim, hero)
	hero.stun_ticks = 30
	for i in 30:
		step(sim)
	check(sim.ready_skills().size() == 1 and sim.ready_skills()[0]["time_left"] == 1.0, "a stunned hero's card waits")
	hero.stun_ticks = 20
	check(not sim.ready_skills()[0]["playable"] and not cast_skill(sim, hero), "a Stunned hero can't be played")
	hero.statuses.clear()
	for i in 3:
		sim.run_turn()
	check(sim.is_holding(hero), "a card waits for the player")
	sim.hold_skills = false
	events = step(sim)
	check(not sim.is_holding(hero) and hero.next_skill == 1 and sim.mult.value() == 1.0 and sim.mult.streak == 0
		and not _events_of(events, "skill_gone")[0]["played"] and not _events_of(events, "skill").is_empty(),
		"an unplayed skill casts alone without Mult")

	sim = _card_sim()
	hero = sim.units[0]
	_fill(sim, hero)
	sim.drain_mana(hero, 1)
	check(sim.ready_skills().is_empty() and hero.next_skill == 0
		and not _events_of(sim.take_events(), "skill_gone")[0]["played"], "drained mana takes the card away")
	_fill(sim, hero)
	sim.lose_hp(hero, 100000, "Burn")
	check(sim.ready_skills().is_empty() and hero.mana == 0 and hero.next_skill == 0, "a dead hero loses the card")

	# Repeats cast directly and never become cards.
	sim = _card_sim()
	hero = sim.units[0]
	sim.cast_all(hero, {"skill": 0, "perk": true})
	check(sim.ready_skills().is_empty(), "a repeat cast is no card")

	sim = _card_sim()
	hero = sim.units[0]
	_fill(sim, hero)
	sim.skip_to_end()
	check(hero.next_skill == 1 and sim.ready_skills().is_empty() and sim.hold_skills, "skip_to_end casts waiting skills at once")

	# The bot: deterministic, plays cards and raises the Mult.
	var runs: Array = []
	for i in 2:
		var heroes := _class_heroes()
		var fight := _sim([{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(2, 5)},
			{"card": CardInstance.new(heroes[0], 2), "cell": Vector2i(4, 5)}], "slimes", 7, [], 8)
		for unit in fight.units:
			if unit.team == BattleSim.Team.ENEMY:
				unit.max_hp *= 10
				unit.hp = unit.max_hp
		fight.hold_skills = true
		fight.start()
		var played := 0
		while not fight.finished:
			step(fight)
			BattleBot.play_skills(fight)
		played = fight.command_log.size()
		runs.append([fight.tick, fight.winner, fight.mult.value(), played])
	check(runs[0] == runs[1] and runs[0][3] > 1 and runs[0][2] > 1.0, "the bot plays skill cards: %s" % [runs])
	var dud := _spell_of([_make(DamageEffect.new(), {"amount": 1})])
	var lit := _spell_of([_make(DamageEffect.new(), {"amount": 1})])
	lit.data.element = CardData.Element.LIGHT
	var hand: Array[CardInstance] = [dud, lit]
	check(BattleBot.pick_card(_spell_sim(), hand) == lit and BattleBot.pick_card(_spell_sim(), hand, -1) == lit,
		"the bot picks the card with the highest gain")


## Runs a test of exact damage numbers without the Mult of the card order.
## Element pairs of heroes are switched off in the game (GameRules.hero_element_pairs), but still work.
## With the shared skill templates that Gwyn's companions use, instead of the heroes' own CARDs (tests/hero_kit_tests.gd).
func _with_templates(test: Callable) -> void:
	HeroMoveData.enabled = false
	await test.call()
	HeroMoveData.enabled = true


func _with_hero_pairs(test: Callable) -> void:
	BattleSim.hero_pairs = true
	await test.call()
	BattleSim.hero_pairs = false


func _without_mult_gain(test: Callable) -> void:
	var before: Array[float] = [lib.rules.mult_same, lib.rules.mult_bridge, lib.rules.mult_opposite, lib.rules.mult_bridge_card]
	lib.rules.mult_same = 0.0
	lib.rules.mult_bridge = 0.0
	lib.rules.mult_opposite = 0.0
	lib.rules.mult_bridge_card = 0.0
	test.call()
	lib.rules.mult_same = before[0]
	lib.rules.mult_bridge = before[1]
	lib.rules.mult_opposite = before[2]
	lib.rules.mult_bridge_card = before[3]


func _events_of(events: Array[Dictionary], type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _solo(you: CardInstance, relics: Array[RelicData] = [], hp: int = 50) -> BattleSim:
	return BattleSim.new(lib.rules, hp, 50, [], lib.encounters[&"slimes"], 1, relics, 1, 1, you)


func _you(gear: Array) -> CardInstance:
	var you := CardInstance.new()
	you.is_you = true
	you.slots = 5
	for id: Variant in gear:
		you.items.append(CardInstance.new(card(id) if id is String else id))
	return you


func _test_element_wheel() -> void:
	var fire := CardData.Element.FIRE
	var earth := CardData.Element.EARTH
	var water := CardData.Element.WATER
	var dark := CardData.Element.DARK
	var neutral := CardData.Element.NEUTRAL
	var rules := lib.rules
	var bolt := CardData.Element.LIGHTNING
	var light := CardData.Element.LIGHT
	for pair: Array in [[water, fire], [fire, earth], [earth, bolt], [bolt, water]]:
		check(BattleSim.element_factor(rules, pair[0], pair[1]) == rules.element_strong, "strong %s" % [pair])
		check(BattleSim.element_factor(rules, pair[1], pair[0]) == rules.element_weak, "weak back %s" % [pair])
	check(BattleSim.element_factor(rules, dark, light) == rules.element_strong
		and BattleSim.element_factor(rules, light, dark) == rules.element_strong, "Light and Dark are strong both ways")
	check(BattleSim.element_factor(rules, dark, fire) == 1.0 and BattleSim.element_factor(rules, water, earth) == 1.0
		and BattleSim.element_factor(rules, dark, dark) == rules.element_same and BattleSim.element_factor(rules, neutral, neutral) == 1.0
		and BattleSim.element_factor(rules, neutral, fire) == 1.0 and BattleSim.element_factor(rules, fire, neutral) == 1.0,
			"everything else is even")
	var sim := _sim([], "slimes")
	var foe := sim.units[0]
	_clear_defenses(foe)
	foe.element = earth
	sim._current_element = fire
	sim.deal_damage(sim.commander, foe, 10)
	var hit: Dictionary = _events_of(sim.take_events(), "damage")[0]
	check(hit["amount"] == 15 and hit["effect"] == 1, "a strong hit: %s" % hit)


func _test_element_of_merged_heroes() -> void:
	var sim := _sim([_hero("ember_knight", Vector2i(3, 9))], "slimes")
	var hero := sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER)[0] as BattleUnit
	var own := int(hero.element)
	check(hero.defense_element() == own and hero.element_of_hit(-1, true) == own, "a hero has its element")
	hero.merged = true
	check(hero.defense_element() == CardData.Element.NEUTRAL and hero.element_of_hit(-1, true) == CardData.Element.NEUTRAL,
		"a merged hero is neutral as target and on basic attacks")
	check(hero.element_of_hit(-1, false) == own and hero.element == own, "its skills keep their element")
	var card := _hero("ember_knight", Vector2i(3, 9))["card"] as CardInstance
	card.part = card.data
	check(card.defense_element() == CardData.Element.NEUTRAL and not RelicRules.fits(card, "element:%d" % own),
		"merged, also of two equal elements, is no hero of an element")


func _test_neutral_hero_relics() -> void:
	var list: Array[RelicData] = []
	for entry: Array in [["grey_ward", {"every": 1.0}], ["twin_current", {"every": 1.0, "damage": 100.0}], ["two_hearts", {"heal": 10.0}]]:
		var effect := RuleRelicEffect.new()
		effect.rule = StringName(entry[0])
		effect.values = entry[1]
		var relic := RelicData.new()
		relic.id = effect.rule
		relic.effects.append(effect)
		list.append(relic)
	var sim := _sim([_hero("ember_knight", Vector2i(3, 9))], "slimes")
	var rules := RelicRules.create(list, {}, sim.rng)
	var hero := sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER)[0] as BattleUnit
	var foe := sim.living(BattleSim.Team.ENEMY)[0]
	_clear_defenses(foe)
	foe.max_hp = 1000
	foe.hp = 1000
	hero.merged = true
	hero.part_element = CardData.Element.WATER
	hero.block = 0
	hero.hp = 1
	sim.turn = 1
	NeutralRelics.on_turn_end(sim, rules, [hero] as Array[BattleUnit])
	check(hero.block == 1, "Grey Ward gives Block")
	NeutralRelics.on_cast(sim, rules, hero)
	check(hero.hp == 1 + roundi(hero.max_hp * 0.1), "Two Hearts heals")
	hero.attacks_made = 1
	NeutralRelics.after_basic(sim, rules, hero, foe)
	var after := foe.hp
	NeutralRelics.after_basic(sim, rules, hero, foe)
	check(after < 1000 and foe.hp == after, "Twin Current hits once per attack: %d" % (1000 - after))


func _test_reactions() -> void:
	var sim := _sim([], "golem_pair")
	var foe := sim.units[0]
	for u in sim.units:
		_clear_defenses(u)
		u.max_hp = 1000
		u.hp = 1000
	sim._current_element = CardData.Element.FIRE
	sim.deal_damage(sim.commander, foe, 10)
	check(foe.mark == CardData.Element.FIRE and _events_of(sim.take_events(), "mark").size() == 1, "fire marks")
	sim.deal_damage(sim.commander, foe, 10)
	check(_events_of(sim.take_events(), "mark").is_empty(), "the same element does nothing")
	sim._current_element = CardData.Element.EARTH
	var before := foe.hp
	sim.deal_damage(sim.commander, foe, 10)
	var events := sim.take_events()
	var reaction := _events_of(events, "reaction")
	check(reaction.size() == 1 and reaction[0]["name"] == "Magma Eruption" and reaction[0]["target"] == foe.id, "fire + nature reacts")
	# Magma: 7 damage and 4 burn to all, halved.
	check(before - foe.hp == 10 + 4 and foe.get_status(BattleUnit.Status.BURN) == 2,
		"reaction at half power: %d" % (before - foe.hp))
	check(foe.mark == 0 and sim.units[1].mark == 0, "reaction damage does not mark")
	sim.deal_damage(sim.commander, foe, 10)
	check(foe.mark == 0, "no new mark during the cooldown")
	sim.tick += sim.ticks(lib.rules.reaction_cooldown_turns)
	sim.deal_damage(sim.commander, foe, 10)
	check(foe.mark == CardData.Element.EARTH, "marks again after the cooldown")


func _test_you_fights() -> void:
	var plain := _solo(null)
	check(plain.commander.max_hp == 50 and plain.commander.strength == 0, "no You: nothing changes")
	var bare := _solo(_you([]))
	check(bare.commander.max_hp == 50 and bare.commander.strength == 0 and bare.commander.attack == 0,
		"no heroes and no gear: no bonus by itself")
	var sim := _solo(_you([_plain_gear(2, 10), "fire_nova"]), [], 30)
	var you := sim.commander
	check(you.max_hp == 60 and you.hp == 36, "gear HP keeps the same share of the bar: %d/%d" % [you.hp, you.max_hp])
	check(you.attack == lib.rules.you_attack + 2 and you.strength == 10, "you attack %d, Strength %d" % [you.attack, you.strength])
	check(you.element == CardData.Element.FIRE and you.max_mana > 0, "gear gives element and mana")
	for u in sim.units:
		u.hp = 100000
		u.attack = mini(u.attack, 1) # You must live to act; a hit of world 1 kills 60 points at once.
	sim.start()
	var seen := {}
	for i in 600:
		you.hp = you.max_hp
		for e in step(sim):
			if e.get("unit", "") == "player":
				seen[e["type"]] = true
		if sim.finished:
			break
	check(seen.has("attack") and seen.has("mana") and seen.has("skill"), "you attack and cast: %s" % [seen.keys()])
	var end := _solo(_you([]), [], 50)
	end.start()
	end.commander.hp = end.commander.max_hp / 2 + 1
	for u in end.units:
		u.hp = 0
	end._check_end()
	check(_events_of(end.take_events(), "battle_end")[0]["player_hp"] == 26, "HP goes back to the run scale, rounded up")
	var healer := _solo(_you([]))
	healer.commander.hp = 10
	healer.play_spell(CardInstance.new(card("healing_potion")))
	check(healer.commander.hp > 10, "a solo player can heal with ally cards")


func _test_hybrids_and_fused_skills() -> void:
	var base := _sim([_hero("tide_guardian", Vector2i(3, 5))], "slimes").units[0]
	var hero := _hero("tide_guardian", Vector2i(3, 5))
	hero["card"].part = card("ember_knight")
	var sim := _sim([hero], "slimes")
	var unit := sim.units[0]
	var knight := card("ember_knight").unit
	check(unit.max_hp == base.max_hp + int(round(knight.max_hp * lib.rules.hybrid_stat_share)), "hybrid HP %d" % unit.max_hp)
	check(unit.part_ability.get("name", "") == knight.ability_name, "hybrid keeps the part's ability")
	check(unit.part_on_hit.size() == knight.on_hit_effects.size(), "hybrid keeps the part's on-hit")
	sim.start()
	unit.mana = unit.max_mana
	var casts := _events_of(step(sim), "ability")
	check(casts.size() == (2 if base.data.has_ability() else 1), "both abilities cast together: %d" % casts.size())

	var fused := func(a: String, b: String) -> BattleUnit:
		var entry := _hero("thorn_archer", Vector2i(3, 9), 2)
		var gear := CardInstance.new(card(a))
		gear.part = card(b)
		entry["card"].items.append(gear)
		entry["card"].items.append(CardInstance.new(card("frost_shard")))
		return _sim([entry], "slimes").units[0]
	var plain := _sim([_hero("thorn_archer", Vector2i(3, 9), 2)], "slimes").units[0]
	var double: BattleUnit = fused.call("swift_strikes", "concussion")
	var more := card("swift_strikes").bonus_attacks
	check(is_equal_approx(double.hits_per_turn(), plain.hits_per_turn() + more), "fused speed adds up")
	check(double.nth_attacks.size() == 1, "fused keeps the hit-count passive")
	var mixed: BattleUnit = fused.call("fire_nova", "test_spike")
	check(mixed.skill_casts.size() == 2 and mixed.skill_casts.any(func(c: Dictionary) -> bool: return c["name"] == "Magma Eruption"),
		"fused actives combo and leave other skills alone: %d" % mixed.skill_casts.size())
	var same: BattleUnit = fused.call("fire_nova", "fire_nova")
	check(same.skill_casts.size() == 3, "same element casts both")


func _test_prepared_cards() -> void:
	check(card("spiked_armor").needs_target() and not card("fireball").needs_target(), "needs_target")
	var sim := _sim([_hero("ember_knight", Vector2i(3, 5))], "slimes")
	var knight := sim.units[0]
	sim.play_spell(CardInstance.new(card("barrier")), knight)
	check(knight.shield > 0 and sim.commander.shield == 0, "SELF goes to the focus")
	check(sim.command_log[-1]["focus"] == knight.id, "the focus is logged")
	sim.play_spell(CardInstance.new(card("barrier")))
	check(sim.commander.shield > 0, "without focus it is yours")


func _test_you_relics() -> void:
	var relic := func(id: String) -> Array[RelicData]:
		var list: Array[RelicData] = [lib.relics[StringName(id)]]
		return list
	var gear := _you([_plain_gear(2, 0)])
	var base := _solo(gear).commander.strength
	check(_solo(gear, relic.call("lone_fang")).commander.strength > base, "lone fang")
	check(_solo(gear, relic.call("duelists_vow")).commander.strength > base, "duelist's vow")
	check(lib.relics[&"spare_belt"].effects[0].you_slots() == 1, "spare belt")
	var sim := _solo(null, relic.call("blood_pact"), 20)
	_clear_defenses(sim.units[0])
	sim.units[0].hp = 1000
	sim.deal_damage(sim.commander, sim.units[0], 100)
	var healed: int = relic.call("blood_pact")[0].effects[0].you_lifesteal_percent()
	check(sim.commander.hp == 20 + healed, "blood pact heals its share: %d" % sim.commander.hp)


func _relic_sim(id: String, act: int = 1) -> BattleSim:
	var list: Array[RelicData] = [lib.relics[StringName(id)]]
	var sim := BattleSim.new(lib.rules, 50, 50, [_hero("ember_knight", Vector2i(3, 5)), _hero("grove_warden", Vector2i(2, 5))],
		lib.encounters[&"slimes"], 1, list, 1, act)
	for unit in sim.units:
		_clear_defenses(unit)
		unit.crit_chance = 0
		unit.on_hit_effects.clear()
		unit.max_mana = 0
		unit.element = CardData.Element.NEUTRAL
	return sim


## Every relic of the Nature + Mech set in a fight with each class, a merged pair and You. It must
## have a clear text, change the fight, and never break it.
func _test_rule_relics() -> void:
	var by_class := {}
	for card: CardData in lib.cards.values():
		if card.kind == CardData.Kind.HERO and not card.is_totem():
			by_class[[card.unit.unit_class, card.unit.element]] = card
	var encounters := lib.encounters.values().filter(func(e: EncounterData) -> bool: return e.kind == EncounterData.Kind.NORMAL)
	var count := 0
	var plain := {} ## setup -> the fight without a relic, the same for every relic
	for relic: RelicData in lib.relics.values():
		if not relic.effects[0] is RuleRelicEffect:
			continue
		count += int(relic.resource_path.contains("/set/"))
		check(not relic.build_description().contains("{"), "%s fills in its numbers" % relic.id)
		var changed := false
		for setup in 12:
			# A rare trigger (Steam Blast) gets six more teams, of Water and Fire heroes.
			if setup >= 6 and changed:
				break
			var logs: Array = []
			for with_relic in 2:
				if with_relic == 0 and plain.has(setup):
					logs.append(plain[setup])
					continue
				var team: Array = []
				var cards: Array = by_class.values()
				if setup == 4:
					cards = cards.filter(func(c: CardData) -> bool: return c.unit.unit_class == UnitData.UnitClass.WARRIOR)
				if setup == 5:
					cards = cards.filter(func(c: CardData) -> bool: return c.element == CardData.Element.FIRE)
				if setup >= 6:
					cards = cards.filter(func(c: CardData) -> bool: return c.element in [CardData.Element.WATER, CardData.Element.FIRE])
				for i in 5:
					var card: CardData = cards[(setup * 5 + i * 3) % cards.size()]
					var hero := CardInstance.new(card, 2 + setup % 2)
					hero.scars = 2
					hero.origin = card.unit.hero_type as CardInstance.Origin
					if i == 0 and setup % 2 == 0:
						hero.part = cards[(setup * 5 + 7) % cards.size()]
						hero.part_level = hero.level
						hero.origin = CardInstance.Origin.HYBRID
					team.append({"card": hero, "cell": Vector2i(1 + i, [5, 7, 9][card.unit.preferred_zone]) if setup < 3 else Vector2i(2 + i / 2, 6 + i % 2)})
				var active: Array[RelicData] = []
				if with_relic == 1:
					active.append(relic)
				var sim := BattleSim.new(lib.rules, 50, 50, team, encounters[setup % encounters.size()], 6, active, 20 + setup, 2, null, {relic.id: 3})
				for unit in sim.units:
					if unit.team == BattleSim.Team.ENEMY:
						unit.max_hp = maxi(unit.max_hp / 3, 1) # This team plays no cards, and somebody must die.
						unit.hp = unit.max_hp
						unit.attack = int(unit.attack * 0.35) # The same reason: skills need a few turns to show a relic.
				sim.run_to_end()
				check(sim.finished, "%s: the fight ends" % relic.id)
				logs.append([sim.winner, sim.tick, sim.team_stats().map(func(row: Dictionary) -> Array: return [row["damage"], row["taken"]])])
			plain[setup] = logs[0]
			changed = changed or logs[0] != logs[1]
		# The anvil only boosts other relics; Steam Blast needs cards (granted_card_tests); Second Spin waits for your choice (recipe_ui_tests).
		# The relics per element need cards or SKILLs too (gear_relic_tests), Falling Halo needs a Detonate (turns_tests).
		check(changed or relic.id in [&"relic_forgers_anvil", &"second_spin", &"steam_engine_core",
			&"halo_bridge", &"hellmouth", &"path_of_light", &"restless_dead", &"storm_engine", &"verdant_crown", &"eclipse_battery",
			&"endless_fuse", &"falling_halo", &"phoenix_feather", &"storm_conductor", &"tidal_pearl", &"weightless_deck"], "%s changes a fight" % relic.id)
	check(count == 111, "the set has 111 relics")


## Rules that balance some relics: a third of the lifesteal for You, power for the forced merge, block
## at the start, and swapped stats that never get worse.
func _test_relic_balance_rules() -> void:
	var list: Array[RelicData] = [_relic("leeching_edge")]
	var sim := _solo(_you([_plain_gear(2, 0)]), list, 20)
	sim.commander.hp = 20
	sim.units[0].hp = 100000
	_clear_defenses(sim.units[0])
	sim.commander.strength = 0
	sim.deal_damage(sim.commander, sim.units[0], 300)
	var values: Dictionary = _relic("leeching_edge").effects[0].values
	var full: float = 300 * values["steal"] / 100.0
	check(sim.commander.hp > 20 and sim.commander.hp - 20 < full * 0.5, "You get a third of the lifesteal: %d" % (sim.commander.hp - 20))
	var plain := _relic_sim("leeching_edge")
	var fused := _relic_sim("forced_fusion_core")
	check(fused.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER).size() <= 2, "forced fusion fields no extra hero")
	var swapped := _relic_sim("muscle_brain_swap")
	for i in 2:
		check(swapped.units[i].attack == plain.units[i].attack and swapped.units[i].strength > plain.units[i].strength, "the swap keeps attack and adds Strength")
	var shielded := _relic_sim("shield_to_sword_capacitor")
	shielded.start()
	check(shielded.units[0].block > 0, "Shield-to-Sword starts with block")


func _test_trigger_relics() -> void:
	for relic: RelicData in lib.relics.values():
		check(relic.art != null and relic.art.get_width() >= 32, "%s has its own icon" % relic.id)
		check(relic.build_description().length() > 10, "%s: %s" % [relic.id, relic.build_description()])
	var sim := _relic_sim("venom_fang")
	var foe: BattleUnit = sim.units[2]
	foe.max_hp = 9999
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	sim._attack(sim.units[0], foe)
	check(foe.get_status(BattleUnit.Status.POISON) == 6, "first attack poisons once: %d" % foe.get_status(BattleUnit.Status.POISON))
	sim._attack(sim.units[1], foe)
	check(foe.get_status(BattleUnit.Status.POISON) == 12, "every hero has a first attack")
	sim = _relic_sim("venom_fang", 2)
	foe = sim.units[2]
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	check(foe.get_status(BattleUnit.Status.POISON) == 11, "relic effects grow per world")
	sim = _relic_sim("assassins_eye")
	foe = sim.units[2]
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	check(9999 - foe.hp == int(round(sim.units[0].attack * 2.5)), "first attack crits for 250%%: %d" % (9999 - foe.hp))
	var before := foe.hp
	sim._attack(sim.units[0], foe)
	check(before - foe.hp == sim.units[0].attack, "the second attack is normal")
	sim = _relic_sim("burning_hourglass")
	foe = sim.units[2]
	foe.hp = 9999
	sim._attack(sim.units[0], foe)
	check(9999 - foe.hp == sim.units[0].attack + 14, "bonus fire damage early on: %d" % (9999 - foe.hp))
	sim.tick = 51
	before = foe.hp
	sim._attack(sim.units[0], foe)
	check(before - foe.hp == sim.units[0].attack, "no bonus after 5 seconds")
	sim = _relic_sim("aegis_clock")
	for unit in sim.units:
		unit.stun_ticks = 9999
	for i in 49:
		step(sim)
	check(sim.units[0].block == 0, "no shield yet")
	step(sim)
	check(sim.units[0].block == 1 and sim.units[1].block == 1 and sim.commander.block == 1 and sim.units[2].block == 0,
		"after 5 seconds your side gets a shield")
	sim = _relic_sim("thorn_crown")
	sim.start()
	check(sim.units[0].get_status(BattleUnit.Status.THORNS) == 3 and sim.commander.get_status(BattleUnit.Status.THORNS) == 3, "thorns for everyone")
	sim = _relic_sim("angel_wing")
	var hero: BattleUnit = sim.units[0]
	sim.deal_damage(sim.units[2], hero, 9999)
	check(hero.hp == int(round(hero.max_hp * 0.4)), "angel wing saves a hero")
	sim.deal_damage(sim.units[2], hero, 9999)
	check(not hero.is_alive(), "only once per fight")
	sim = _relic_sim("iron_heart")
	hero = sim.units[0]
	sim.lose_hp(hero, hero.max_hp / 2 + 1, "test")
	sim.lose_hp(hero, 1, "test")
	check(hero.block == 1, "iron heart gives block once: %d" % hero.block)
	sim = _relic_sim("powder_keg")
	var chained: int = sim.units[3].hp
	sim.deal_damage(sim.commander, sim.units[2], 99999)
	check(sim.units[3].hp == chained - 24, "a dying enemy explodes")
	sim = _relic_sim("frost_bell")
	sim._attack(sim.units[0], sim.units[2])
	check(sim.units[2].stun_ticks > 0, "first attack stuns")
	sim = _relic_sim("spell_prism")
	sim.units[0].max_mana = 100
	sim.play_spell(CardInstance.new(card("war_cry")))
	check(sim.units[0].mana == GameRules.charge_share(15), "a card gives charge")


## Not pass/fail: win rate of a basic board (4 starting heroes, no spells) per encounter.
## The 40 heroes that get stats and skills from their HeroClassData.
func _relic(id: String) -> RelicData:
	return lib.relics[StringName(id)]


## A plain relic of the given rarity, with a rule when `rule` is set.
func _test_relic(id: String, rarity: CardData.Rarity, rule: bool = false) -> RelicData:
	var relic := RelicData.new()
	relic.id = StringName(id)
	relic.rarity = rarity
	if rule:
		relic.effects.append(RuleRelicEffect.new())
	return relic


func _test_unlimited_relics() -> void:
	var run := _fresh_run()
	var owned: Array[RelicData] = []
	for i in 12:
		var rarity: CardData.Rarity = CardData.Rarity.LEGENDARY if i < 3 else CardData.Rarity.COMMON
		owned.append(_test_relic("many%d" % i, rarity, i < 3))
		check(run.add_relic(owned[i]), "relic %d is gained" % i)
	check(run.relics == owned and run.bonuses() == owned, "every owned relic is active")
	check(not run.add_relic(owned[0]) and run.relics.size() == 12, "duplicates are ignored")
	run.lock_gear()
	var anvil := _relic("relic_forgers_anvil")
	check(run.add_relic(anvil) and run.bonuses().has(anvil), "a relic gained in a fight is active")

	var plain := _test_relic("anvil_common", CardData.Rarity.COMMON, true)
	var effect: RuleRelicEffect = plain.effects[0]
	effect.rule = &"test_rule"
	effect.values = {"amount": 2.0}
	var rules := RelicRules.create([plain, anvil] as Array[RelicData], {}, run.rng)
	check(anvil.effects[0].values == {"boost": 50.0}, "the Anvil only boosts, by half")
	check(rules.val(&"test_rule", "amount") == 3.0, "the Anvil makes Commons stronger")


func _test_relic_growth() -> void:
	var run := _fresh_run()
	var knight := CardInstance.new(card("ember_knight"))
	var archer := CardInstance.new(card("thorn_archer"))
	run.deck.assign([knight, archer])
	run.act = 2
	run.place_hero(knight, Vector2i(3, 5))
	var map_node := MapNode.new()
	map_node.type = MapNode.Type.FIGHT
	map_node.encounter = lib.encounters[&"slimes"]
	run.map.assign([map_node])
	run.current_node = 0
	var relics := {}
	for growth: int in range(1, RuleRelicEffect.Growth.size()):
		var relic := _test_relic("grow%d" % growth, CardData.Rarity.COMMON, true)
		var effect: RuleRelicEffect = relic.effects[0]
		effect.growth = growth as RuleRelicEffect.Growth
		effect.max_stacks = 3
		effect.values = {"fast": 20.0, "slow": 40.0, "gold": 7.0}
		relics[growth] = relic
		run.relics.append(relic)
	var stacks := func(growth: RuleRelicEffect.Growth) -> int: return run.relic_stacks.get(relics[growth].id, 0)
	var win := func(fell: bool, seconds: float = -1.0) -> void:
		var fallen: Array[CardInstance] = []
		if fell:
			fallen.append(archer)
		run.finish_battle("player", 50, fallen, {}, seconds)
	win.call(false)
	check(stacks.call(RuleRelicEffect.Growth.WIN) == 1 and stacks.call(RuleRelicEffect.Growth.WIN_KEEP_ALIVE) == 1
		and stacks.call(RuleRelicEffect.Growth.FLAWLESS) == 1 and stacks.call(RuleRelicEffect.Growth.HARD_WIN) == 0, "growth after a clean win")
	check(stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 0 and stacks.call(RuleRelicEffect.Growth.CHANGED) == 0, "unknown time and first fight give nothing")
	var gold_before: int = run.gold
	win.call(false, 10.0)
	check(stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 1 and run.gold - gold_before == run.last_gold_reward + run.last_interest,
			"a fast win stacks")
	check(run.last_gold_reward >= map_node.encounter.gold_min + 7, "a fast win pays gold")
	for i in 3:
		win.call(false, 10.0)
	check(stacks.call(RuleRelicEffect.Growth.WIN) == 3 and stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 3, "stacks stop at the maximum")
	check(run.last_gold_reward >= map_node.encounter.gold_min + 7, "gold also at max stacks")
	win.call(false, 30.0)
	check(stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 3 and stacks.call(RuleRelicEffect.Growth.CHANGED) == 0, "a medium win and the same team")
	win.call(true, 50.0)
	check(stacks.call(RuleRelicEffect.Growth.WIN_KEEP_ALIVE) == 2 and stacks.call(RuleRelicEffect.Growth.FLAWLESS) == 1
		and stacks.call(RuleRelicEffect.Growth.HARD_WIN) == 1 and stacks.call(RuleRelicEffect.Growth.FAST_WIN) == 2, "growth after a hero fell")
	run.move_hero(Vector2i(3, 5), Vector2i(2, 6))
	knight.level = 2
	win.call(false)
	check(stacks.call(RuleRelicEffect.Growth.CHANGED) == 0, "position and level don't change the team")
	run.place_hero(archer, Vector2i(3, 9))
	win.call(true) # The new hero falls: the team at the start counts.
	check(stacks.call(RuleRelicEffect.Growth.CHANGED) == 1, "a new hero changes the team")
	run.you.items.append(CardInstance.new(card("fire_nova")))
	win.call(false)
	check(stacks.call(RuleRelicEffect.Growth.CHANGED) == 2, "a new skill changes the team")
	var kept: int = stacks.call(RuleRelicEffect.Growth.WIN)
	run.relic_stacks[relics[RuleRelicEffect.Growth.WIN].id] = 1
	run.relics.erase(relics[RuleRelicEffect.Growth.WIN])
	win.call(false)
	check(kept == 3 and stacks.call(RuleRelicEffect.Growth.WIN) == 1, "only owned relics grow")

	run = _fresh_run()
	run.deck.assign([knight, archer])
	run.map.assign([map_node])
	run.current_node = 0
	run.finish_battle("player", 50, [] as Array[CardInstance], {knight: 0.9})
	check(knight.scars == 0, "no scar without Veteran's Scar")
	run.add_relic(_relic("veterans_scar"))
	run.finish_battle("player", 50, [] as Array[CardInstance], {knight: 0.9, archer: 0.5})
	check(knight.scars == 1 and archer.scars == 0, "a scar below the HP limit")
	for i in 9:
		run.finish_battle("player", 50, [] as Array[CardInstance], {knight: 0.9})
	check(knight.scars == 5, "scars are capped")
	knight.origin = CardInstance.Origin.NATURE
	archer.origin = CardInstance.Origin.MECH
	run.merges_left = 9
	check(run.merge_preview(archer, knight).scars == 5, "the preview keeps the most scars")
	run.merge_heroes(archer, knight)
	check(archer.scars == 5, "a merge keeps the most scars")
	run.pending_level_ups.clear()
	run.map.clear()
	run.current_node = -1


func _test_relic_offers() -> void:
	var run := _fresh_run()
	run.rng.seed = 11
	var all: int = lib.relics.size()
	var needs := func(relic: RelicData) -> bool:
		return relic.needs_heroes or relic.effects.any(func(e: RelicEffect) -> bool: return e is RuleRelicEffect and e.needs != "")
	var none: Array[RelicData] = run.random_relics(all)
	check(not none.is_empty() and not none.any(needs), "without heroes no relics that need them")
	var knight := CardInstance.new(card("ember_knight"))
	run.deck.assign([knight])
	var offered: Array[RelicData] = run.random_relics(all)
	var fitting := 0
	var wrong := 0
	for relic: RelicData in lib.relics.values():
		for effect in relic.effects:
			if effect is RuleRelicEffect and effect.needs != "":
				var fits: bool = Array(effect.needs.split("|")).any(func(who: String) -> bool: return not who.begins_with("cards:") and RelicRules.fits(knight, who))
				fitting += int(fits)
				wrong += int(offered.has(relic) != fits)
	check(fitting > 0 and wrong == 0, "needs follows your heroes (%d fit, %d wrong)" % [fitting, wrong])
	var ids := {}
	for relic in offered:
		ids[relic.id] = true
	check(ids.size() == offered.size(), "no doubles")
	run.add_relic(offered[0])
	run.add_relic(offered[1])
	var rest: Array[RelicData] = run.random_relics(all)
	check(rest.size() == offered.size() - 2 and not rest.has(offered[0]) and not rest.has(offered[1]), "owned relics are not offered")

	run = _fresh_run()
	run.deck.assign([knight])
	run.rng.seed = 5
	var tiers := {}
	for i in 4000:
		var rarity: int = run.random_relics(1)[0].rarity
		rarity = CardData.Rarity.COMMON if rarity == CardData.Rarity.UNCOMMON else rarity
		tiers[rarity] = tiers.get(rarity, 0) + 1
	for tier: int in [CardData.Rarity.COMMON, CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]:
		var share: float = tiers.get(tier, 0) / 40.0
		check(absf(share - lib.rules.relic_rarity_weights[tier]) < 3.0, "rarity %d drawn %.1f%%" % [tier, share])

	# Previews pass stacks, and a hero on the board is seen next to the others.
	var archer := CardInstance.new(card("thorn_archer"))
	run.deck.assign([knight, archer])
	run.act = 2
	run.place_hero(knight, Vector2i(3, 5))
	run.place_hero(archer, Vector2i(3, 6))
	var relic := _test_relic("preview", CardData.Rarity.COMMON, true)
	var effect: RuleRelicEffect = relic.effects[0]
	effect.values = {"str": 10.0, "crit": 10.0}
	effect.mods = [{"who": "all", "when": "grow", "stat": "str", "value": "str"}, {"who": "alone", "when": "always", "stat": "crit", "value": "crit"}]
	var strength: int = run.preview_unit(knight).strength
	var crit: int = run.preview_unit(knight).crit_chance
	run.add_relic(relic)
	run.relic_stacks[relic.id] = 2
	check(run.preview_unit(knight).strength == strength + 20, "previews use stacks")
	check(run.preview_unit(knight).crit_chance == crit, "a hero with a neighbour is not alone")
	run.bench_hero(archer)
	check(run.preview_unit(knight).crit_chance == crit + 10, "a hero without neighbours is alone")
	for x in 6:
		var other := CardInstance.new(card("ember_knight"))
		run.deck.append(other)
		run.place_hero(other, Vector2i(x, 9))
	check(run.preview_unit(knight).card == knight, "preview returns the asked hero on a full board")


## Heroes, combat cards and gear keep their share, combat cards are drawn by rarity.
func _test_spell_offers() -> void:
	var run := _fresh_run()
	var db_lib: ContentLibrary = root.get_node("CardDB").library
	var fakes: Array[StringName] = []
	for i in 120:
		var fake := CardData.new()
		fake.id = StringName("fake_spell_%d" % i)
		fake.display_name = "Fake %d" % i
		fake.kind = CardData.Kind.SPELL
		fake.rarity = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE,
			CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY][i % 5]
		db_lib.cards[fake.id] = fake
		fakes.append(fake.id)
	var owned: CardData = db_lib.cards[&"fake_spell_4"] # A Legendary.
	run.deck.assign([CardInstance.new(owned)])
	run.rng.seed = 7
	var heroes := 0
	var combat := 0
	var gear := 0
	var known := 0
	var tiers := {}
	for i in 6000:
		var offer: CardData = run.random_cards(1)[0]
		heroes += int(offer.kind == CardData.Kind.HERO)
		gear += int(offer.is_gear())
		if offer.is_castable():
			combat += 1
			if offer == owned:
				known += 1
				continue
			var tier: int = run._rarity_tier(offer.rarity)
			tiers[tier] = tiers.get(tier, 0) + 1
	check(absf(heroes / 6000.0 - lib.rules.hero_offer_share) < 0.03, "hero share of offers %d/6000" % heroes)
	check(absf(combat / float(combat + gear) - lib.rules.spell_offer_share) < 0.03, "combat card share %d, gear %d" % [combat, gear])
	check(absf(known / float(combat) - lib.rules.known_spell_share) < 0.04, "owned spell share %d/%d" % [known, combat])
	for tier: int in [CardData.Rarity.COMMON, CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]:
		var share: float = tiers.get(tier, 0) * 100.0 / (combat - known)
		check(absf(share - lib.rules.card_rarity_weights[tier]) < 4.0, "card rarity %d drawn %.1f%%" % [tier, share])
	run.rng.seed = 21
	var first: Array[CardData] = run.random_cards(8)
	run.rng.seed = 21
	check(run.random_cards(8) == first, "card offers follow the run seed")
	run.rng.seed = 33
	var shop: Dictionary = run.shop_offers()
	run.rng.seed = 33
	check(run.shop_offers() == shop, "shop offers follow the run seed")
	for i in 200:
		shop = run.shop_offers()
		var all: Array = shop["heroes"] + shop["gear"] + shop["cards"]
		check(shop["heroes"].size() == lib.rules.shop_heroes and shop["gear"].size() == lib.rules.shop_gear \
				and shop["cards"].size() == lib.rules.shop_cards, "shop offers per kind")
		check(shop["heroes"].all(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO) \
				and shop["gear"].all(func(c: CardData) -> bool: return c.is_gear()) \
				and shop["cards"].all(func(c: CardData) -> bool: return c.is_castable()), "shop sections hold their kind")
		check(all.all(func(c: CardData) -> bool: return all.count(c) == 1), "shop offers have no duplicates")
	for id in fakes:
		db_lib.cards.erase(id)
	run.deck.clear()


## Reroll, interest and surprise pack.
func _test_shop_services() -> void:
	var run := _fresh_run()
	var shop_node := MapNode.new()
	shop_node.type = MapNode.Type.SHOP
	var fight_node := MapNode.new()
	fight_node.index = 1
	fight_node.type = MapNode.Type.FIGHT
	fight_node.encounter = lib.encounters[&"slimes"]
	run.map.assign([shop_node, fight_node])
	run.shop_rerolls = 0
	run.enter_node(0)
	var base: int = lib.rules.reroll_price
	var step: int = lib.rules.reroll_price_step
	run.gold = base * 2 + step
	check(run.reroll_price() == base and run.reroll_shop() and run.reroll_price() == base + step, "a reroll raises the price")
	check(run.reroll_shop() and run.gold == 0 and run.shop_rerolls == 2, "each reroll is paid")
	run.gold = run.reroll_price() - 1
	check(not run.reroll_shop() and run.shop_rerolls == 2 and run.gold == run.reroll_price() - 1, "no reroll without the gold")
	run.enter_node(0)
	check(run.reroll_price() == base, "the reroll price resets at the next node")

	run.rng.seed = 41
	var shop: Dictionary = run.shop_offers()
	var relics: Array[RelicData] = run.random_relics(lib.rules.shop_relics)
	var repeats := 0
	var short := 0
	for i in 100:
		var shown: Array[CardData] = []
		shown.assign(shop["heroes"] + shop["gear"] + shop["cards"])
		shop = run.shop_offers(shown)
		var next_relics: Array[RelicData] = run.random_relics(lib.rules.shop_relics, relics)
		repeats += int((shop["heroes"] + shop["gear"] + shop["cards"]).any(func(c: CardData) -> bool: return shown.has(c)))
		repeats += int(next_relics.any(func(r: RelicData) -> bool: return relics.has(r)))
		short += int(shop["heroes"].size() != lib.rules.shop_heroes or shop["gear"].size() != lib.rules.shop_gear
				or shop["cards"].size() != lib.rules.shop_cards or next_relics.size() != lib.rules.shop_relics)
		relics = next_relics
	check(repeats == 0 and short == 0, "a reroll shows new offers (%d repeats, %d short)" % [repeats, short])
	var everything: Array[CardData] = []
	everything.assign(root.get_node("CardDB").reward_pool())
	shop = run.shop_offers(everything)
	check(shop["heroes"].size() == lib.rules.shop_heroes and shop["cards"].size() == lib.rules.shop_cards,
			"shown cards fill a short section")
	var all_relics: Array[RelicData] = run.random_relics(lib.relics.size())
	check(run.random_relics(lib.relics.size(), all_relics.slice(1)).size() == all_relics.size(), "shown relics fill up")

	for pair: Array in [[0, 0], [9, 0], [10, 1], [99, 9], [100, 10], [500, 10]]:
		run.gold = pair[0]
		check(run.interest() == pair[1], "interest on %d gold" % pair[0])
	run.current_node = 1
	run.gold = 99
	run.finish_battle("player", 50)
	check(run.last_interest == 9 and run.gold == 99 + 9 + run.last_gold_reward, "interest on the gold before the reward")

	for kind: StringName in [&"heroes", &"cards"]:
		run.gold = lib.rules.pack_price
		var pack: Array[CardData] = run.open_pack(kind)
		check(run.gold == 0 and pack.size() == lib.rules.pack_options, "the %s pack is paid" % kind)
		check(pack.all(func(c: CardData) -> bool: return pack.count(c) == 1 and run.can_acquire(c) \
				and (c.kind == CardData.Kind.HERO if kind == &"heroes" else c.is_castable())), "the %s pack holds its kind" % kind)
		run.gold = lib.rules.pack_price - 1
		check(run.open_pack(kind).is_empty() and run.gold == lib.rules.pack_price - 1, "no %s pack without the gold" % kind)
	# Charms and recipe pages share one place in the shop: whichever is switched on.
	run.player_class = lib.classes[&"warrior"] # Recipes are per Player.
	var had: Array = [lib.rules.charms_enabled, lib.rules.recipes_enabled]
	for charms_on: bool in [true, false]:
		lib.rules.charms_enabled = charms_on
		lib.rules.recipes_enabled = not charms_on
		var kinds := {}
		for i in 50:
			var sold: Array[StringName] = run.shop_packs()
			check(sold.size() == 2 and sold[0] != sold[1], "two different packs in a shop")
			for kind: StringName in sold:
				kinds[kind] = true
		check(kinds.size() == 6 and ["heroes", "cards", "element", "combo", "gear"].all(
				func(kind: String) -> bool: return kinds.has(StringName(kind)))
				and kinds.has(&"charms" if charms_on else &"recipes"), "shops sell all packs")
	lib.rules.charms_enabled = had[0]
	lib.rules.recipes_enabled = had[1]
	run.player_class = null
	run.map.clear()
	run.current_node = -1
	run.gold = 0


## Charms in the run: offers, seats, shop pack, start Mult and the autosave.
func _test_run_charms() -> void:
	var had_charms_enabled: bool = lib.rules.charms_enabled
	lib.rules.charms_enabled = true
	var had_recipes_enabled: bool = lib.rules.recipes_enabled
	lib.rules.recipes_enabled = false
	var run := _fresh_run()
	var db: Node = root.get_node("CardDB")
	var all: Array[CharmData] = db.all_charms()
	check(all.size() == 29 and db.library.charms[&"coin"].per_amount == 50, "charms are loaded")

	run.start_run(lib.classes[&"warrior"], 5)
	var offer: Array[CharmData] = run.charm_offer.duplicate()
	check(offer.size() == 3 and offer.all(func(c: CharmData) -> bool: return c.rarity == CardData.Rarity.COMMON \
			and offer.count(c) == 1 and c.for_class in [&"", &"warrior"]), "a run starts with 3 Commons to choose from")
	var rolls: int = run.rng.state
	run.start_run(lib.classes[&"warrior"], 5)
	check(run.charm_offer == offer and run.rng.state == rolls, "the start offer follows the seed")
	run._offer_start_charms()
	check(run.rng.state == rolls and run.rng.seed == 5, "and leaves the run rng alone")
	check(not run.take_charm_offer(3) and run.take_charm_offer(1) and run.charms == [offer[1]] and run.charm_offer.is_empty(), "take one")

	run = _fresh_run()
	run.player_class = lib.classes[&"mage"]
	var mage: Array[CharmData] = run.random_charms(all.size())
	check(mage.any(func(c: CharmData) -> bool: return c.for_class == &"mage")
			and mage.all(func(c: CharmData) -> bool: return c.for_class != &"warrior" and not c.needs_heroes), "mage charms")
	run.player_class = lib.classes[&"warrior"]
	check(not run.random_charms(all.size()).any(func(c: CharmData) -> bool: return c.needs_heroes), "without heroes none that need them")
	var knight := CardInstance.new(card("ember_knight"))
	run.deck.assign([knight])
	check(run.random_charms(all.size()).any(func(c: CharmData) -> bool: return c.needs_heroes), "with heroes they are offered")

	check(run.random_charms(all.size()).any(func(c: CharmData) -> bool: return c.rarity == CardData.Rarity.EPIC)
			and not run.random_charms(all.size(), CardData.Rarity.EPIC).any(
					func(c: CharmData) -> bool: return c.rarity == CardData.Rarity.LEGENDARY), "Epic ranks below Legendary")

	var seats: int = lib.rules.charm_seats
	for i in seats:
		check(run.add_charm(all[i]), "a free seat takes a charm")
	check(not run.add_charm(all[seats]) and not run.add_charm(all[0], 1) and run.charms.size() == seats, "full, and no doubles")
	check(run.add_charm(all[seats], 2) and run.charms[2] == all[seats] and run.charms.size() == seats, "replace a seat")
	check(not run.random_charms(all.size()).any(func(c: CharmData) -> bool: return run.charms.has(c)), "owned charms are not offered")
	var order: Array[CharmData] = run.charms.duplicate()
	run.move_charm(0, seats - 1)
	check(run.charms[seats - 1] == order[0] and run.charms[0] == order[1], "move a charm")
	run.charm_offer.assign([all[seats + 1]])
	check(not run.take_charm_offer(0) and run.charm_offer.size() == 1, "a full bar keeps the offer")
	var purse: int = run.gold
	check(run.skip_charm_offer() == lib.rules.charm_skip_gold and run.gold == purse + lib.rules.charm_skip_gold
			and run.charm_offer.is_empty(), "skipping with full seats pays gold")
	run.charms.pop_back()
	check(run.skip_charm_offer() == 0 and run.gold == purse + lib.rules.charm_skip_gold, "with a free seat it pays nothing")

	run.charms.assign([db.library.charms[&"coin"], db.library.charms[&"vanguard"]])
	run.gold = 100
	var mult: Dictionary = run.start_mult()
	check(mult["value"] == 1.0 and mult["active"] == [true, false], "start Mult of an empty board")
	run.act = 3 # Three hero slots.
	for x in 3:
		var hero := knight if x == 0 else CardInstance.new(card("ember_knight"))
		if x > 0:
			run.deck.append(hero)
		run.place_hero(hero, Vector2i(x + 2, BattleSim.PLAYER_FIRST_ROW))
	run.act = 1
	mult = run.start_mult()
	check(mult["value"] == 1.0 and mult["active"] == [true, true], "start Mult follows the board")

	var node := MapNode.new()
	node.type = MapNode.Type.FIGHT
	node.encounter = lib.encounters[&"slimes"]
	run.map.assign([node])
	run.current_node = 0
	for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
		node.type = type
		run.charm_offer.clear()
		run.finish_battle("player", 50)
		check(run.charm_offer.size() == (0 if type == MapNode.Type.FIGHT else 3), "charm offer after node type %d" % type)
	check(run.bosses_beaten == 1 and run.charm_context() == {"gold": run.gold, "bosses": 1}, "bosses are counted")

	run.charms.clear()
	run.gold = lib.rules.pack_price
	check(run.open_pack(&"charms").is_empty() and run.gold == lib.rules.pack_price, "open_pack leaves charm packs alone")
	var pack: Array[CharmData] = run.open_charm_pack()
	check(run.gold == 0 and pack.size() == lib.rules.pack_options, "the charm pack is paid")
	check(run.open_charm_pack().is_empty(), "no charm pack without the gold")
	run.charms.assign(run.random_charms(all.size()).slice(2))
	run.gold = lib.rules.pack_price
	check(run.open_charm_pack().is_empty() and run.gold == lib.rules.pack_price, "no charm pack when too few are left")
	for i in 30:
		check(not run.shop_packs().has(&"charms"), "and the shop does not sell one")

	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var real_path: String = saver.file_path
	saver.file_path = "user://test_charms.json"
	run.start_run(lib.classes[&"warrior"], 5)
	run.add_charm(db.library.charms[&"spark"])
	run.add_charm(db.library.charms[&"coin"])
	run.bosses_beaten = 2
	var saved: Array = [run.charms.duplicate(), run.charm_offer.duplicate()]
	saver.checkpoint("map")
	run.charms.clear()
	run.charm_offer.clear()
	run.bosses_beaten = 0
	check(saver.resume() == "map" and [run.charms, run.charm_offer] == saved and run.bosses_beaten == 2, "charms are saved")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(saver.file_path))
	for key: String in ["charms", "charm_offer", "bosses_beaten"]:
		data["state"].erase(key)
	FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(JSON.stringify(data))
	check(saver.resume() == "map" and run.charms.is_empty() and run.charm_offer.is_empty() and run.bosses_beaten == 0, "old saves load")
	saver.clear()
	saver.file_path = real_path
	run.end_run(false)
	run.deck.clear()
	run.board.clear()
	run.charms.clear()
	run.charm_offer.clear()
	lib.rules.charms_enabled = had_charms_enabled
	lib.rules.recipes_enabled = had_recipes_enabled


## The UI scripts use the autoloads, so they are loaded at run time.
func _press(node: Node, child: String) -> bool:
	var button := node.find_child(child, true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true


func _test_relic_screen() -> void:
	await process_frame # Before the first frame nodes are not in the tree.
	var run := _fresh_run()
	var host := Control.new()
	root.add_child(host)
	var bar: Control = load("res://scripts/ui/relic_bar.gd").new()
	bar.size = Vector2(600, 34)
	bar.call("setup", host)
	host.add_child(bar)
	check(bar.get_child_count() == 0, "no relics: nothing in the header")
	var a := _test_relic("ui_a", CardData.Rarity.COMMON)
	var b := _test_relic("ui_b", CardData.Rarity.RARE)
	run.add_relic(a)
	run.add_relic(b)
	check(bar.find_child("Relic_ui_a", true, false) != null and bar.find_child("Relic_ui_b", true, false) != null, "the header follows")
	var popup: Node = load("res://scripts/ui/relic_list.gd").call("open", host)
	check(popup.find_child("Tile_ui_a", true, false) != null and popup.get("_name").text == a.display_name, "the first relic is explained at once")
	_press(popup, "Tile_ui_b")
	check(popup.get("_selected") == b, "a click selects")
	run.add_relic(_test_relic("ui_c", CardData.Rarity.EPIC))
	check(popup.find_child("Tile_ui_c", true, false) != null, "the popup follows")
	host.free()


func _header_texts(node: Node, texts: PackedStringArray) -> PackedStringArray:
	for child in node.get_children():
		if child is Label or child is Button:
			texts.append(child.text)
		_header_texts(child, texts)
	return texts


func _test_run_header() -> void:
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	run.relics.clear()
	run.afflictions.assign([lib.afflictions[&"open_wound"]])
	for count: int in [0, 25, 60]:
		run.relics.assign(lib.relics.values().slice(0, count))
		for keep_free: float in [0.0, 200.0]:
			var host := Control.new()
			host.size = Vector2(1280, 720)
			root.add_child(host)
			var bar: HBoxContainer = ui.run_header(host, keep_free)
			await process_frame
			await process_frame
			var texts := _header_texts(bar, [])
			var all := " ".join(texts)
			check(not all.contains("Cards") and not all.contains("Relics") and not all.contains("HP") and not all.contains("Gold") and not all.contains("Warrior"),
				"the header has no words for its numbers: " + all)
			check(texts.has("%d/%d" % [run.hp, run.max_hp]) and texts.has(str(run.gold)), "HP and gold: " + all)
			check(bar.get_node("Hp").tooltip_text.contains(run.player_class.passive_text()), "the class passive is in the heart's tooltip")
			check(bar.get_node("Curses").tooltip_text.contains(lib.afflictions[&"open_wound"].display_name), "curses are named in the tooltip")
			var shown := 0
			var right := 0.0
			for relic: RelicData in run.relics:
				var icon := bar.find_child("Relic_%s" % relic.id, true, false) as Control
				if icon != null:
					shown += 1
					right = maxf(right, icon.get_global_rect().end.x)
			var more := bar.find_child("MoreRelics", true, false) as Button
			if more != null:
				right = more.get_global_rect().end.x
			check(right <= 1280 - 16 - keep_free and bar.get_global_rect().end.x <= 1280 - 16 - keep_free + 0.5, "%d relics fit in the bar: %d" % [count, int(right)])
			check(shown == count or (more != null and more.text == "+%d" % (count - shown)), "%d relics are all reachable" % count)
			check(count != 25 or keep_free > 0.0 or shown == 25, "25 relics all show on a screen without buttons")
			host.free()
	run.relics.clear()
	run.afflictions.clear()


func _test_merge_morph() -> void:
	var popup_script: GDScript = load("res://scripts/ui/merge_popup.gd")
	var morph_script: GDScript = load("res://scripts/ui/merge_morph.gd")
	var run := _fresh_run()
	run.you = _you([])
	var pairs := [["mosswarden", "aegis_01"], ["frostfern", "voltstrider"], ["fire_nova", "test_spike"]]
	for pair: Array in pairs:
		var keep := CardInstance.new(card(pair[0]))
		var other := CardInstance.new(card(pair[1]))
		if keep.data.kind == CardData.Kind.HERO:
			keep.origin = CardInstance.Origin.NATURE
			other.origin = CardInstance.Origin.MECH
		run.deck.assign([keep, other])
		run.merges_left = 9
		check(run.merge_preview(keep, other) != null, "%s can be merged" % pair[0])
		var popup: Control = popup_script.new().setup(keep, other)
		root.add_child(popup)
		var morph: Control = popup.find_child("MergeMorph", false, false)
		check(morph != null and morph.get_index() == 1, "%s: the morph lies between the shade and the panel" % pair[0])
		check(morph.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the morph lets the mouse through")
		for at: float in [0.0, morph_script.CHARGE_END, morph_script.DASH_END, morph_script.FUSION_END, morph_script.REVEAL_END,
				morph_script.HOLD_END, morph_script.LOOP, morph_script.LOOP + 2.0]:
			for edge: float in [-0.01, 0.0, 0.01]:
				morph.seek(maxf(at + edge, 0.0))
		morph.seek(1.0)
		check(morph.source_nodes.all(func(n: Node2D) -> bool: return n.visible) and not morph.result_node.visible, "%s: the sources charge" % pair[0])
		morph.seek(6.0)
		check(morph.source_nodes.all(func(n: Node2D) -> bool: return not n.visible) and morph.result_node.visible, "%s: the hold shows the result" % pair[0])
		var sources: Array = morph.source_nodes.duplicate()
		var result: Node2D = morph.result_node
		popup._keep(other)
		await process_frame
		check(popup.find_child("MergeMorph", false, false) == morph and morph.get_index() == 1, "%s: choosing keeps the morph" % pair[0])
		check(morph.source_nodes == sources and morph.result_node != result and morph.time >= 6.0, "only the result is swapped, the clock runs on")
		popup.hide()
		check(not morph.is_processing(), "a hidden morph stands still")
		popup.queue_free()
		await process_frame
		check(not is_instance_valid(morph), "the morph is freed with the popup")


func _test_merge_popup() -> void:
	var popup: GDScript = load("res://scripts/ui/merge_popup.gd")
	var run := _fresh_run()
	run.you = _you([])
	var keep := CardInstance.new(card("emberroot"))
	keep.origin = CardInstance.Origin.NATURE
	var mech: Array = _class_heroes().filter(func(c: CardData) -> bool: return c.unit.hero_type == UnitData.HeroType.MECH)
	var other := CardInstance.new(mech[0])
	other.origin = CardInstance.Origin.MECH
	other.perks.append(lib.perks[&"toughness"])
	run.deck.assign([keep, other])
	run.act = 2
	run.place_hero(keep, Vector2i(3, 5))
	run.place_hero(other, Vector2i(4, 5))
	for levels: Array in [[1, 1], [2, 2], [4, 4], [1, 3]]:
		keep.level = levels[0]
		other.level = levels[1]
		var before: BattleUnit = run.preview_unit(keep)
		run.merges_left = 9
		var preview: CardInstance = run.merge_preview(keep, other)
		var rows := {}
		for row: Dictionary in popup.stat_changes(keep, other):
			rows[row["id"]] = row
		var lost: Array = popup.losses(keep, other)
		var gained: Array = popup.gains(keep, other)
		check(rows["heart"]["old"] == str(before.max_hp) and rows["sword"]["old"] == str(before.attack), "old stats are those of the hero panel")
		check(rows["level"]["new"] == str(preview.level) and rows["slot"]["new"] == str(preview.item_slots()), "level and slots from the preview")
		for id: String in ["level", "heart", "sword", "block", "skill", "slot"]:
			check(rows.has(id) and not rows[id]["minor"], "%s always has a row" % id)
		var kinds: Array = lost.map(func(i: Dictionary) -> String: return i["kind"])
		check(kinds.has("hero") and kinds.has("board"), "the other hero and its place are lost")
		check(kinds.has("slots") == (preview.item_slots() < keep.item_slots() + other.item_slots()), "team slots at level %s" % [levels])
		check(gained.any(func(i: Dictionary) -> bool: return i["kind"] == "perk"), "the other's perks come along")
		check(not gained.any(func(i: Dictionary) -> bool: return i["kind"] == "pick"), "no perk pick next to a fusion skill")
		if levels == [2, 2]:
			run.merge_heroes(keep, other)
			run.pending_level_ups.clear()
			var after: BattleUnit = run.preview_unit(keep)
			check(rows["heart"]["new"] == str(after.max_hp) and rows["sword"]["new"] == str(after.attack), "the merge gives the promised stats")
			var numbers := func(u: BattleUnit) -> Dictionary: return {"crit": u.crit_chance, "up": u.strength_total(),
				"block": int(u.start_block + 0.001)}
			for id: String in ["crit", "up", "block"]:
				check(int(signf(numbers.call(after)[id] - numbers.call(before)[id])) == (rows[id]["better"] if rows.has(id) else 0), "%s gets better or worse as shown" % id)
			keep.part = null
			keep.origin = CardInstance.Origin.NATURE
			keep.perks.clear()
			run.deck.assign([keep, other])
			run.place_hero(other, Vector2i(4, 5))
	run.unplace_hero(other) if run.has_method(&"unplace_hero") else run.board.erase(Vector2i(4, 5))
	check(not popup.losses(keep, other).any(func(i: Dictionary) -> bool: return i["kind"] == "board"), "a bench hero has no place to lose")

	var nova := CardInstance.new(card("fire_nova"))
	var spike := CardInstance.new(card("test_spike"))
	var edge := CardInstance.new(card("flame_edge"))
	run.board.clear()
	run.deck.assign([nova, spike, edge])
	var fused: Array = popup.skill_changes(nova, spike)
	check(fused.size() == 1 and fused[0]["old"].size() == 2 and fused[0]["new"][0]["text"].contains("Magma Eruption"), "two skills become their combo")
	check(fused[0]["new"][0]["text"].contains(run.merge_preview(nova, spike).fused_combo().build_description(2)), "the combo has the numbers of the preview")
	check(popup.losses(nova, spike).is_empty() and popup.losses(nova, edge).is_empty(), "a fuse loses no skill")
	var both: Array = popup.skill_changes(nova, edge)
	check(both.size() == 2 and both.all(func(c: Dictionary) -> bool: return c["state"] == "change"), "without a combo both skills stay, a level higher")
	check(both[1]["new"][0]["text"].contains(edge.data.build_description(2)), "the second skill gets the new level too")
	run.deck.clear()

	# The popup itself builds, and clicking the other portrait swaps who stays.
	var a := CardInstance.new(card("emberroot"))
	a.origin = CardInstance.Origin.NATURE
	var b := CardInstance.new(mech[0])
	b.origin = CardInstance.Origin.MECH
	run.deck.assign([a, b])
	var view: Control = popup.new().setup(a, b)
	root.add_child(view)
	view.call("_keep", b)
	check(view.get("keep") == b and view.get("other") == a, "the clicked hero stays")
	view.free()
	run.deck.clear()


func _test_merge_choice() -> void:
	var popup_script: GDScript = load("res://scripts/ui/merge_popup.gd")
	var team_script: GDScript = load("res://scripts/ui/team_panel.gd")
	var run := _fresh_run()
	run.you = _you([])
	run.merges_left = 9
	# A fusion skill and three choices, five choices at level 3, and a hero without one.
	for case: Array in [["mosswarden", "aegis_01", 1], ["raincaller", "hydra_drive", 2], ["frostfern", "voltstrider", 3]]:
		var keep := CardInstance.new(card(case[0]), case[2])
		keep.origin = CardInstance.Origin.NATURE
		var other := CardInstance.new(card(case[1]), case[2])
		other.origin = CardInstance.Origin.MECH
		run.deck.assign([keep, other])
		var fusion: FusionSkillData = root.get_node("CardDB").fusion_of(keep.data.unit)
		var team: Control = team_script.new()
		root.add_child(team)
		team.request_merge(keep, other)
		var popup: Control = team.get_children().filter(func(c: Node) -> bool: return c.get_script() == popup_script)[0]
		for frame in 3:
			await process_frame
		var panel: Control = popup.find_children("*", "PanelContainer", true, false)[0]
		check(panel.size.x <= popup_script.MAX_WIDTH and panel.size.y <= 720.0 and absf(panel.get_global_rect().get_center().x - 640.0) < 2.0,
			"%s: the popup is narrow and centered (%s)" % [case[0], panel.size])
		check((popup.find_child("Fusion", true, false) != null) == (fusion != null), "%s: the new skill only when there is one" % case[0])
		run.merges_left = 9
		var level: int = run.merge_preview(keep, other).level
		var options: Array = popup.find_children("Option*", "Button", true, false)
		check(options.size() == HeroSkill.choices(level).size() and options.all(func(b: Button) -> bool: return b.get_meta(&"picked")),
			"%s: gets every skill of level %d" % [case[0], level])
		check(popup.find_children("Detonate*", "Button", true, false).size() == 3, "three Detonates to choose from")
		var wanted: int = HeroSkill.choices(level)[-1]
		(popup.find_child("Option%d" % wanted, true, false) as Button).pressed.emit()
		(popup.find_child("Detonate14", true, false) as Button).pressed.emit()
		await process_frame
		(popup.find_child("Confirm", true, false) as Button).pressed.emit()
		check(keep.part == other.data and not keep.active_skills(true).has(wanted) and keep.active_skills(true).size() == options.size() - 1
			and keep.active_skills(false)[0] == 14, "%s: the choices reach the hero" % case[0])
		run.pending_level_ups.clear()
		for child in team.get_children():
			if child.get_script().resource_path.ends_with("level_up_picker.gd"):
				child.free()
		team.free()
		run.deck.clear()


func _test_fusion_fx() -> void:
	var board: Control = load("res://scripts/ui/board_view.gd").new()
	var fx: Node = load("res://scripts/ui/fusion_fx.gd").new().setup(board, {})
	root.add_child(board)
	root.add_child(fx)
	for id: String in ["briarwyn", "emberroot", "solpetal", "mosswarden", "wildspark", "raincaller", "aegis_01", "pyroclast", "nullwing"]:
		fx.handle({"type": "fusion", "unit": "u", "id": id, "name": id, "element": CardData.Element.FIRE,
			"part_element": CardData.Element.WATER, "targets": ["u"], "cells": [Vector2i(1, 2), Vector2i(2, 2)], "seconds": 4.0})
	for kind: String in ["thorns", "fire", "rain"]:
		fx.handle({"type": "zone", "id": kind, "kind": kind, "cells": [Vector2i(1, 2)], "seconds": 4.0, "team": 0})
	fx.handle({"type": "perk", "unit": "u", "rule": "echo"})
	fx.advance(10.0)
	check(fx.busy(), "zones and lasting fusion skills stay until the sim ends them")
	for kind: String in ["thorns", "fire", "rain"]:
		fx.handle({"type": "zone_end", "id": kind})
	for id: String in ["briarwyn", "emberroot", "solpetal", "mosswarden", "wildspark", "raincaller", "aegis_01", "pyroclast", "nullwing"]:
		fx.handle({"type": "fusion_end", "unit": "u", "id": id})
	check(not fx.busy(), "and then nothing is left")
	fx.handle({"type": "perk", "unit": "u", "rule": "reaper"})
	fx.clear()
	check(not fx.busy(), "a cleared fight leaves nothing")
	fx.free()
	board.free()


func _test_effect_icons() -> void:
	var icons: GDScript = load("res://scripts/ui/effect_icons.gd")
	# Every number of the sentence is in the short form too.
	for hero_card: CardData in _class_heroes():
		for index in HeroSkill.TEMPLATES.size():
			var unit := hero_card.unit
			var short := " ".join(icons.of_hero_skill(unit, index, 2).map(func(p: Dictionary) -> String: return p["text"]))
			var full := HeroSkill.describe(unit, index, 2, unit.skill_power_at(2)).replace(" for %s" % GameRules.duration_text(HeroSkill.BUFF_TURNS), "")
			for found in RegEx.create_from_string("\\d+").search_all(full):
				check(short.contains(found.get_string()), "%s skill %d: %s | %s" % [unit.id, index, short, full])
	for combo: SkillComboData in lib.combos.values() if lib.combos is Dictionary else lib.combos:
		check(icons.of_effects(combo.effects, 1, combo.element_a).size() == combo.effects.size(), "%s in icons" % combo.id)
	for skill: CardData in lib.cards.values():
		if skill.kind == CardData.Kind.SKILL:
			check(not icons.of_skill_card(skill, 1).is_empty(), "%s in icons" % skill.id)


## Every term is explained from Terms, with an icon that exists.
func _test_term_list() -> void:
	var terms: GDScript = load("res://scripts/ui/term_list.gd")
	check(terms.found("Gain 20 Strength, then Weak and stunned.") == ["Strength", "Weak", "Stun"], "terms in a text")
	check(terms.found("More power and multiple hits").is_empty(), "plain words are no terms")
	var box: VBoxContainer = terms.box(Terms.TEXT.keys(), 500.0)
	check(box.get_child_count() == Terms.TEXT.size() and box.get_children().all(func(r: Node) -> bool: return r.get_child(0).texture != null),
		"a row with an icon per term")
	box.free()


## Every grade has its own gem on cards, heroes, gear and relics.
func _test_rarity_marks() -> void:
	var ui: GDScript = load("res://scripts/ui/ui_kit.gd")
	var view_script: GDScript = load("res://scripts/ui/card_view.gd")
	var run := _fresh_run()
	var order: Array = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]
	var shapes := {}
	for i in order.size():
		var rarity: CardData.Rarity = order[i]
		check(ui.RARITY_GRADE[rarity] == i + 1, "Epic ranks below Legendary")
		for side: int in [11, 16, 22]:
			var picture: Image = ui.rarity_texture(rarity, side).get_image()
			check(picture.get_width() == side, "gem of %d px" % side)
			var shape := "%d:" % side
			for y in side:
				for x in side:
					shape += "#" if picture.get_pixel(x, y).a > 0.5 else "."
			shapes[shape] = true
		for id: String in ["fire_nova", "swift_strikes", "battle_hymn"]:
			var data: CardData = card(id).duplicate()
			data.rarity = rarity
			for compact: bool in [false, true]:
				var view: Control = view_script.new().setup(data, 1, true, compact)
				_check_gem(view, rarity, "%s compact %s" % [id, compact])
				if not compact:
					check(view.find_child("RarityName", true, false).text == CardData.rarity_name(rarity), "%s names its grade" % id)
				view.free()
		var relic := _test_relic("gem", rarity)
		var button: Control = ui.relic_card(relic, func() -> void: pass)
		_check_gem(button, rarity, "relic card")
		check(button.find_child("RarityName", true, false).text == CardData.rarity_name(rarity), "a relic card names its grade")
		button.free()
		run.relics.assign([relic])
		var popup: Control = load("res://scripts/ui/relic_list.gd").new()
		root.add_child(popup)
		_check_gem(popup.find_child("Tile_gem", true, false), rarity, "relic tile")
		check(popup.find_child("RarityName", true, false).text == CardData.rarity_name(rarity), "the relic detail names its grade")
		popup.free()
	check(shapes.size() == 15, "every grade has its own shape at every size")
	for id: String in ["hex", "emberroot"]:
		var plain: Control = view_script.new().setup(card(id))
		check(plain.find_child("RarityGem", true, false) == null and plain.find_child("RarityName", true, false) == null, "%s has no grade" % id)
		plain.free()
	run.relics.clear()


func _check_gem(node: Node, rarity: CardData.Rarity, what: String) -> void:
	var gem := node.find_child("RarityGem", true, false) as TextureRect
	var grade: int = [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY].find(rarity) + 1
	check(gem != null and gem.texture.resource_path.ends_with("rarity_%d.png" % grade), "%s shows the gem of grade %d" % [what, grade])


## The Elements popup shows what a reaction really gives in a fight.
func _test_reaction_numbers() -> void:
	var help: GDScript = load("res://scripts/ui/elements_help.gd")
	_fresh_run()
	for combo: SkillComboData in BattleSim.combos:
		var shown: Array[Effect] = help.in_fight(combo).effects
		var sim := _sim([_hero("ember_knight", Vector2i(3, 5))], "slimes")
		var hero := sim.units[0]
		hero.strength = 0
		for unit in sim.units:
			unit.max_hp = 1000
			unit.hp = 500 # Room for healing.
			unit.block = 0
			unit.element = CardData.Element.NEUTRAL as CardData.Element
		var foe: BattleUnit = sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY)[0]
		sim.set_mark(foe, combo.element_a)
		sim._take_events()
		sim._mark_or_react(hero, foe, combo.element_b)
		for effect in shown:
			if effect is DamageEffect:
				check(500 - foe.hp == effect.amount * effect.hits, "%s: %d damage shown, %d done" % [combo.id, effect.amount, 500 - foe.hp])
			elif effect is HealEffect:
				check(hero.hp - 500 == effect.amount, "%s: %d heal shown, %d done" % [combo.id, effect.amount, hero.hp - 500])
			elif effect is ApplyStatusEffect:
				var target := hero if effect.target == Effect.Target.ALL_ALLIES else foe
				if effect.status == BattleUnit.Status.STUN:
					check(target.stun_ticks == sim.ticks(effect.turns), "%s: stun" % combo.id)
				else:
					check(target.get_status(effect.status) == effect.stacks, "%s: %d stacks shown, %d done" % [combo.id, effect.stacks, target.get_status(effect.status)])


func _test_placement_spots() -> void:
	var at := Vector2i(3, 5)
	var other := Vector2i(1, 7)
	var screen: Control = await _battle_screen(1, {at: CardInstance.new(card("mosswarden"))})
	var board: Control = screen._board
	var free: Vector2 = board.cell_center(other)
	screen.open_place()
	screen._update_spots({}, free)
	check(board.show_spots and board.landing == Vector2i(-1, -1), "placing shows the dots, nothing lights up")
	screen.open_equip()
	screen._update_spots({}, free)
	check(not board.show_spots, "no dots on the equip screen")
	screen.open_place()
	screen._update_spots({"hero_cell": at}, free)
	check(board.show_spots and board.landing == other, "carrying a hero shows the dots and where it lands")
	screen._update_spots({"hero_cell": at}, board.cell_center(Vector2i(3, 1)))
	check(board.landing == Vector2i(-1, -1), "a hero can't land on the enemy side")
	screen._start_fight()
	check(not board.show_spots and board.landing == Vector2i(-1, -1), "no dots in the fight")
	screen.free()


func _test_missing_cells_on_screen() -> void:
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	for id: int in run.map.size():
		if run.map[id].floor_index == 1:
			run.current_node = id
			break
	run.map[run.current_node].encounter = lib.encounters[&"goblins"]
	run.buff_tiles.assign([lib.buff_tiles[&"gust"]])
	var hero := CardInstance.new(card("mosswarden"))
	run.deck.append(hero)
	run.board.clear()
	run.board[Vector2i(0, 9)] = hero
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var layout: BoardLayout = screen._board.layout
	var cell: Vector2i = run.hero_cell(hero)
	check(layout.id == &"verdant_steps" and run.board.size() == 1 and layout.has_cell(cell), "a hero on a missing cell moves to an existing one")
	check(not screen._can_drop(Vector2i(0, 9), {"hero_cell": cell}) and screen._can_drop(Vector2i(3, 9), {"hero_cell": cell}),
		"heroes can't be put on missing cells")
	screen.open_place()
	screen._update_spots({"hero_cell": cell}, screen._board.cell_center(Vector2i(3, 7)))
	check(screen._hint.text.begins_with("Gust"), "the hint explains the tile under a carried hero")
	var floor_cell: Control = screen._board._cells[Vector2i(3, 7)]
	check(floor_cell.tile == lib.buff_tiles[&"gust"] and floor_cell.tooltip_text.begins_with("Gust"), "the tile lies on the floor")
	screen._start_fight()
	check(screen.sim.layout == layout, "the fight uses the layout of the screen")
	screen.free()


func _test_class_heroes() -> void:
	var types := {UnitData.HeroType.NATURE: 0, UnitData.HeroType.MECH: 0}
	for hero_card: CardData in _class_heroes():
		var unit := hero_card.unit
		types[unit.hero_type] += 1
		check(unit.skill_names.size() == HeroSkill.TEMPLATES.size() and unit.skill_statuses.size() == HeroSkill.TEMPLATES.size()
			and unit.skill_buffs.size() == HeroSkill.TEMPLATES.size(), "%s has every skill" % unit.id)
		for index in HeroSkill.TEMPLATES.size():
			var template := HeroSkill.TEMPLATES[index]
			check(not template.has("status") or unit.skill_statuses[index] != HeroSkill.NO_STATUS, "%s skill %d has a status" % [unit.id, index])
	check(types[UnitData.HeroType.NATURE] == 21 and types[UnitData.HeroType.MECH] == 19, "21 Nature and 19 Mech heroes")
	check(lib.hero_classes.size() == 6, "six hero classes")
	# Picking skills: 3 of 5 from level 3, nothing to pick before.
	var hero := CardInstance.new(card("emberroot"), 3)
	check(hero.active_skills(false) == HeroSkill.default_picks(3), "a level 3 hero starts with the default skills")
	hero.pick_skill(7, false)
	check(hero.active_skills(false).size() == 3 and hero.active_skills(false).has(7), "a picked skill replaces the oldest")
	hero.pick_skill(0, false)
	check(not hero.active_skills(false).has(0), "skills of another level can't be picked")
	hero.level = 4
	check(hero.active_skills(false) == HeroSkill.default_picks(4), "a new level brings new skills")
	# From level 3 one of them is a Detonate of your choice, which stays.
	for level: int in [1, 2, 3, 4]:
		hero.level = level
		var detonates := hero.active_skills(false).filter(func(i: int) -> bool: return i in HeroSkill.DETONATES)
		check(hero.active_skills(false).size() == 3 and detonates.is_empty() == (level < 3), "a Detonate from level 3 (level %d)" % level)
	hero.level = 3
	hero.pick_detonate(14)
	hero.pick_detonate(9)
	check(hero.active_skills(false)[0] == 14 and hero.active_skills(false).size() == 3, "the chosen Detonate, no other skill")
	hero.level = 4
	check(hero.active_skills(false) == [14, 11, 12], "it stays at the next level")
	var run := _fresh_run()
	run.pending_level_ups.clear()
	var riser := CardInstance.new(card("emberroot"), 2)
	run.deck.assign([riser])
	run._queue_level_up(riser)
	check(run.pending_level_ups.size() == 1, "nothing to choose at level 2 but a perk")
	riser.level = 3
	run.pending_level_ups.clear()
	run._queue_level_up(riser)
	check(run.pending_level_ups.size() == 2 and run.pending_level_ups[0]["detonates"].size() == 3, "level 3 lets you choose a Detonate")
	var asks: Control = load("res://scripts/ui/level_up_picker.gd").new()
	root.add_child(asks)
	asks._pick(1)
	check(riser.detonate_skill() == 11 and run.pending_level_ups.size() == 1, "the picker asks it before the perk")
	asks.free()
	run.pending_level_ups.clear()
	run._queue_level_up(riser)
	check(run.pending_level_ups.size() == 1, "and only once")
	run.pending_level_ups.clear()
	run.deck.clear()
	# A merged hero casts the skills of both halves in turns, each in its own element.
	hero.level = 2
	hero.part = card("hydra_drive")
	hero.part_level = 1
	hero.origin = CardInstance.Origin.HYBRID
	var sim := _sim([{"card": hero, "cell": Vector2i(3, 9)}], "slimes")
	var mage := sim.units[0]
	var halves: Array = mage.hero_skills.map(func(s: Dictionary) -> bool: return s.get("part", false))
	check(halves.count(true) == 3 and halves.count(false) == HeroSkill.PICKS + 2 and mage.hero_skills[0].has("fusion") and mage.part_power > 0.0,
		"a merged hero has its fusion skill, a Detonate, its own skills and those of the other half")
	var names: Array = []
	sim.start()
	for i in 2:
		sim.cast_hero_skill(mage, mage.hero_skills[i + 1])
	for event in sim._take_events():
		if event["type"] == "skill":
			names.append(event["fx"])
	check(names == ["fire", "water"], "halves take turns: %s" % [names])
	check(sim._merged_power(mage, false) <= mage.skill_power(false) * lib.rules.merge_power_cap + 0.01, "a merge adds a capped bonus")
	# Buffs wear off exactly.
	var strength := mage.strength
	sim.add_buff(mage, HeroSkill.Buff.STRENGTH, 30)
	sim.add_buff(mage, HeroSkill.Buff.STRENGTH, 30)
	check(mage.strength == strength + 30, "the same buff does not stack")
	sim.tick += HeroSkill.BUFF_TURNS * sim.turn_ticks()
	sim._tick_mods()
	sim._tick_regen(mage)
	check(mage.strength == strength, "a buff wears off")
	# The same fight twice gives the same result.
	var team: Array = [_hero("solpetal", Vector2i(3, 5), 4), _hero("railthorn", Vector2i(3, 9), 4), _hero("gravemind_unit", Vector2i(2, 9), 4)]
	var first := _sim(team, "golem_pair", 5)
	var second := _sim(team, "golem_pair", 5)
	check(first.run_to_end() == second.run_to_end() and first.tick == second.tick, "class hero fights are deterministic")


func _test_aimed_skills() -> void:
	for hero_card: CardData in _class_heroes():
		var unit := hero_card.unit
		check(HeroSkill.shape_of(unit, 0) != HeroSkill.shape_of(unit, 1), "%s has two shapes at level 1" % unit.id)

	# A cone opens 40 degrees to each side of the line from its origin to the aim.
	var sim := _sim([_hero("emberroot", Vector2i(3, 6))], "imps")
	var foes := sim.living(BattleSim.Team.ENEMY)
	var cells: Array[Vector2i] = [Vector2i(3, 3), Vector2i(5, 3), Vector2i(6, 4)]
	for i in 3:
		foes[i].cell = cells[i]
	var three := foes.slice(0, 3)
	var origin := Vector2(3, 6)
	var cone := CardData.AimShape.CONE
	check(sim._in_area(three, Vector2(3, 5), 4.0, cone, origin) == [foes[0], foes[1]], "a cone hits in front, not to the side")
	check(sim._in_area(three, Vector2(3, 0), 3.0, cone, origin) == [foes[0]], "the radius is the length of a cone")
	check(sim._in_area(three, Vector2(6, 4), 4.0, cone, origin) == [foes[1], foes[2]], "the aim turns the cone")
	check(sim._in_area(three, origin, 4.0, cone, origin) == [foes[0], foes[1]], "aimed on itself a cone points up")

	# Playing the card with an aim.
	sim = _card_sim()
	var hero := sim.units[0]
	check(sim.skill_aim(hero)["shape"] == HeroSkill.shape_of(hero.hero_skills[0]["unit"], hero.hero_skills[0]["index"]),
		"the next skill has its class shape")
	_fill(sim, hero)
	sim.take_events()
	var miss := Vector2(-20, 30)
	if sim.skill_aim(hero)["shape"] == CardData.AimShape.CONE:
		miss = Vector2(hero.cell) + Vector2.DOWN
	var state := sim.rng.state
	check(sim.skill_aim_targets(hero, miss).is_empty() and not cast_skill(sim, hero, miss) and sim.is_holding(hero)
		and sim.mult.value() == 1.0 and sim.take_events().is_empty(), "an aim that hits nobody is refused")
	var best := sim.best_skill_aim(hero)
	var picked := sim.skill_aim_targets(hero, best)
	check(not picked.is_empty() and sim.best_skill_aim(hero) == best and sim.rng.state == state, "best_skill_aim hits without dice")
	check(cast_skill(sim, hero), "no aim plays the card")
	var cast: Dictionary = _events_of(sim.take_events(), "skill")[0]
	check(cast["area"]["aim"] == best and sim.command_log[-1]["aim"] == best, "no aim means best_skill_aim")
	var ids := picked.map(func(u: BattleUnit) -> String: return u.id)
	check(cast["targets"].size() == ids.size() and ids.all(func(id: String) -> bool: return cast["targets"].has(id)),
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
	_fill(sim, hero)
	sim.take_events()
	var at := Vector2(alone.cell)
	var expected := sim.skill_aim_targets(hero, at)
	check(expected == [alone] and cast_skill(sim, hero, at), "one enemy under the aim")
	check(all.all(func(u: BattleUnit) -> bool: return (u.hp < u.max_hp) == (u == alone)), "only that enemy is hurt")

	var fight := func() -> String:
		var run := _sim([_hero("emberroot", Vector2i(3, 5), 4), _hero("railthorn", Vector2i(3, 9), 4)], "golem_pair", 9)
		run.hold_skills = true
		run.start()
		while not run.finished:
			step(run)
			BattleBot.play_skills(run)
		return str([run.tick, run.units.map(func(u: BattleUnit) -> int: return u.hp), run.command_log])
	check(fight.call() == fight.call(), "aimed skills are deterministic")


func _class_heroes() -> Array[CardData]:
	var heroes: Array[CardData] = []
	for entry: CardData in lib.cards.values():
		if entry.kind == CardData.Kind.HERO and entry.unit.hero_class != null:
			heroes.append(entry)
	return heroes


## A battle screen with a Mosswarden on the bench and `gear` skills in the bag.
func _battle_screen(gear: int, on_board: Dictionary = {}, act: int = 2) -> Control:
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	run.act = act # World 2 has room for two heroes.
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			# Pinned: the screen tests count on where these enemies stand.
			run.map[id].encounter = load("res://data/encounters/imps.tres")
			break
	run.board.clear()
	for owned: CardInstance in run.deck.duplicate():
		if owned.data.is_gear() or owned.data.kind == CardData.Kind.HERO:
			run.deck.erase(owned)
	run.you.items.clear()
	for i in gear:
		run.deck.append(CardInstance.new(_plain_gear(1, 1)))
	for cell: Vector2i in on_board:
		run.deck.append(on_board[cell])
		run.board[cell] = on_board[cell]
	run.deck.append(CardInstance.new(card("mosswarden")))
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	return screen


func _mouse(at: Vector2, pressed: Variant, button: int = MOUSE_BUTTON_LEFT, from: Vector2 = Vector2.ZERO) -> void:
	var event: InputEventMouse
	if pressed == null:
		event = InputEventMouseMotion.new()
		event.relative = at - from
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _click(at: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	_mouse(at, true, button)
	_mouse(at, false, button)
	await process_frame


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	_mouse(from + Vector2(20, 14), null, MOUSE_BUTTON_LEFT, from)
	await process_frame
	await process_frame
	_mouse(to, null, MOUSE_BUTTON_LEFT, from + Vector2(20, 14))
	_mouse(to, false)
	await process_frame
	await process_frame


func _test_battle_steps() -> void:
	root.size = Vector2i(1280, 720)
	var screen := await _battle_screen(0)
	var team: Node = screen.get("_team")
	var equip: Control = team.get("equip_screen")
	check(screen.phase == screen.Phase.PLACE and not equip.visible, "a fight opens on the field")
	(screen.find_child("Equip", true, false) as Button).pressed.emit()
	check(screen.phase == screen.Phase.EQUIP and equip.visible, "Equip opens the equip screen")
	check(not (team.get("summary") as Control).visible and not (team.get("hero_panel") as Control).visible, "no summary by default")
	(screen.find_child("EquipStart", true, false) as Button).pressed.emit()
	check(screen.phase == screen.Phase.FIGHT and not equip.visible, "with nothing to do it starts in one click")
	screen.free()

	var hero := CardInstance.new(card("aegis_01"))
	hero.origin = CardInstance.Origin.MECH
	screen = await _battle_screen(2, {Vector2i(3, 6): hero})
	team = screen.get("_team")
	equip = team.get("equip_screen")
	var row: Control = team.get("row")
	screen.open_equip()
	var token: Node = screen.get("_board").token_on(Vector2i(3, 6))
	check(equip.get("tiles").size() == 2 and not row.visible, "the loose skills lie in the tray")
	check(token.find_child("Origin", true, false) != null, "origin badge in preparation")
	(screen.find_child("PlaceHeroes", true, false) as Button).pressed.emit()
	token = screen.get("_board").token_on(Vector2i(3, 6))
	check(screen.phase == screen.Phase.PLACE and not equip.visible and row.visible, "Place heroes leads to the field")
	(screen.find_child("Equip", true, false) as Button).pressed.emit()
	check(screen.phase == screen.Phase.EQUIP and equip.visible, "Equip returns to the first step")
	screen.open_place()
	screen.get("_team").call("put_down")
	token = screen.get("_board").token_on(Vector2i(3, 6))

	var summary: Control = team.get("summary")
	var details: Control = team.get("hero_panel")
	for dismiss in ["field", "right", "esc"]:
		await _click(_center(screen, Vector2i(3, 6)))
		team.call("show_details", true)
		check(summary.visible and details.visible, "clicking a hero shows it (%s)" % dismiss)
		if dismiss == "field":
			await _click(_center(screen, Vector2i(6, 7)))
		elif dismiss == "right":
			await _click(_center(screen, Vector2i(6, 7)), MOUSE_BUTTON_RIGHT)
		else:
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			root.push_input(escape)
			await process_frame
		check(not summary.visible and not details.visible, "%s closes summary and Details" % dismiss)
	screen.call("_start_fight")
	check(not row.visible and not equip.visible and not summary.visible, "no row or summary in the fight")
	token = screen.get("_tokens").values()[0]
	check(screen.get("_board").token_on(Vector2i(3, 6)).find_child("Origin", true, false) == null, "no origin badge in the fight")
	await _click(_center(screen, Vector2i(3, 6)))
	check(summary.visible, "clicking a hero in the fight shows it")
	await _click(_center(screen, Vector2i(6, 7)))
	screen._process(1.0)
	check(not summary.visible, "a click on the field closes it in the fight too")
	screen.free()


## The Details panel lies over the front cells; it must not block placing or moving a hero.
func _test_placement_under_details() -> void:
	root.size = Vector2i(1280, 720)
	var other := CardInstance.new(card("aegis_01"))
	var screen := await _battle_screen(0, {Vector2i(6, 7): other})
	var team: Node = screen.get("_team")
	var details: Control = team.get("hero_panel")
	var run: Node = root.get_node("RunState")
	var moss: CardInstance = run.bench()[0]
	screen.call("open_place")
	for cell: Vector2i in [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)]:
		team.call("select", other)
		team.call("show_details", true)
		check(details.get_global_rect().has_point(_center(screen, cell)), "Details covers %s" % cell)
		# Click-hold.
		team.call("pick_up", moss)
		team.call("show_details", true)
		check(not details.visible, "Details stays closed while a piece is held")
		await _click(_center(screen, cell))
		check(run.board.get(cell) == moss, "click places on %s" % cell)
		# Drag from the board to the neighbour and back.
		team.call("select", other)
		team.call("show_details", true)
		var from := _center(screen, Vector2i(6, 7))
		var to := _center(screen, Vector2i(0, 6))
		_mouse(from, true)
		_mouse(from + Vector2(-30, -10), null, MOUSE_BUTTON_LEFT, from)
		await process_frame
		check(not details.visible, "Details closes when a drag starts")
		_mouse(to, null, MOUSE_BUTTON_LEFT, from + Vector2(-30, -10))
		_mouse(to, false)
		await process_frame
		check(run.board.get(Vector2i(0, 6)) == other, "drag moves a hero under the panel")
		run.move_hero(Vector2i(0, 6), Vector2i(6, 7))
		screen.call("_bench_hero", moss)
	screen.free()


func _test_battle_speed() -> void:
	var save: Node = root.get_node("SaveManager")
	var before: float = save.battle_speed
	var screen := await _battle_screen(0)
	screen._start_fight()
	(screen.find_child("Speed4", true, false) as Button).pressed.emit()
	screen.free()
	save.battle_speed = 1.0
	save.load_game()
	check(save.battle_speed == 4.0, "the fight speed is saved")
	screen = await _battle_screen(0)
	var fast := screen.find_child("Speed4", true, false) as Button
	check(screen.speed == 4.0 and fast.button_pressed and fast.theme_type_variation == &"PrimaryButton",
		"the next fight keeps 4x and shows it selected")
	check(not (screen.find_child("Speed1", true, false) as Button).button_pressed, "only one speed is selected")
	screen.free()
	save.set_battle_speed(before)


func _test_hero_row() -> void:
	root.size = Vector2i(1280, 720)
	var on_board := CardInstance.new(card("aegis_01"))
	var screen := await _battle_screen(0, {Vector2i(3, 6): on_board})
	var run: Node = root.get_node("RunState")
	var team: Node = screen.get("_team")
	var row: Control = team.get("row")
	var board: Control = screen.get("_board")
	screen.call("open_place")
	await process_frame
	check(row.visible, "placing opens with the heroes below the field")
	check(not board.show_zones, "no zone stripes with nothing carried")

	var moss: CardInstance = run.bench()[0]
	var waiting := row.find_child("Hero_%d" % moss.uid, true, false)
	var there := row.find_child("Hero_%d" % on_board.uid, true, false)
	check(waiting != null and there != null and waiting.get_index() < there.get_index(),
		"the row lists every hero, who waits first")
	check(there.find_child("Placed", true, false) != null and waiting.find_child("Placed", true, false) == null,
		"only the hero on the field is marked")
	there.emit_signal("clicked", there)
	check(team.get("held") == null and team.get("selected") == on_board and row.visible,
		"a click on a placed hero only selects it")
	team.call("select", null)
	there = row.find_child("Hero_%d" % on_board.uid, true, false)
	await _drag(there.get_global_rect().get_center(), _center(screen, Vector2i(5, 8)))
	check(run.board.get(Vector2i(5, 8)) == on_board and not run.board.has(Vector2i(3, 6)),
		"a placed hero moves when dragged out of the row")
	run.move_hero(Vector2i(5, 8), Vector2i(3, 6))
	screen.call("_refresh_team")
	team.call("select", null)
	var energy: int = screen.energy
	team.call("pick_up", moss)
	var glow: Dictionary = board.get("_cells")
	check(glow[Vector2i(0, 9)].highlighted and glow[Vector2i(6, 5)].highlighted and glow[Vector2i(3, 6)].highlighted
		and not glow[Vector2i(3, 2)].highlighted, "every cell the hero can go to glows, also to swap")
	team.call("put_down")
	check(row.visible and not glow[Vector2i(0, 9)].highlighted, "cancelling clears the glow")
	team.call("pick_up", moss)
	await _click(_center(screen, Vector2i(1, 7)))
	check(run.board.get(Vector2i(1, 7)) == moss and not row.visible, "nothing left to place: the hand takes its place")
	check((screen.get("_heroes_button") as Button).visible, "the heroes can still be opened when all of them are placed")

	# Dragging it off the field onto the drop zone refunds the energy.
	team.call("select", null)
	var from := _center(screen, Vector2i(1, 7))
	var to: Vector2 = (team.get("stash") as Control).position + Vector2(60, 60)
	_mouse(from, true)
	_mouse(from + Vector2(30, 20), null, MOUSE_BUTTON_LEFT, from)
	await process_frame
	await process_frame
	check((team.get("stash") as Control).visible and row.visible, "carrying a hero off the field shows the bench zone")
	_mouse(to, null, MOUSE_BUTTON_LEFT, from + Vector2(30, 20))
	_mouse(to, false)
	await process_frame
	await process_frame
	check(run.bench().has(moss) and screen.energy == energy, "dropped there it goes back and is refunded")
	check(row.visible and not (team.get("stash") as Control).visible, "and the row returns")
	screen.call("_start_fight")
	check(not row.visible and not (screen.get("_heroes_button") as Button).visible and not board.show_zones, "nothing of it in the fight")
	screen.free()


## Skill names everywhere carry a popup with the full text and the mana cost.
func _test_skill_popups() -> void:
	var info_script: GDScript = load("res://scripts/ui/skill_info.gd")
	var hero := CardInstance.new(_class_heroes()[0])
	var infos: Array = info_script.of_card(hero)
	check(infos.size() == HeroSkill.PICKS and infos.all(func(i: Dictionary) -> bool: return i["turns"] > 0 and i["text"] != ""),
		"each skill has its text and charge turns")
	var chip: Control = info_script.chip(infos[0])
	root.add_child(chip)
	chip.mouse_entered.emit()
	var readout: Object = load("res://scripts/ui/card_readout.gd").get("_instance")
	check(readout.get("owner_control") == chip and readout.get("_title").text == infos[0]["title"]
		and readout.get("_subtitle").text == GameRules.ready_every_text(infos[0]["turns"]) and readout.get("_subtitle").find_child("ComboIcon", false, false) != null,
		"hovering a skill name explains it")
	chip.mouse_exited.emit()
	check(readout.get("owner_control") == null, "and leaving closes it")
	chip.free()


func _test_health_at_places() -> void:
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	run.gold = 999
	var hero := CardInstance.new(card("mosswarden"))
	hero.wound = 0.5
	run.deck.assign([hero])
	run.board.clear()
	var unit: BattleUnit = run.preview_unit(hero)
	for place: String in ["well", "rest"]:
		var screen: Control = load("res://scenes/screens/%s.tscn" % place).instantiate()
		root.add_child(screen)
		await process_frame
		var row := screen.find_child("Portraits", true, false)
		check(row.find_child("HpBar", true, false) != null
			and row.find_child("Value", true, false).text == "%d/%d" % [unit.hp, unit.max_hp], "%s shows the HP of each hero" % place)
		check(screen.find_child("Heal_%d" % hero.uid, true, false) != null and hero.wound == 0.5, "%s says who gets healed" % place)
		_check_on_screen(screen, place + " with a wounded hero")
		screen.free()
	run.deck.clear()


func _center(screen: Control, cell: Vector2i) -> Vector2:
	return screen.get("_board").call("cell_center", cell)


func _test_aimed_spells() -> void:
	var fireball := CardInstance.new(card("fireball"))
	var potion := CardInstance.new(card("healing_potion"))
	check(fireball.data.is_aimed() and fireball.data.aims_at_enemies() and not potion.data.aims_at_enemies(), "aimed sides")
	check(not card("barrier").is_aimed() and card("barrier").needs_target(), "player cards stay unaimed")
	var sim := _sim([], "imps")
	sim.start()
	check(sim.units.size() >= 3, "three enemies to aim at")
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(4, 2), Vector2i(5, 2)]
	for i in range(3, sim.units.size()):
		sim.units[i].hp = 0
	for i in 3:
		_clear_defenses(sim.units[i])
		sim.units[i].cell = cells[i]
	var best := sim.best_aim(fireball)
	var picked := sim.aim_targets(fireball, best)
	check(picked.size() == 2 and picked.has(sim.units[1]) and picked.has(sim.units[2]), "best_aim picks the group: %s" % best)
	check(sim.aim_targets(fireball, Vector2(2.8, 2)).has(sim.units[1]), "the edge of the radius hits")
	check(not sim.aim_targets(fireball, Vector2(2.7, 2)).has(sim.units[1]), "past the radius misses")
	sim.play_spell(fireball, null, Vector2(2, 9))
	check(sim.units.slice(0, 3).all(func(u: BattleUnit) -> bool: return u.hp == u.max_hp), "an empty circle does nothing")
	sim.take_events()
	sim.play_spell(fireball)
	var event: Dictionary = _events_of(sim.take_events(), "spell")[0]
	check(event["aim"] == best and event["radius"] == fireball.data.aim_radius and sim.command_log[-1]["aim"] == best, "no aim means best_aim")
	check(sim.units[0].hp == sim.units[0].max_hp and sim.units[1].hp < sim.units[1].max_hp
		and sim.units[2].hp < sim.units[2].max_hp, "inside is hit, outside is not")

	# What lights up while aiming is what gets hit: a small circle takes both, a single hit one.
	var sweep := _spell_of([_make(DamageEffect.new(), {"target": Effect.Target.ALL_ENEMIES, "amount": 5})], 0, 1, 0.8)
	for data: CardData in [sweep.data, card("orbital_strike"), card("abyssal_spike")]:
		var blow := CardInstance.new(data)
		var pair := _sim([], "imps")
		pair.start()
		for i in pair.units.size():
			_clear_defenses(pair.units[i])
			pair.units[i].max_hp = 100000
			pair.units[i].hp = 100000 if i < 3 else 0
			pair.units[i].cell = cells[i % 3]
		var between := Vector2(4.5, 2)
		var lit := pair.aim_targets(blow, between)
		var both := data == sweep.data
		check(lit.size() == (2 if both else 1), "%s lights up %d" % [data.id, lit.size()])
		if both:
			check(pair.aim_targets(blow, pair.best_aim(blow)).size() == 2, "best_aim takes both")
		pair.play_spell(blow, null, between)
		for unit in pair.units.slice(0, 3):
			check((unit.hp < unit.max_hp) == lit.has(unit), "%s hits exactly what lit up" % data.id)

	# Lines: full width or length, `aim_radius` is half the thickness.
	for shape: CardData.AimShape in [CardData.AimShape.ROW, CardData.AimShape.COLUMN]:
		var row := shape == CardData.AimShape.ROW
		var line := _spell_of([_make(DamageEffect.new(), {"target": Effect.Target.ALL_ENEMIES, "amount": 5})], 0, 1, 0.9)
		line.data.aim_shape = shape
		var lines := _sim([], "imps")
		lines.start()
		for i in lines.units.size():
			_clear_defenses(lines.units[i])
			lines.units[i].hp = lines.units[i].max_hp if i < 3 else 0
		var spots: Array[Vector2i] = [Vector2i(0, 1), Vector2i(6, 2), Vector2i(3, 4)]
		for i in 3:
			lines.units[i].cell = spots[i] if row else Vector2i(spots[i].y, spots[i].x)
		var aim := lines.best_aim(line)
		check((aim.y if row else aim.x) == 1.5, "best_aim puts a line between cells: %s" % aim)
		var caught := lines.aim_targets(line, aim)
		check(caught == [lines.units[0], lines.units[1]], "a line hits from end to end")
		lines.play_spell(line)
		var cast: Dictionary = _events_of(lines.take_events(), "spell")[0]
		check(cast["shape"] == shape and cast["aim"] == aim, "the spell event carries the shape")
		check(lines.units[0].hp < lines.units[0].max_hp and lines.units[1].hp < lines.units[1].max_hp
			and lines.units[2].hp == lines.units[2].max_hp, "only the line is hit")
		check(line.data.build_description(1).contains("in the row" if row else "in the column"), "line text: " + line.data.build_description(1))

	var heal := _sim([_hero("ember_knight", Vector2i(0, 5)), _hero("thorn_archer", Vector2i(6, 9))], "slimes")
	heal.start()
	var near := heal.living(BattleSim.Team.PLAYER)[0]
	var far := heal.living(BattleSim.Team.PLAYER)[1]
	near.hp = near.max_hp - 1
	far.hp = 1
	check(heal.best_aim(potion).distance_to(Vector2(far.cell)) <= potion.data.aim_radius, "best_aim heals the most hurt")
	near.hp = 10
	heal.play_spell(potion, null, Vector2(near.cell))
	check(near.hp > 10 and far.hp == 1, "a heal only reaches its circle")
	var before := near.hp
	heal.mult.last_element = CardData.Element.NEUTRAL # Water after Earth would set off a combo that heals.
	heal.play_spell(CardInstance.new(card("mending_light")), null, Vector2(3, 0))
	check(near.hp == before and far.hp == 1 and heal.commander.hp == heal.commander.max_hp, "an empty heal circle does nothing")

	var solo := _solo(_you([]))
	solo.commander.hp = 10
	check(solo.aim_targets(potion, Vector2.ZERO) == [solo.commander], "a solo player is in every ally circle")
	solo.play_spell(potion, null, Vector2.ZERO)
	check(solo.commander.hp > 10, "solo ally card heals You")

	var fight := func() -> String:
		var run := _sim([_hero("ember_knight", Vector2i(3, 5)), _hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
		run.start()
		while not run.finished:
			step(run)
			if run.tick == 30:
				run.play_spell(CardInstance.new(card("fireball")), null, Vector2(3, 3))
			elif run.tick == 60:
				run.play_spell(CardInstance.new(card("inferno")))
		return str([run.tick, run.commander.hp, run.units.map(func(u: BattleUnit) -> int: return u.hp), run.command_log])
	check(fight.call() == fight.call(), "same seed and aims give the same fight")

	check(card("mending_light").build_description(1).contains("to the chosen or weakest hero in the circle"), "weakest text")
	var drain := card("life_drain").build_description(1)
	check(drain.contains("damage to the enemy nearest the center") and drain.contains("to your weakest hero"), "drain text: " + drain)


func _test_light_root_shock() -> void:
	var light := CardData.Element.LIGHT
	check(BattleSim.element_factor(lib.rules, light, CardData.Element.DARK) == lib.rules.element_strong, "Light is strong against Dark")
	check(BattleSim.element_factor(lib.rules, CardData.Element.DARK, light) == lib.rules.element_strong, "Dark is strong against Light")
	check(BattleSim.element_factor(lib.rules, light, CardData.Element.FIRE) == 1.0, "Light is neutral to Fire")
	var sim := _sim([_hero("ember_knight", Vector2i(3, 9))], "slimes")
	var slime := sim.units[1]
	_clear_defenses(slime)
	slime.element = CardData.Element.NEUTRAL
	sim._current_element = CardData.Element.NEUTRAL
	var before := slime.hp
	sim.add_status(slime, BattleUnit.Status.SHOCK, 2)
	sim.deal_damage(sim.units[0], slime, 8)
	check(before - slime.hp == int(round(8 * lib.rules.shock_factor)), "a shocked enemy takes more damage")
	var cell := slime.cell
	sim.add_status(slime, BattleUnit.Status.STUN, 5)
	sim.start()
	for i in 20:
		step(sim)
	check(slime.cell == cell, "a stunned enemy does not walk")
	# A skill that hits every enemy sets off one reaction.
	var cleric := _sim([_hero("solpetal", Vector2i(3, 5), 1)], "goblins")
	for unit in cleric.living(BattleSim.Team.ENEMY):
		unit.mark = CardData.Element.FIRE
	cleric.cast_hero_skill(cleric.units[0], {"unit": card("solpetal").unit, "index": 0, "part": false})
	check(not cleric._take_events().any(func(e: Dictionary) -> bool: return e["type"] in ["reaction", "mark"]), "heroes neither mark nor react")
	BattleSim.hero_pairs = true
	cleric.cast_hero_skill(cleric.units[0], {"unit": card("solpetal").unit, "index": 0, "part": false})
	BattleSim.hero_pairs = false
	var reactions := cleric._take_events().filter(func(e: Dictionary) -> bool: return e["type"] == "reaction")
	check(reactions.size() == 1, "one reaction per cast: %d" % reactions.size())


# ---------------------------------------------------------------- spell building blocks

func _make(effect: Effect, values: Dictionary) -> Effect:
	for key: String in values:
		effect.set(key, values[key])
	return effect


func _spell_of(effects: Array, group: int = 0, level: int = 1, radius: float = 0.0, id: String = "test_spell") -> CardInstance:
	var data := CardData.new()
	data.id = StringName(id)
	data.spell_group = group as CardData.SpellGroup
	data.effects.assign(effects)
	data.aim_radius = radius
	return CardInstance.new(data, level)


## Two heroes against slimes without defenses; not started, so nothing moves unless stepped.
func _spell_sim() -> BattleSim:
	var sim := _sim([_hero("ember_knight", Vector2i(2, 5)), _hero("thorn_archer", Vector2i(4, 9))], "slimes")
	for unit in sim.units:
		_clear_defenses(unit)
		unit.crit_chance = 0
		unit.max_hp = 1000
		unit.hp = 1000
	return sim


func _wait(sim: BattleSim, ticks: int) -> void:
	for i in ticks:
		step(sim)


func _test_spell_effects() -> void:
	var t := Effect.Target
	check(t.WEAKEST_ALLY == 5 and t.WEAKEST_ENEMY == 6 and t.ALLY == 10, "target order")
	var sim := _spell_sim()
	var hero := sim.units[0]
	var other := sim.units[1]
	var foe := sim.units[2]
	var foes := sim.living(BattleSim.Team.ENEMY)

	# Targets.
	foes[1].hp = 100
	foes[0].attack = 500
	other.attack = 900
	check(sim.get_targets(sim.commander, t.WEAKEST_ENEMY) == [foes[1]] and sim.get_targets(sim.commander, t.STRONGEST_ENEMY) == [foes[0]]
		and sim.get_targets(sim.commander, t.STRONGEST_ALLY) == [other], "ranked targets")
	foes[1].max_mana = 100
	foes[1].mana = 90
	check(sim.get_targets(sim.commander, t.FULLEST_ENEMY) == [foes[1]], "fullest enemy")
	check(sim.get_targets(sim.commander, t.RANDOM_ENEMY, null, 9).size() == foes.size(), "distinct random targets")
	check(sim.get_targets(sim.commander, t.ENEMY, null, 2).size() == 2 and sim.get_targets(sim.commander, t.ALLY).size() == 1, "counts")
	check(sim.get_targets(foe, t.ALLY) == [foe], "an enemy's ally is an enemy")
	var solo := _solo(_you([]))
	check(solo.get_targets(solo.commander, t.STRONGEST_ALLY) == [solo.commander] and solo.get_targets(solo.commander, t.ALLY) == [solo.commander], "solo is its own ally")

	# Stat mods: every field, renewal, adding up, expiry.
	var all := {"strength": 50.0, "crit": 5.0}
	var fields := func() -> Array: return [hero.strength, hero.crit_chance]
	hero.strength = 100
	var before: Array = fields.call()
	var buff := _spell_of([_make(StatModEffect.new(), {"target": t.STRONGEST_ALLY, "stats": all, "turns": 1.0, "growth": 0.0})])
	other.attack = 1
	sim.play_spell(buff)
	check(fields.call() == [150, before[1] + 5], "stat keys: %s" % str(fields.call()))
	sim.play_spell(buff)
	check(hero.strength == 150 and hero.mods.size() == 1, "the same card renews")
	sim.add_mod(hero, "second", {"strength": 10.0}, 0.5)
	check(hero.strength == 160, "different cards add up")
	hero.change_stat(HeroSkill.Buff.CRIT, 5)
	sim.tick = sim.turn_ticks()
	sim._tick_mods()
	check(hero.strength == 150, "still active on its last tick")
	sim.tick = sim.turn_ticks() + 1
	sim._tick_mods()
	hero.change_stat(HeroSkill.Buff.CRIT, -5)
	check(fields.call() == before and hero.mods.is_empty(), "expiry restores: %s" % str(fields.call()))

	var grown: StatModEffect = _make(StatModEffect.new(), {"stats": {"attack": 10.0, "undying": 1.0}, "turns": 1.0, "turns_per_level": 0.2})
	check(grown.get_stats(2) == {"attack": 15.0, "undying": 1.0} and grown.get_turns(2) == 1.0 and grown.get_turns(3) == 2.0, "growth per level: %s %s" % [grown.get_stats(2), grown.get_turns(2)])
	check(grown.describe_in(0, true).contains("can't drop below 1 HP") and grown.describe_in(0, true).ends_with("for 1 turn"), "mod text")
	var weakest: Effect = _make(HealEffect.new(), {"target": t.WEAKEST_ALLY, "target_count": 3})
	check(weakest.describe_in(0, true).contains("to the 3 weakest heroes in the circle"), "count text")

	sim = _spell_sim()
	sim.tick = 0
	sim.add_mod(sim.units[0], "o", {"strength": 5.0}, 0.0, StatModEffect.When.OPENING)
	sim.add_mod(sim.units[0], "l", {"crit": 5.0}, 0.0, StatModEffect.When.LATE)
	check(sim.units[0].strength == 5 and sim.units[0].crit_chance == 0, "opening mod")
	sim.tick = sim.ticks(BattleSim.OPENING_TURNS)
	sim._tick_mods()
	check(sim.units[0].strength == 0 and sim.units[0].crit_chance == 5, "late mod")

	# Combat keys.
	sim = _spell_sim()
	hero = sim.units[0]
	foe = sim.units[2]
	hero.element = CardData.Element.NEUTRAL
	var hit := func(amount: int) -> int:
		var hp := foe.hp
		sim.deal_damage(hero, foe, amount)
		return hp - foe.hp
	sim.add_mod(hero, "a", {"strength": 50.0}, 0.0)
	sim.add_mod(foe, "b", {"taken": 100.0}, 0.0)
	check(hit.call(10) == 30, "dealt and taken")
	sim.add_mod(foe, "b", {"taken": -90.0}, 0.0)
	check(hit.call(100) == 60, "taken is capped")
	foe.mods.clear()
	sim.add_mod(foe, "d", {"dodge": 100.0, "speed": -9.0, "healed": -50.0}, 0.0)
	check(foe.mod_of("dodge") == 60.0 and is_equal_approx(foe.hits_per_turn(), BattleUnit.MIN_HITS), "caps and speed floor")
	sim.add_mod(hero, "m", {"miss": 60.0}, 0.0)
	sim.take_events()
	for i in 30:
		sim._attack(hero, foe)
	check(not _events_of(sim.take_events(), "miss").is_empty(), "attacks can miss")
	foe.hp = 500
	sim.heal(foe, 100)
	check(foe.hp == 550, "healing received")
	foe.max_mana = 100
	foe.mana = 0
	sim.add_mod(foe, "mana", {"mana": 50.0, "endless_burn": 1.0, "undying": 1.0, "unstoppable": 1.0, "burn_attackers": 2.0, "regen": 2.0}, 0.0)
	sim.gain_mana(foe, 10)
	check(foe.mana == 15, "mana gain")
	for status in [BattleUnit.Status.STUN]:
		sim.add_status(foe, status, 2)
		check(foe.get_status(status) == 0, "unstoppable")
	sim.stun(foe, 10)
	check(foe.stun_ticks == 0, "no stun")
	sim.add_status(sim.units[1], 9 as BattleUnit.Status, 2)
	check(sim.units[1].statuses.get(9, 0) == 0, "a retired status number does nothing")
	sim.add_status(foe, BattleUnit.Status.BURN, 3)
	sim._turn_statuses(foe)
	check(foe.get_status(BattleUnit.Status.BURN) == 3, "endless burn")
	var hp_before := foe.hp
	sim._tick_regen(foe)
	check(foe.hp == hp_before + 10, "regen (halved by healed): %d" % (foe.hp - hp_before))
	sim.deal_damage(hero, foe, 5)
	check(hero.get_status(BattleUnit.Status.BURN) == 2, "attackers burn")
	sim.deal_damage(hero, foe, 99999)
	sim.lose_hp(foe, 99999, "Burn")
	check(foe.hp == 1, "undying")
	hero.mods.clear()
	sim._refresh_mods(hero)
	hero.hp = 500
	sim.add_mod(hero, "ls", {"lifesteal": 50.0, "crit_damage": 100.0}, 0.0)
	sim.deal_damage(hero, sim.units[3], 40)
	check(hero.hp == 520, "lifesteal: %d" % hero.hp)

	# Damage, heal and block fields.
	sim = _spell_sim()
	hero = sim.units[0]
	foe = sim.units[2]
	foe.block = 30
	sim.play_spell(_spell_of([_make(DamageEffect.new(), {"amount": 100, "pierce": 50, "strip_block": true})]), null)
	var struck: Array = sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY and u.hp < u.max_hp)
	check(struck.size() == 1, "one enemy hit")
	var mark: BattleUnit = struck[0]
	mark.hp = 100
	mark.block = 30
	mark.element = CardData.Element.NEUTRAL
	sim.deal_damage(sim.commander, mark, 20, false, {"true": true, "strip_block": true})
	check(mark.hp == 80 and mark.block == 0, "true damage, strip: %d" % mark.hp)
	var finisher: DamageEffect = _make(DamageEffect.new(), {"amount": 20, "per_level": 0, "execute_below": 50,
		"execute_bonus": 15, "execute_bonus_per_level": 5})
	mark.hp = mark.max_hp
	check(finisher.amount_against(sim, mark, 1) == 20.0, "no execute above the line")
	mark.hp = 1
	check(finisher.amount_against(sim, mark, 1) == 40.0 and finisher.describe(1).contains("+20 below 50% HP"), "execute points")
	mark.hp = 60
	hero.hp = 200
	sim.play_spell(_spell_of([_make(HealEffect.new(), {"amount": 10, "target": t.WEAKEST_ALLY, "low_bonus": 30, "low_bonus_per_level": 9})]))
	check(hero.hp == 200 + 10 + 30, "low heal: %d" % hero.hp)
	hero.block = 0
	sim.play_spell(_spell_of([_make(BlockEffect.new(), {"target": t.ALL_ALLIES})]))
	check(hero.block == 1, "Block is a count: %d" % hero.block)
	hero.strength = 10

	# Mana, cleanse, corrupt, HP cost, pull, revive.
	hero.max_mana = 100
	hero.mana = 90
	sim.play_spell(_spell_of([_make(ManaEffect.new(), {"amount": 50, "target": t.ALL_ALLIES})]))
	check(hero.mana == 99, "given mana never casts")
	sim.play_spell(_spell_of([_make(ManaEffect.new(), {"amount": -20, "per_level": 5, "target": t.ALL_ALLIES})], 0, 2))
	check(hero.mana == 99 - GameRules.charge_share(25), "drain grows with level")
	sim.play_spell(_spell_of([_make(ManaEffect.new(), {"empty": true, "target": t.ALL_ALLIES})]))
	check(hero.mana == 0, "empty")
	sim.add_status(hero, BattleUnit.Status.POISON, 3)
	sim.add_status(hero, BattleUnit.Status.STUN, 2)
	sim.add_mod(hero, "bad", {"strength": -20.0, "crit": 3.0}, 0.0)
	sim.play_spell(_spell_of([_make(CleanseEffect.new(), {"count": 1, "target": t.ALL_ALLIES})]))
	check(hero.stun_ticks == 0 and hero.get_status(BattleUnit.Status.POISON) == 3, "cleanse counts")
	sim.take_events()
	sim.play_spell(_spell_of([_make(CleanseEffect.new(), {"target": t.ALL_ALLIES})]))
	check(hero.get_status(BattleUnit.Status.POISON) == 0 and hero.mod_of("strength") == 0.0 and hero.mod_of("crit") == 3.0, "cleanse all")
	check(not _events_of(sim.take_events(), "cleanse").is_empty(), "cleanse event")
	foe.block = 10
	sim.add_status(foe, BattleUnit.Status.STRENGTH, 2)
	sim.add_mod(foe, "good", {"crit": 5.0}, 0.0)
	sim.corrupt(foe, 2)
	check(foe.block == 0 and foe.get_status(BattleUnit.Status.STRENGTH) == 0 and foe.mod_of("crit") == 0.0
		and foe.get_status(BattleUnit.Status.WEAK) == 6, "corrupt")
	hero.hp = 100
	sim.play_spell(_spell_of([_make(HpCostEffect.new(), {"amount": 30, "target": t.ALL_ALLIES})]))
	check(hero.hp == 70, "hp cost")
	hero.hp = 1
	sim.play_spell(_spell_of([_make(HpCostEffect.new(), {"amount": 100, "target": t.ALL_ALLIES})]))
	check(hero.hp == 1, "never deadly")
	var boss := sim.units[3]
	boss.is_boss = true
	foe.cell = Vector2i(0, 2)
	boss.cell = Vector2i(6, 2)
	sim.play_spell(_spell_of([PullEffect.new()], 0, 1, 3.7), null, Vector2(3, 2))
	check(Vector2(foe.cell).distance_to(Vector2(3, 2)) <= 1.5 and boss.cell == Vector2i(6, 2), "pull: %s" % foe.cell)

	var revive := _spell_of([ReviveEffect.new()])
	hero.hp = 1000
	sim.units[1].hp = 100
	sim.play_spell(revive)
	check(sim.units[1].hp == 120, "revive fallback heals")
	sim.add_mod(hero, "x", {"strength": 5.0}, 0.0)
	sim.lose_hp(hero, 99999, "Burn")
	sim.take_events()
	sim.units[1].cell = hero.cell
	sim.play_spell(revive)
	check(hero.is_alive() and hero.hp == 60 and hero.strength == 10 and hero.cell != sim.units[1].cell, "revive")
	check(not _events_of(sim.take_events(), "revived").is_empty(), "revived event")

	# Level bonuses.
	var damage_group := CardData.SpellGroup.DAMAGE
	sim = _spell_sim()
	sim._spell = {"group": damage_group, "level": 3, "card": "x"}
	check(sim.hit_options(DamageEffect.new())["pierce"] == 15 and sim.hit_options(DamageEffect.new())["crit"] == 0, "damage Lv3")
	sim._spell["level"] = 4
	check(sim.hit_options(DamageEffect.new())["crit"] == 20, "damage Lv4")
	sim._spell = {}
	var fire := _spell_of([_make(DamageEffect.new(), {"amount": 1, "target": t.ALL_ENEMIES})], damage_group, 2)
	fire.data.element = CardData.Element.FIRE
	sim.play_spell(fire)
	check(sim.units[2].mark_bonus == CardData.LEVEL_MARK, "marks react stronger")

	sim = _spell_sim()
	hero = sim.units[0]
	hero.hp = 400
	sim.add_status(hero, BattleUnit.Status.POISON, 3)
	sim.play_spell(_spell_of([_make(HealEffect.new(), {"amount": 100, "per_level": 0, "target": t.WEAKEST_ALLY})], CardData.SpellGroup.HEALING, 4))
	check(hero.hp == 508 and hero.get_status(BattleUnit.Status.POISON) == 0 and hero.mod_of("mend") == 8.0, "healing bonuses: %d %s" % [hero.hp, hero.mod_of("mend")])
	sim.play_spell(_spell_of([_make(HealEffect.new(), {"amount": 2000, "target": t.ALL_ALLIES})], CardData.SpellGroup.HEALING, 4))
	check(hero.hp == hero.max_hp and hero.block == 1, "overheal becomes 1 Block")

	sim = _spell_sim()
	hero = sim.units[0]
	hero.max_mana = 100
	hero.mana = 0
	sim.play_spell(_spell_of([_make(StatModEffect.new(), {"target": t.ALL_ALLIES, "stats": {"crit": 1.0}, "turns": 1.0})],
		CardData.SpellGroup.BUFF, 4))
	check(hero.mana == GameRules.charge_share(10), "buff Lv3 charge")
	sim.tick = 40
	sim.deal_damage(hero, sim.units[2], 99999)
	check(hero.mods[0]["until"] == 40 + sim.ticks(2), "a kill renews the buff: %d" % hero.mods[0]["until"])

	sim = _spell_sim()
	foes = sim.living(BattleSim.Team.ENEMY)
	sim.play_spell(_spell_of([_make(ApplyStatusEffect.new(), {"status": BattleUnit.Status.POISON, "stacks": 5, "per_level": 0,
		"target": t.STRONGEST_ENEMY})], CardData.SpellGroup.DEBUFF, 4))
	var cursed: BattleUnit = foes.filter(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) > 0)[0]
	check(cursed.mod_of("extra_heal") == -10.0, "debuff Lv3")
	sim.lose_hp(cursed, 99999, "Burn")
	var heirs := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.get_status(BattleUnit.Status.POISON) == 5)
	check(heirs.size() == 1 and heirs[0].mod_of("extra_heal") == -10.0 and heirs[0].spread.is_empty(), "debuffs jump once")

	var texts := _spell_of([_make(DamageEffect.new(), {})], damage_group)
	check(not texts.data.build_description(1).contains("Bonus") and texts.data.build_description(4).contains("20% Crit"), "bonus text")

	# A fight with an expired mod ends like one without.
	var fight := func(with_mod: bool) -> String:
		var run := _sim([_hero("ember_knight", Vector2i(3, 5)), _hero("thorn_archer", Vector2i(2, 9))], "imps", 42)
		run.start()
		if with_mod:
			run.add_mod(run.units[0], "none", {"crit": 0.0}, 2.0)
		run.run_to_end()
		return str([run.tick, run.commander.hp, run.units.map(func(u: BattleUnit) -> int: return u.hp), run.rng.state])
	check(fight.call(false) == fight.call(true), "no working mods, same fight")


## Shop, campfire and well: everything shows and stays on the 1280x720 screen.
func _test_place_screens() -> void:
	await process_frame
	var run := _fresh_run()
	run.gold = 999
	run.current_node = -1
	run.fallen.clear() # Left by another test.
	run.deck.assign([CardInstance.new(card("warrior" if lib.cards.has(&"warrior") else "ember_knight"))])
	for affliction: RelicData in root.get_node("CardDB").all_afflictions():
		run.afflictions.append(affliction)
	var shop: Control = load("res://scenes/screens/shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	await process_frame
	var offers: Dictionary = shop.get("_offers")
	for key: String in offers:
		if key == "fallen" and offers[key].is_empty():
			continue # Only shown once a hero has died.
		var section := shop.find_child("Section_" + key, true, false)
		check(section != null and offers[key].size() > 0 and range(offers[key].size()).all(
				func(i: int) -> bool: return _offer_tile(shop, "Offer_%s_%d" % [key, i]) != null),
				"shop section %s shows its offers" % key)
	check(range(lib.rules.shop_relics).all(func(i: int) -> bool: return _offer_tile(shop, "Offer_relics_%d" % i) != null),
			"shop shows its relics")
	shop.set("_service", &"remove")
	shop.call("_build")
	await process_frame
	check(shop.find_children("Service", "Control", true, false).size() == 1, "one service")
	check(shop.find_children("Cleanse_*", "Button", true, false).size() == run.afflictions.size(), "a cleanse per curse")
	_check_on_screen(shop, "shop")
	var frames := shop.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/ui/offer_tile.gd"))
	check(frames.size() > 5 and frames.all(func(t: Control) -> bool: return t.size == Vector2(132, 132)), "all offers have one size")
	var places := shop.find_children("*", "Button", true, false).map(func(n: Control) -> Rect2: return n.get_global_rect())
	places.append_array(shop.find_children("Price", "PanelContainer", true, false).map(func(n: Control) -> Rect2: return n.get_global_rect()))
	var overlaps := 0
	for i in places.size():
		for j in range(i + 1, places.size()):
			# Header relic icons may carry marks over their edge; they are not shop places.
			if places[i].position.y > 60 and places[j].position.y > 60 and places[i].intersects(places[j]):
				overlaps += 1
	check(overlaps == 0, "tiles, prices and buttons do not overlap: %d" % overlaps)
	var gold: int = run.gold
	var deck: int = run.deck.size()
	var bought: CardData = offers["cards"][0]
	check(_open_offer(shop, "Offer_cards_0") != null and run.gold == gold, "a click only opens the close-up")
	check(_press(shop.get_node("OfferPopup"), "Close") and run.gold == gold and run.deck.size() == deck, "closing buys nothing")
	await process_frame
	check(shop.get_node_or_null("OfferPopup") == null, "the close-up closes")
	check(_buy_offer(shop, "Offer_cards_0") and run.gold == gold - bought.get_shop_price() and run.deck.size() == deck + 1, "buying a card")
	gold = run.gold
	await process_frame
	var price_of_relic: int = run.relic_price(shop.get("_relics")[0])
	check(_buy_offer(shop, "Offer_relics_0") and run.gold == gold - price_of_relic \
			and run.relics.size() == 1, "buying a relic")
	await process_frame
	await process_frame
	check(shop.find_child("Offer_relics_0", true, false).find_child("Sold", true, false) != null \
			and shop.find_child("Offer_cards_0", true, false).find_child("Sold", true, false) != null, "sold places")
	_check_on_screen(shop, "shop after buying")
	shop.free()
	for place: String in ["rest", "well"]:
		var screen: Control = load("res://scenes/screens/%s.tscn" % place).instantiate()
		root.add_child(screen)
		await process_frame
		await process_frame
		var tiles := screen.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Control).size == Vector2(232, 236))
		check(tiles.size() == (run.rest_options().size() if place == "rest" else 3), "%s tiles %d" % [place, tiles.size()])
		_check_on_screen(screen, place)
		if place == "well":
			check(screen.find_child("Portraits", true, false).get_child_count() == mini(run.heroes().size(), 7), "a portrait per hero at the well")
		screen.free()
	run.afflictions.clear()
	run.deck.clear()


## The reroll button, the surprise pack and the interest chip of the shop.
func _test_shop_reroll_and_pack() -> void:
	await process_frame
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 11)
	run.shop_rerolls = 0
	for affliction: RelicData in root.get_node("CardDB").all_afflictions().slice(0, 3):
		run.afflictions.append(affliction)
	run.gold = 999
	var shop: Control = load("res://scenes/screens/shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	shop.set("_service", &"remove")
	shop._build()
	var before: Dictionary = shop.get("_offers").duplicate()
	var relics: Array = shop.get("_relics").duplicate()
	check(_buy_offer(shop, "Offer_cards_0"), "buy a card before the reroll")
	await process_frame
	check(_buy_offer(shop, "Offer_relics_0"), "buy a relic before the reroll")
	var gold: int = run.gold
	var price: int = run.reroll_price()
	check(_press(shop, "Reroll") and run.gold == gold - price \
			and run.reroll_price() == price + lib.rules.reroll_price_step, "the reroll button pays and raises the price")
	await process_frame
	await process_frame
	var after: Dictionary = shop.get("_offers")
	var old: Array = before["heroes"] + before["gear"] + before["cards"]
	# Your own hero is the one a shop always has, so it stays.
	check((after["heroes"] + after["gear"] + after["cards"]).all(func(c: CardData) -> bool: return not old.has(c) or run.find_instance(c) != null) \
			and shop.get("_relics").all(func(r: RelicData) -> bool: return not relics.has(r)), "a reroll draws new offers")
	check(shop.get("_origins") == after["heroes"].map(func(c: CardData) -> int: return run.offered_origin(c)), "new hero origins")
	check(shop.find_child("Sold", true, false) == null and _offer_tile(shop, "Offer_cards_0") != null \
			and _offer_tile(shop, "Offer_relics_0") != null, "sold places are filled again")
	check((shop.find_child("Interest", true, false).find_child("Value", true, false) as Label).text == "+%d" % run.interest(),
			"the shop shows the interest")
	_check_on_screen(shop, "shop with 3 curses")

	run.gold = 0
	shop._build()
	for place: String in ["Offer_heroes_0", "Offer_gear_0", "Offer_cards_0", "Offer_relics_0", "Pack_0"]:
		if shop.find_child("NoPack", true, false) != null and place == "Pack_0":
			continue
		var popup := _open_offer(shop, place)
		check(popup != null and (popup.find_child("Buy", true, false) as Button).disabled, "%s is too expensive" % place)
		_check_on_screen(popup, "close-up of %s" % place)
		popup.free()
	check((shop.find_child("Remove", true, false) as Button).disabled
			and (shop.find_child("Cleanse_0", true, false) as Button).disabled, "no services when short of gold")
	run.gold = lib.rules.cleanse_price
	shop._build()
	var curses: int = run.afflictions.size()
	check(_press(shop, "Cleanse_0") and run.afflictions.size() == curses - 1 and run.gold == 0, "cleansing")

	for kind: StringName in [&"heroes", &"cards"]:
		var packs: Array[StringName] = [kind]
		shop.set("_packs", packs)
		shop.get("_sold").erase("pack0")
		run.gold = lib.rules.pack_price - 1
		shop._build()
		var poor := _open_offer(shop, "Pack_0")
		check((poor.find_child("Buy", true, false) as Button).disabled, "no %s pack when short of gold" % kind)
		poor.free()
		run.gold = lib.rules.pack_price * 2
		shop._build()
		var deck: int = run.deck.size()
		var buy := _open_offer(shop, "Pack_0").find_child("Buy", true, false) as Button
		buy.pressed.emit()
		buy.pressed.emit()
		await process_frame
		var picker: Control = shop.get_node_or_null("PackPicker")
		check(picker != null and run.gold == lib.rules.pack_price \
				and picker.find_children("PackCard_*", "Control", true, false).size() == lib.rules.pack_options,
				"one %s pack is opened and paid once" % kind)
		var sold_pack := shop.find_child("Pack_0", true, false)
		check(_offer_tile(shop, "Pack_0") == null and sold_pack.find_child("Sold", true, false) != null, "the pack is sold")
		_check_on_screen(shop, "%s pack" % kind)
		if kind == &"heroes":
			check(_take_offer(picker, "PackCard_0"), "a pack card has a close-up with Take")
			check(run.deck.size() + run.board.size() >= deck and str(shop.get("_message")) != "", "taking a card from the pack")
		else:
			check(_press(picker, "Skip") and run.deck.size() == deck, "skipping a pack gains nothing")
		await process_frame
		run.pending_level_ups.clear()
		check(shop.get_node_or_null("PackPicker") == null, "the pack picker closes")

	run.gold = run.reroll_price() - 1
	shop._build()
	check((shop.find_child("Reroll", true, false) as Button).disabled, "no reroll when short of gold")
	shop.free()
	run.shop_rerolls = 0
	run.afflictions.clear()
	run.deck.clear()


## Every hero, card, gear and relic text fits the close-up without scrolling.
func _test_offer_popup_texts() -> void:
	await process_frame
	var script: GDScript = load("res://scripts/ui/offer_popup.gd")
	var infos := {}
	for content: CardData in root.get_node("CardDB").library.cards.values():
		if content.kind != CardData.Kind.CURSE:
			for level: int in [1, lib.rules.max_level]:
				infos["%s Lv%d" % [content.id, level]] = script.card_info(content, level)
	for relic: RelicData in root.get_node("CardDB").all_relics():
		infos[String(relic.id)] = script.relic_info(relic)
	var long: PackedStringArray = []
	for id: String in infos:
		var popup: Control = script.new().setup(infos[id])
		root.add_child(popup)
		await process_frame
		if not popup.fits() and not _is_kit_offer(id): # The three CARDs of a hero may scroll.
			long.append(id)
		popup.free()
	check(infos.size() > 200 and long.is_empty(), "texts too long for the close-up (%d of %d): %s" % [long.size(), infos.size(), ", ".join(long)])


func _is_kit_offer(id: String) -> bool:
	var content: CardData = lib.cards.get(StringName(id.get_slice(" ", 0)))
	return content != null and content.kind == CardData.Kind.HERO and HeroMoveData.has_kit(content.unit)


func _offer_tile(shop: Node, place: String) -> Button:
	var slot := shop.find_child(place, true, false)
	if slot != null:
		for child in slot.get_children():
			if child is Button:
				return child
	return null


## Clicks the tile of an offer; returns the close-up.
func _open_offer(shop: Node, place: String) -> Control:
	var tile := _offer_tile(shop, place)
	if tile == null or tile.disabled:
		return null
	tile.pressed.emit()
	var popups := shop.find_children("*", "Control", false, false).filter(func(n: Node) -> bool:
		return n.name.contains("OfferPopup") and not n.is_queued_for_deletion())
	return popups.back() if not popups.is_empty() else null


## Opens the close-up of an `OfferTile.slot` and presses Take.
func _take_offer(host: Node, place: String) -> bool:
	if not _press(host.find_child(place, true, false), "Tile"):
		return false
	var popup := host.get_node_or_null("OfferPopup")
	return popup != null and _press(popup, "Take")


func _buy_offer(shop: Node, place: String) -> bool:
	var popup := _open_offer(shop, place)
	return popup != null and _press(popup, "Buy")


func _test_victory_interest() -> void:
	var script: GDScript = load("res://scripts/ui/victory_panel.gd")
	var save := root.get_node("SaveManager")
	var records: Dictionary = save.records.duplicate()
	var team: Array[Dictionary] = []
	var none: Array[Dictionary] = []
	for interest: int in [7, 0]:
		var panel: Control = script.new().setup(true, 20.0, 12, team, none, [], lib, 0, EncounterData.Kind.NORMAL, interest)
		root.add_child(panel)
		await process_frame
		panel.finish_count()
		var mark := panel.find_child("Interest", true, false)
		check((mark != null) == (interest > 0) and (panel.find_child("Ok", true, false) as Button).text.strip_edges() \
				.begins_with("+%d" % (12 + interest)), "victory total with %d interest" % interest)
		check(panel.find_child("ResultGold", true, false).find_child("Number", true, false).text == "12", "gold won stays fight gold")
		panel.free()
	save.records.clear()
	save.records.merge(records)


func _check_on_screen(screen: Control, what: String) -> void:
	var area := Rect2(0, 0, 1280, 720)
	var out := screen.find_children("*", "Button", true, false) + screen.find_children("Section_*", "Control", true, false)
	out = out.filter(func(c: Node) -> bool: return (c as Control).is_visible_in_tree() and not area.encloses((c as Control).get_global_rect()))
	check(out.is_empty(), "%s stays on screen: %s" % [what, ", ".join(out.map(func(c: Node) -> String: return "%s %s" % [c.name, (c as Control).get_global_rect()]))])


## The menu songs follow each other, go on between screens and resume after a fight.
func _test_menu_songs(player: Node) -> void:
	var save := root.get_node("SaveManager")
	var was_on: bool = save.music_on
	save.music_on = true
	player._stop_all()
	player._menu_song = 0
	player._menu_position = 0.0
	player._play("menu")
	var on: AudioStreamPlayer = player._players[player._active]
	check(on.playing and on.stream.resource_path.ends_with("menu_1.ogg") and not on.stream.loop, "the first menu song plays once")
	player._track = "menu"
	for screen: String in ["map", "shop", "rest", "well", "reward", "main_menu"]:
		player._on_screen_changed(screen)
		check(player._players[player._active] == on and on.playing, "the menu song goes on in %s" % screen)
	on.volume_linear = 0.25
	on.finished.emit()
	check(on.playing and on.stream.resource_path.ends_with("menu_2.ogg"), "the second song follows the first")
	check(is_equal_approx(on.volume_linear, 0.25), "at the same volume")
	player._play("fight_1")
	check(player._players[player._active].stream.loop, "fight music loops")
	on.stop() # Faded out.
	player._menu_position = 42.0
	player._play("menu")
	var back: AudioStreamPlayer = player._players[player._active]
	check(back.stream.resource_path.ends_with("menu_2.ogg") and player._menu_position == 42.0, "the same song resumes after a fight")
	back.finished.emit()
	check(back.stream.resource_path.ends_with("menu_1.ogg"), "after the last song the first one plays again")
	player._play("fight_1")
	check(player.play_win(), "a won fight has its own music")
	var win: AudioStreamPlayer = player._players[player._active]
	check(win.stream.resource_path.ends_with("battle_won.ogg") and not win.stream.loop, "the win music plays once")
	win.finished.emit()
	var after: AudioStreamPlayer = player._players[player._active]
	check(after != win and after.stream.resource_path.contains("/menu_") and player._track == "menu", "then the menu songs return")
	_test_win_music_at_the_end(player)
	await _test_battle_music_resumes(player)
	save.music_on = false
	check(not player.play_win(), "no win music while music is off")
	player._stop_all()
	save.music_on = was_on


## A battle track goes on where it stopped, until the next world or run starts.
func _test_battle_music_resumes(player: Node) -> void:
	var run := root.get_node("RunState")
	var old_node: int = run.current_node
	player._stop_all()
	player._battle_positions.clear()
	player._play("fight_shadow")
	player._players[player._active].seek(30.0)
	await create_timer(0.2).timeout
	player.play_win()
	check(player._battle_positions.get("fight_shadow", 0.0) >= 30.0, "the fight music remembers where it stopped")
	player._players[1 - player._active].stop() # Faded out.
	player._play("menu")
	player._play("fight_shadow")
	await create_timer(0.2).timeout
	check(player._players[player._active].get_playback_position() >= 30.0, "the next fight of its kind goes on there")
	player._stop_all()
	check(not player._battle_positions.has("battle_won"), "the win music always starts at the beginning")
	await _test_music_restarts_near_the_end(player)
	run.current_node = -1
	player._track = ""
	player._on_screen_changed("map")
	check(player._battle_positions.is_empty(), "a new world or run starts the battle music from the top")
	run.current_node = old_node


## A song that stops in its last 20 seconds starts over the next time; the menu goes on with its next song.
func _test_music_restarts_near_the_end(player: Node) -> void:
	check(player.resume_position(79.0, 100.0) == 79.0 and player.resume_position(80.0, 100.0) == 0.0, "the last 20 seconds")
	for track: String in ["fight_lightning", "fight_light", "fight_shadow", "fight_1", "elite_2", "boss_1", "final_boss"]:
		player._play(track)
		var on: AudioStreamPlayer = player._players[player._active]
		on.seek(on.stream.get_length() - 15.0)
		await create_timer(0.1).timeout
		player.play_win()
		check(player._battle_positions.get(track, -1.0) == 0.0, "%s starts over after its last 20 seconds" % track)
		player._stop_all()
	player._menu_song = 0
	player._menu_position = 0.0
	player._play("menu")
	var menu: AudioStreamPlayer = player._players[player._active]
	menu.seek(menu.stream.get_length() - 15.0)
	await create_timer(0.1).timeout
	player._play("fight_1")
	check(player._menu_song == 1 and player._menu_position == 0.0, "the menu goes on with its next song")
	menu.finished.emit() # It also ends while fading out.
	check(player._menu_song == 1, "no song is skipped")
	player._stop_all()


## The win music is not cut off by the reward screen of the final boss, and ends a run that beat it.
func _test_win_music_at_the_end(player: Node) -> void:
	var run := root.get_node("RunState")
	var old := [run.rules, run.act, run.map, run.current_node, run.last_victory]
	run.rules = root.get_node("CardDB").rules
	run.act = run.rules.worlds_per_run
	run._generate_map()
	for i: int in run.map.size():
		if run.map[i].floor_index == run.act_floors() - 1:
			run.current_node = i
	player.play_win()
	var win: AudioStreamPlayer = player._players[player._active]
	player._on_screen_changed("reward")
	check(player._players[player._active] == win and win.playing, "the win music goes on after the final boss")
	run.act = run.rules.worlds_per_run + 1
	run.current_node = -1
	player._on_screen_changed("map")
	check(player._track == "menu", "Eternal starts with the menu songs")
	for won: bool in [true, false]:
		run.last_victory = won
		player._on_screen_changed("result")
		check(player._track == ("battle_won" if won else "defeat"), "result music, every world conquered: %s" % won)
	run.rules = old[0]
	run.act = old[1]
	run.map = old[2]
	run.current_node = old[3]
	run.last_victory = old[4]


## Only the last boss of the last world counts as the final boss.
func _test_final_boss() -> void:
	var state: Node = load("res://scripts/autoload/run_state.gd").new()
	state.rules = root.get_node("CardDB").rules
	for act: int in [1, 2, 3, 4]:
		state.act = act
		state._generate_map()
		var finals := 0
		for i: int in state.map.size():
			state.current_node = i
			if state.is_final_boss():
				finals += 1
				check(state.map[i].floor_index == state.act_floors() - 1, "the final boss is on the last floor")
		check(finals == (1 if act == state.rules.worlds_per_run else 0), "act %d has the right number of final bosses" % act)
	state.free()


func _test_music() -> void:
	var music: GDScript = load("res://scripts/autoload/music_player.gd")
	var screens: Dictionary = load("res://scripts/main.gd").get_script_constant_map()["SCREENS"]
	var tracks := {}
	for screen: String in screens:
		for world: String in ["1", "2", "3", "eternal"]:
			for type: int in [-1, MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
				for won: bool in [true, false]:
					var track: String = music.track_for(screen, world, type, won)
					var menu := screen not in ["battle", "result"]
					check(track != "" and (track == "menu") == menu, "%s plays the right kind of track" % screen)
					tracks[track] = true
	var fights := {}
	for world: String in ["1", "2", "3", "eternal"]:
		for type: int in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
			fights[music.track_for("battle", world, type)] = true
	check(fights.size() == 10, "every world and fight kind sounds different, later bosses share the old intro")
	check(music.track_for("battle", "2", MapNode.Type.BOSS) == "final_boss", "the boss of world 2 plays the old intro")
	check(music.track_for("battle", "1", -1) == "fight_1", "a fight without a node is a normal fight")
	check(music.track_for("battle", "3", MapNode.Type.BOSS, false, true) == "final_boss", "the final boss has its own track")
	tracks["final_boss"] = true
	var dark := CardData.Element.DARK
	for type: int in [MapNode.Type.FIGHT, MapNode.Type.ELITE]:
		check(music.track_for("battle", "2", type, false, false, dark) == "fight_shadow", "dark fights have their own track")
		check(music.track_for("battle", "3", type, false, false, CardData.Element.LIGHTNING) == "fight_lightning", "so do Lightning fights")
		check(music.track_for("battle", "2", type, false, false, CardData.Element.LIGHT) == "fight_light", "so do Light fights")
	check(music.track_for("battle", "1", MapNode.Type.BOSS, false, false, dark) == "boss_1", "a dark boss keeps its boss track")
	check(music.track_for("battle", "1", MapNode.Type.FIGHT, false, false, CardData.Element.WATER) == "fight_1", "other elements follow the world")
	for track: String in music.ELEMENT_TRACKS.values():
		tracks[track] = true
	check(music.track_for("shop", "3", MapNode.Type.BOSS, false, true) == "battle_won", "conquering every world plays the win music")
	check(music.track_for("result", "eternal", -1, true) == "battle_won" and music.track_for("result", "1") == "defeat", "the end of the run")
	tracks.erase("menu")
	for song: String in music.MENU_SONGS:
		tracks[song] = true
	check(music.world_key(3, false) == "3" and music.world_key(5, true) == "eternal", "world keys")
	var missing: Array = tracks.keys().filter(func(t: String) -> bool: return not ResourceLoader.exists(music.path_for(t)))
	check(missing.is_empty(), "music files missing: %s" % ", ".join(PackedStringArray(missing)))

	var save := root.get_node("SaveManager")
	var player := root.get_node("MusicPlayer")
	var path: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(path)
	var before := FileAccess.get_file_as_string(path) if had_save else ""
	var was_on: bool = save.music_on
	player.set_enabled(not was_on)
	check(save.music_on != was_on, "the toggle changes the setting")
	player.set_enabled(was_on)
	check(save.music_on == was_on, "and back")
	await _test_menu_songs(player)
	_test_final_boss()

	var was_volume: float = save.music_volume
	var bus := AudioServer.get_bus_index(music.BUS)
	player.set_volume(0.5)
	check(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 1.0), "half volume is the normal level")
	player.set_volume(3.0)
	check(save.music_volume == 1.0 and is_equal_approx(AudioServer.get_bus_volume_linear(bus), 2.0), "volume clamps at twice the level")
	player.set_volume(-1.0)
	check(save.music_volume == 0.0 and AudioServer.get_bus_volume_linear(bus) == 0.0, "zero is silent")
	player.set_volume(0.3)
	save.save_game()
	save.music_volume = 0.9
	save.load_game()
	check(is_equal_approx(save.music_volume, 0.3), "volume saves and loads")
	for case: Array in [['{"music_volume": 7}', 1.0], ['{}', 0.5]]:
		FileAccess.open(path, FileAccess.WRITE).store_string(case[0])
		save.load_game()
		check(save.music_volume == case[1], "loaded volume of %s" % case[0])
	if had_save:
		FileAccess.open(path, FileAccess.WRITE).store_string(before)
	else:
		DirAccess.remove_absolute(path)
	save.load_game() # The loads above replaced the settings and progress in memory.
	save.music_on = was_on
	player.set_volume(was_volume)


## The team of a fresh run: two heroes and a skill, from the picks.
func _starters(run: Node) -> void:
	for extra in 2: # The picks of the start, then one more hero.
		while not run.next_pick().is_empty():
			run.take_pick(0)
		if extra == 0:
			run._queue_pick(&"deck_hero")


## A run part way: merged heroes, fused skill, gear, perks, relics, tiles, blessing.
func _saved_run() -> Node:
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	run.rng.seed = 9007199254740995 # Beyond 2^53.
	var heroes: Array = run.heroes()
	var keep: CardInstance = heroes[0]
	var other: CardInstance = heroes[1]
	keep.origin = CardInstance.Origin.NATURE
	other.origin = CardInstance.Origin.MECH
	run.place_hero(other, Vector2i(3, 6))
	run.merges_left = 9
	run.merge_heroes(keep, other)
	var skills: Array[CardInstance] = []
	for data: CardData in lib.cards.values():
		if data.kind == CardData.Kind.SKILL and data.resource_path.begins_with("res://data/") and skills.size() < 3:
			var skill := CardInstance.new(data)
			run.deck.append(skill)
			skills.append(skill)
	run.fuse_skills(skills[0], skills[1])
	run.equip(skills[0], keep)
	run.equip(skills[2], run.you)
	run.lock_gear()
	keep.wound = 0.25
	keep.scars = 2
	keep.skill_picks["2"] = [1, 0] as Array[int]
	for relic: RelicData in lib.relics.values().slice(0, 3):
		run.add_relic(relic)
	run.relic_stacks[run.relics[0].id] = 3
	run.blessings.append({"relic": lib.blessings.values()[0], "fights": 2})
	run.afflictions.append(lib.afflictions.values()[0])
	run.buff_tiles.append(lib.buff_tiles.values()[0])
	run.last_curse_text = "Cursed \u2014 \u00e9"
	run.gold = 500
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.enter_node(id)
			break
	return run


## Everything a run holds as text; objects are numbered so shared instances show.
func _snapshot(value: Variant, seen: Dictionary) -> String:
	if value is Array:
		return "[%s]%d" % [",".join(value.map(func(v: Variant) -> String: return _snapshot(v, seen))), value.get_typed_builtin()]
	if value is Dictionary:
		var parts: PackedStringArray = []
		for key: Variant in value:
			parts.append(_snapshot(key, seen) + ":" + _snapshot(value[key], seen))
		return "{%s}" % ",".join(parts)
	if value is RandomNumberGenerator:
		return "rng %d %d" % [value.seed, value.state]
	if value is Resource:
		return value.resource_path
	if value is Object:
		if seen.has(value):
			return "#%d" % seen[value]
		seen[value] = seen.size()
		var parts: PackedStringArray = []
		for property: Dictionary in value.get_script().get_script_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["name"] not in ["skills", "rules", "_next_uid", "_granted"]:
				parts.append("%s=%s" % [property["name"], _snapshot(value.get(property["name"]), seen)])
		return "#%d(%s)" % [seen[value], ";".join(parts)]
	return "%d %s" % [typeof(value), var_to_str(value)]


## The shop, reward, well and fight rolls from the current state.
func _rolls(run: Node) -> String:
	var seen := {}
	var out := _snapshot([run.shop_offers(), run.random_relics(3), run.reward_cards(3)], seen)
	var drawn: Array = run.fight_deck().hand.map(func(c: CardInstance) -> int: return c.uid)
	var board: Array = []
	for cell: Vector2i in run.board:
		board.append({"card": run.board[cell], "cell": cell})
	var sim := BattleSim.new(run.rules, run.hp, run.max_hp, board, run.current_encounter(), run.floor_number(),
		run.bonuses(), run.next_battle_seed(), run.act, run.you, run.relic_stacks, run.board_layout())
	var winner := sim.run_to_end()
	return "%s %s %s %d %d %d" % [out, drawn, winner, sim.tick, sim.commander.hp, run.roll_battle_gold()]


func _test_run_save() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var save := root.get_node("SaveManager")
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var real_path: String = saver.file_path
	saver.file_path = "user://test_run.json"
	saver.clear()
	check(not saver.has_run() and saver.summary().is_empty() and saver.resume() == "", "no save, no run")

	var run := _saved_run()
	saver.checkpoint("battle")
	check(saver.has_run(), "a checkpoint saves the run")
	var info: Dictionary = saver.summary()
	check(info["class_name"] == run.player_class.display_name and info["place"] == run.act_name()
		and info["floor"] == run.floor_number(), "the summary names class, act and floor")
	var state := _snapshot(run, {})
	var rolls := _rolls(run)
	var highest := 0
	for c: CardInstance in run.all_instances():
		highest = maxi(highest, c.uid)
	CardInstance._next_uid = 1
	run.deck.clear()
	run.gold = 0
	check(saver.resume() == "battle", "resume opens the saved screen")
	var now := _snapshot(run, {})
	var at := range(mini(now.length(), state.length())).filter(func(i: int) -> bool: return now[i] != state[i])
	check(now == state, "the run comes back exactly: %s" % ("" if at.is_empty() else "%s | %s" % [state.substr(at[0] - 90, 160), now.substr(at[0] - 90, 160)]))
	check(CardInstance.new().uid > highest, "uids continue above the loaded ones")
	var hero: CardInstance = run.board.values()[0]
	check(run.deck.has(hero) and hero.items.size() == 1 and run.deck.has(hero.items[0]), "board, deck and gear share instances")
	check(_rolls(run) == rolls, "same offers and the same fight after resume")

	saver.resume()
	saver.checkpoint("map")
	run.pending_relic_choice = true
	run._queue_level_up(run.heroes()[0])
	saver.checkpoint("reward")
	var next: Array = [run.random_relics(3), run.reward_cards(3)]
	check(saver.resume() == "shop" and run.has_pending_level_up(), "pending level-ups are saved")
	run.choose_perk(0) # A typed option list must survive.
	saver.resume()
	check([run.random_relics(3), run.reward_cards(3)] == next, "same reward offers after resume")

	var good := FileAccess.get_file_as_string(saver.file_path)
	var broken: Array = ["", "{\"version\": 1", "\u00ff\u00fe", good.replace("\"version\":3.0", "\"version\":99").replace("\"version\":3,", "\"version\":99,")]
	for text: String in broken:
		FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(text)
		check(not saver.has_run() and saver.summary().is_empty(), "unusable save counts as none")
		check(saver.resume() == "" and not run.active, "and is not loaded")
	FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(good)
	saver.resume()
	var full: int = run.max_hp
	FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(good.replace("\"version\":3.0", "\"version\":1.0").replace("\"version\":3,", "\"version\":1,"))
	check(saver.resume() == "shop" and run.max_hp == ceili(full * 10 / 7.0), "a run from before the big numbers gets ten times the HP, then in HP")
	for text: String in [good.replace("res://data/classes/", "res://data/gone/"), good.replace("\"d\":", "\"x\":")]:
		FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(text)
		check(saver.resume() == "" and not run.active and run.deck.is_empty() and not saver.has_run(), "broken content: deleted and reset")

	run = _saved_run()
	var merged := CardInstance.new(card("bloom_engine"))
	merged.origin = CardInstance.Origin.HYBRID
	merged.part = card("cryo_frame")
	run.deck.append(merged)
	saver.checkpoint("map")
	run.deck.clear()
	saver.resume()
	check(UnitSprite.merged_look(run.deck.back()) == "hybrid/cryo_frame", "a saved run remembers which Mech she merged with")

	run = _saved_run()
	saver.checkpoint("battle")
	run.finish_battle("enemies", 0)
	check(not saver.has_run(), "defeat clears the save")
	run = _saved_run()
	saver.checkpoint("map")
	run = _saved_run() # A run that never saved leaves the file alone.
	run.end_run(false)
	check(saver.has_run(), "an unsaved run does not clear the save")

	saver.clear()
	saver.file_path = real_path
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	else:
		DirAccess.remove_absolute(player_file)
	save.load_game()


func _test_card_locks() -> void:
	var save := root.get_node("SaveManager")
	var locked: CardData = card("fire_attack").duplicate()
	locked.id = &"test_locked"
	locked.unlocked_by_default = false
	locked.unlock_cost_gems = 1
	var gems: int = save.gems
	save.gems = 5
	save.ignore_locks = true
	check(save.is_card_unlocked(locked) and not save.try_unlock(locked) and save.gems == 5, "debug: open, and costs no gems")
	check(not save.unlocked_cards.has("test_locked"), "nothing is written as unlocked")
	save.ignore_locks = false
	check(not save.is_card_unlocked(locked), "with the flag off the lock holds")
	save.gems = gems
	save.ignore_locks = OS.is_debug_build()


## Shelved heroes are off everywhere, also with the debug unlock, but still load by id.
func _test_shelved_heroes() -> void:
	var db := root.get_node("CardDB")
	var save := root.get_node("SaveManager")
	var real: ContentLibrary = db.library
	var is_hero := func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO and not c.is_totem()
	var off: Array = real.cards.values().filter(func(c: CardData) -> bool: return c.shelved and not c.is_combat_card()) # Not the cards only a relic gives.
	var active: Array = real.active_cards().filter(is_hero)
	check(active.size() == 19 and off.size() == 21 and off.all(is_hero), "19 heroes active, 21 shelved")
	for hero_class: HeroClassData in real.hero_classes.values():
		check(active.any(func(c: CardData) -> bool: return c.unit.hero_class == hero_class), "an active %s" % hero_class.id)
	for element in CardData.ELEMENTS:
		check(active.any(func(c: CardData) -> bool: return c.element == element), "an active hero of element %d" % element)
	var ignored: bool = save.ignore_locks
	save.ignore_locks = true
	var clean := func(cards: Array) -> bool: return not cards.any(func(c: CardData) -> bool: return c.shelved)
	check(clean.call(db.all_cards()) and clean.call(db.unlocked_cards()) and clean.call(db.reward_pool()), "not listed, even in debug")
	var frostfern: CardData = db.get_card(&"frostfern")
	check(frostfern != null and frostfern.shelved and frostfern.unit != null, "a shelved hero loads by id")
	var run := _fresh_run()
	for player_class: PlayerClassData in real.classes.values():
		check(clean.call(player_class.starting_deck), "%s starting deck" % player_class.id)
		var saved: Variant = save.saved_decks.get(String(player_class.id))
		var ids := PackedStringArray()
		for data: CardData in player_class.starting_deck:
			ids.append(String(data.id))
		ids[0] = "frostfern"
		save.saved_decks[String(player_class.id)] = ids
		check(clean.call(save.get_deck(player_class)), "a saved deck with a shelved hero is not dealt")
		save.saved_decks.erase(String(player_class.id))
		for seed_value in 60:
			run.start_run(player_class, seed_value)
			var seen: Array = run.deck.map(func(c: CardInstance) -> CardData: return c.data)
			seen.append_array(run.reserve)
			seen.append_array(run.random_cards(8))
			seen.append_array(run.reward_cards(3))
			var shop: Dictionary = run.shop_offers()
			check(shop["heroes"].size() == run.rules.shop_heroes, "the shop still has its heroes")
			seen.append_array(shop["heroes"])
			check(clean.call(seen), "%s seed %d offers no shelved hero" % [player_class.id, seed_value])
		if saved != null:
			save.saved_decks[String(player_class.id)] = saved
	run.reserve.assign([frostfern]) # A run saved before the hero was shelved.
	check(clean.call(run.reward_cards(3)), "not rewarded from an old reserve")
	save.ignore_locks = ignored
	run.end_run(false)


func _test_mult_view() -> void:
	var script: GDScript = load("res://scripts/ui/mult_view.gd")
	check(script.text_of(1.0) == "x1.0" and script.text_of(1.4) == "x1.4" and script.text_of(2.35) == "x2.35"
			and script.gain_text(0.2) == "+0.2", "Mult numbers")
	check(script.RULE.split(" ", false).size() <= 25, "the rule is short")
	check(script.font_size_for(1.2) < script.font_size_for(3.0) and script.font_size_for(40.0) == script.FONT_MAX, "it grows, capped")
	var sim := _spell_sim()
	var view: Control = script.new()
	root.add_child(view)
	view.refresh(sim.mult)
	var fits := func(element: int) -> bool: return script.fitting(sim.mult).has(element)
	check(view.visible and view.get("_number").text == "x1.0" and fits.call(CardData.Element.WATER) and fits.call(CardData.Element.EARTH)
			and view.find_child("Element_Water", true, false) == null,
			"shown at x1, anything fits at the start")
	sim.start()
	sim.take_events()
	sim.mult.count_card(CardData.Element.FIRE, 1)
	sim.mult.add(0.05, &"scroll", 0)
	for event in _events_of(sim.take_events(), "mult"):
		view.on_event(event, sim.mult)
	await process_frame
	check(view.value == sim.mult.value() and fits.call(CardData.Element.FIRE) and not fits.call(CardData.Element.EARTH)
			and view.tooltip_text.contains("Next Water: +") and view.tooltip_text.contains("Next Earth: -"),
			"the tooltip shows what each element does")
	check(view.find_children("Gain*", "HBoxContainer", true, false).size() == 1 and view.tooltip_text.contains("Combo +0.2")
			and view.tooltip_text.contains("Scroll Charm +0.05"), "a card's gain floats here, a charm's at its seat; the tooltip breaks it down")
	sim.mult.count_card(CardData.Element.EARTH, 1)
	for event in _events_of(sim.take_events(), "mult"):
		view.on_event(event, sim.mult)
	var texts := view.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(texts.has("Broken -0.25") and is_equal_approx(view.value, 1.0), "a break is shown: %s" % [texts])
	view.free()


func _test_skill_aiming() -> void:
	var screen := await _battle_screen(0, {Vector2i(3, 6): CardInstance.new(card("aegis_01"))}, 1)
	var run := root.get_node("RunState")
	screen._start_fight()
	screen.set_process(false)
	screen.hand.clear()
	screen._refresh_hand()
	var sim: BattleSim = screen.sim
	var hand_view: Control = screen.get("_hand_view")
	var hero := sim.units[0]
	sim.gain_mana(hero, 1000)
	screen._apply_events(sim.take_events())
	var view: Control = hand_view.card_for_unit(hero)
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	var aimer: Node = screen.get("_aim")
	var area := sim.skill_aim(hero)
	check(not area.is_empty(), "the skill has a shape")
	screen._unhandled_key_input(key)
	check(aimer.active() and aimer.skill == hero and sim.is_holding(hero) and view.selected, "key 1 aims it first")
	_right_click(screen)
	check(not aimer.active() and sim.is_holding(hero) and not view.selected and sim.mult.value() == 1.0, "cancel keeps the card")
	screen._unhandled_key_input(key)
	var best := sim.best_skill_aim(hero)
	screen._unhandled_key_input(key)
	check(not aimer.active() and not sim.is_holding(hero) and sim.command_log[-1]["aim"] == best, "a second press casts at the best aim")
	sim._queue_ready = 0 # It casts when the turn runs.
	sim._release_queued()
	screen._apply_events(sim.take_events())
	check(screen.find_child("SkillFlash", true, false) != null, "its area flashes")

	# Click the card, then click the field.
	_fill(sim, hero)
	screen._apply_events(sim.take_events())
	var at := Vector2.INF
	var cell := Vector2i(-1, -1)
	for foe in sim.living(BattleSim.Team.ENEMY):
		var point := _center(screen, foe.cell)
		if aimer._on_field(point) and not sim.skill_aim_targets(hero, Vector2(foe.cell)).is_empty():
			at = point
			cell = foe.cell
	check(at != Vector2.INF, "an enemy can be clicked")
	view = hand_view.card_for_unit(hero)
	var on_card: Vector2 = view.get_global_rect().get_center()
	view.pressed_down.emit(on_card)
	screen._input(_button(on_card, false))
	check(aimer.skill == hero and sim.is_holding(hero), "clicking the card starts aiming")
	screen._input(_motion(at))
	check(aimer.hint().begins_with("Click to cast") and sim.is_holding(hero), "the shape follows the pointer")
	screen._input(_button(at, true))
	screen._input(_button(at, false))
	check(not aimer.active() and not sim.is_holding(hero)
			and sim.command_log[-1]["aim"].distance_to(Vector2(cell)) < 0.01, "clicking the field casts there")

	sim._queue_ready = 0
	sim._release_queued()
	# Dragging the card onto the field.
	_fill(sim, hero)
	screen._apply_events(sim.take_events())
	hand_view.card_for_unit(hero).pressed_down.emit(on_card)
	screen._input(_motion(at, MOUSE_BUTTON_MASK_LEFT))
	screen._input(_button(at, false))
	check(not aimer.active() and not sim.is_holding(hero), "dragging the card onto the field casts it")

	sim._queue_ready = 0
	sim._release_queued()
	# The card goes away while aiming.
	_fill(sim, hero)
	screen._apply_events(sim.take_events())
	screen.play_skill(hero)
	hero.stun_ticks = 10
	aimer._process(0.1)
	check(not aimer.active() and sim.is_holding(hero), "a stunned hero's aim is cancelled")
	hero.stun_ticks = 0

	# A skill without damage is played at once.
	var entry: Dictionary = sim._hero_entry(hero, hero.next_skill)
	for index in HeroSkill.TEMPLATES.size():
		if not HeroSkill.TEMPLATES[index].has("damage"):
			entry["index"] = index
			break
	screen._apply_events(sim.take_events())
	check(sim.skill_aim(hero).is_empty() and screen.play_skill(hero) and not aimer.active() and not sim.is_holding(hero),
			"a skill without a shape plays at once")
	screen.free()
	run.deck.clear()


func _button(at: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	return event


func _motion(at: Vector2, mask: int = 0) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.button_mask = mask
	event.position = at
	event.global_position = at
	return event


func _right_click(screen: Control) -> void:
	var event := _button(Vector2.ZERO, true)
	event.button_index = MOUSE_BUTTON_RIGHT
	screen._input(event)


func _test_charm_ui() -> void:
	var had_charms_enabled: bool = lib.rules.charms_enabled
	lib.rules.charms_enabled = true
	var had_recipes_enabled: bool = lib.rules.recipes_enabled
	lib.rules.recipes_enabled = false
	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	var seats := int(lib.rules.charm_seats)
	var offered: int = run.charm_offer.size()
	var map: Control = load("res://scenes/screens/map.tscn").instantiate()
	root.add_child(map)
	await process_frame
	var picker: Control = map.get_node_or_null("CharmPicker")
	check(offered == 3 and picker != null and picker.find_children("Choice_*", "Control", true, false).size() == 3,
			"a new run offers 3 charms on the map")
	check(_press(picker, "ViewDeck") and picker.get_node("TeamScreen").tab == 1, "your deck opens over the charm choice")
	_check_on_screen(picker, "deck over the charm choice")
	picker.get_node("TeamScreen").free()
	check(run.charm_offer.size() == 3 and _take_offer(picker, "Choice_0") and run.charms.size() == 1 and run.charm_offer.is_empty(), "taking one seats it")
	await process_frame
	check(map.get_node_or_null("CharmPicker") == null, "the picker closes")
	run.add_charm(lib.charms[&"alloy"])
	var bar: Control = map.find_child("Charms", true, false)
	check(bar.get_child_count() == seats and bar.find_child("Charm_1", true, false).tooltip_text.contains("Alloy Charm")
			and not bar.find_child("Charm_1", true, false).get_meta(&"lit"), "five seats, unmet charms are dim")
	var first: CharmData = run.charms[0]
	check(_press(bar, "Charm_0") and _press(bar, "Charm_1") and run.charms[1] == first, "click two seats to reorder")
	bar._drop_on(Vector2.ZERO, {"charm_seat": 1}, 0)
	check(run.charms[0] == first, "or drag")
	bar.set_fight(_spell_sim().charm_rules)
	check(not _press(bar, "Charm_0") or bar.picked < 0, "no reordering in a fight")
	map.free()

	for id: StringName in lib.charms:
		if run.charms.size() < seats:
			run.add_charm(lib.charms[id])
	var spare: Array[CharmData] = run.random_charms(3)
	run.charm_offer = spare.duplicate()
	var host := Control.new()
	root.add_child(host)
	picker = load("res://scripts/ui/charm_picker.gd").open_offer(host)
	check(_take_offer(picker, "Choice_1") and run.charm_offer.size() == 3 and picker.find_child("Replace_0", true, false) != null,
			"with full seats it asks which to replace")
	check(_press(picker.find_child("Replace_2", true, false), "Tile") and run.charms[2] == spare[1] and run.charms.size() == seats, "and replaces that one")
	await process_frame
	run.charm_offer = run.random_charms(3)
	var before: Array = run.charms.duplicate()
	picker = load("res://scripts/ui/charm_picker.gd").open_offer(host)
	var skip_text := picker.find_child("Skip", true, false).find_child("Value", true, false) as Label
	check(skip_text != null and skip_text.text == "+%d" % lib.rules.charm_skip_gold, "the Skip button names the gold")
	var purse: int = run.gold
	_press(picker, "Skip")
	_press(picker, "Skip")
	check(run.gold == purse + lib.rules.charm_skip_gold, "it pays once")
	check(run.charm_offer.is_empty() and run.charms == before, "the offer can be skipped")
	host.free()

	run.charms.clear()
	run.gold = 999
	var shop: Control = load("res://scenes/screens/shop.tscn").instantiate()
	root.add_child(shop)
	await process_frame
	var packs: Array[StringName] = [&"charms"]
	shop.set("_packs", packs)
	shop._build()
	check(_press(_open_offer(shop, "Pack_0"), "Buy"), "the charm pack is for sale")
	picker = shop.get_node_or_null("CharmPicker")
	check(picker != null and run.gold == 999 - lib.rules.pack_price and _take_offer(picker, "Choice_0") and run.charms.size() == 1,
			"a charm pack gives one of three")
	await process_frame
	shop.free()
	run.charms.clear()
	run.deck.clear()
	lib.rules.charms_enabled = had_charms_enabled
	lib.rules.recipes_enabled = had_recipes_enabled


func _test_victory_count() -> void:
	var save := root.get_node("SaveManager")
	var records: Dictionary = save.records.duplicate()
	save.records.clear()
	save.records.merge({"damage": 10, "mult": 250, "gold": 5})
	var script: GDScript = load("res://scripts/ui/victory_panel.gd")
	check(script.is_overkill(true, 7.0, EncounterData.Kind.NORMAL) and not script.is_overkill(true, 7.1, EncounterData.Kind.NORMAL)
			and script.is_overkill(true, 11.0, EncounterData.Kind.ELITE) and script.is_overkill(true, 14.0, EncounterData.Kind.BOSS)
			and not script.is_overkill(false, 1.0, EncounterData.Kind.BOSS), "overkill thresholds")
	var unit := _sim([_hero("ember_knight", Vector2i(3, 5))], String(lib.encounters.keys()[0])).units[0]
	var row := {"unit": unit, "name": "A", "damage": 120, "taken": 0, "healing": 0, "blocked": 0, "shield": 0,
		"kills": 0, "by_type": {}, "alive": true}
	var team: Array[Dictionary] = [row]
	var none: Array[Dictionary] = []
	var panel: Control = script.new().setup(true, 5.2, 12, team, none, [], lib, 7.0, EncounterData.Kind.NORMAL, 0,
		[{"id": &"cards", "op": &"add", "amount": 6.0, "count": 1}])
	var paid := [0]
	panel.confirmed.connect(func() -> void: paid[0] += 1)
	root.add_child(panel)
	await process_frame
	check(panel.counting() and save.records["damage"] == 120 and save.records["mult"] == 700 and save.records["gold"] == 12,
		"the records are stored once, when the screen opens")
	panel.confirm()
	check(not panel.counting() and paid[0] == 0 and not panel.get("_collecting"), "a press during the count only finishes it")
	var damage := panel.find_child("ResultDamage", true, false)
	check(damage.find_child("Number", true, false).text == "120" and damage.find_child("NewBest", true, false).visible
			and panel.find_child("ResultMult", true, false).find_child("NewBest", true, false).visible
			and panel.find_child("ResultMult", true, false).find_child("Number", true, false).text == "x7.0"
			and panel.find_child("ResultMult", true, false).tooltip_text.contains("Combo +6.0"), "final numbers and records")
	check(panel.find_child("Flames", true, false).visible and damage.tooltip_text == "Overkill: won in 5.2 s", "flames on a fast win")
	panel.confirm()
	panel.confirm()
	check(paid[0] == 1, "then OK takes the gold")
	panel.free()
	panel = script.new().setup(false, 5.0, 0, team, none, [], lib, 9.0)
	root.add_child(panel)
	await process_frame
	panel.finish_count()
	check(save.records["mult"] == 700 and panel.find_child("Flames", true, false) == null
			and not panel.find_child("ResultMult", true, false).find_child("NewBest", true, false).visible, "a lost fight sets no records")
	panel.free()
	save.records.clear()
	save.records.merge(records)
	save.save_game()


func _test_victory_tabs() -> void:
	var save := root.get_node("SaveManager")
	var records: Dictionary = save.records.duplicate()
	var script: GDScript = load("res://scripts/ui/victory_panel.gd")
	var unit := _sim([_hero("ember_knight", Vector2i(3, 5))], String(lib.encounters.keys()[0])).units[0]
	var row := func(name: String, damage: int, taken: int, blocked: int, shield: int, healing: int) -> Dictionary:
		return {"unit": unit, "name": name, "damage": damage, "taken": taken, "healing": healing, "blocked": blocked,
			"shield": shield, "kills": 1, "by_type": {&"physical": damage}, "alive": true}
	var team: Array[Dictionary] = [row.call("Hitter", 90, 10, 0, 0, 0), row.call("Tank", 20, 80, 30, 12, 5)]
	var none: Array[Dictionary] = []
	var panel: Control = script.new().setup(true, 20.0, 12, team, none, [], lib)
	root.add_child(panel)
	await process_frame
	var name_of := func(node: String) -> String: return (panel.find_child(node, true, false).find_child("Name", true, false) as Label).text
	check(panel.tab == 0 and name_of.call("Team0") == "Hitter" and panel.find_child("Team0", true, false).find_child("Best", true, false) != null
			and panel.find_child("Team1", true, false).find_child("Best", true, false) == null, "Damage is the first tab, the best on top")
	var press := func(code: Key) -> void:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = true
		root.push_input(key)
	press.call(KEY_E)
	check(panel.tab == 1 and panel.counting() and panel.find_child("Team0", true, false) == null, "E opens Defense, also during the count")
	var tank: Node = panel.find_child("Defense0", true, false)
	var values: Array = ["Taken", "Block", "Healed"].map(func(n: String) -> String: return tank.find_child(n, true, false).find_child("Value", true, false).text)
	check(name_of.call("Defense0") == "Tank" and values == ["80", "12", "5"] and tank.find_child("Best", true, false) != null,
		"Defense shows taken, shielded and healed, the most on top: %s" % [values])
	var parts: GDScript = load("res://scripts/ui/fight_stats_panel.gd")
	var bar = parts.DamageBar.new()
	bar.size = Vector2(200, 18)
	bar.most = 30000
	bar.segments.assign([{"type": &"fire", "value": 28400}, {"type": &"water", "value": 100}])
	check(bar._get_tooltip(Vector2(10, 5)) == "Fire: 28,400" and bar.numbers().is_empty(), "a bar part names itself; no numbers in the monitor")
	bar.show_numbers = true
	bar.reveal = 0.5
	check(bar.numbers().is_empty(), "no numbers while the bar fills")
	bar.reveal = 1.0
	check(bar.numbers().size() == 1 and bar.numbers()[0]["text"] == "28,400", "a number where it fits")
	bar.size.y = 14
	check(bar.numbers().is_empty(), "none in a low bar")
	bar.free()
	press.call(KEY_Q)
	press.call(KEY_Q)
	check(panel.tab == 2 and panel.find_child("Legend", true, false) != null, "Q turns round to Sources")
	panel.free()
	team.clear()
	for i in BattleSim.BOARD_WIDTH * (BattleSim.BOARD_HEIGHT - BattleSim.PLAYER_FIRST_ROW) + 1:
		team.append(row.call("Hero %d" % i, i, i, 0, 0, 0))
	for count: int in [team.size(), 13, 2]:
		panel = script.new().setup(true, 20.0, 12, team.slice(0, count), none, [], lib)
		root.add_child(panel)
		for which in 2:
			panel.show_tab(which)
			await process_frame
			var window: Rect2 = (panel.find_child("Window", true, false) as Control).get_global_rect()
			var rects: Array = []
			for i in count:
				rects.append((panel.find_child("%s%d" % [["Team", "Defense"][which], i], true, false) as Control).get_global_rect())
			var clear := window.size == Vector2(1160, 464)
			for i in count:
				clear = clear and window.encloses(rects[i])
				for j in i:
					clear = clear and not rects[i].intersects(rects[j])
			check(clear, "%d entries fit in the window on tab %d" % [count, which])
		panel.free()
	save.records.clear()
	save.records.merge(records)
	save.save_game()


func _test_sound_setting() -> void:
	var save := root.get_node("SaveManager")
	var sfx := root.get_node("Sfx")
	var was_on: bool = save.sfx_on
	var was_volume: float = save.sfx_volume
	var control: Control = load("res://scripts/ui/music_control.gd").new()
	root.add_child(control)
	var toggle: Button = control.find_child("SoundToggle", true, false)
	toggle.pressed.emit()
	check(save.sfx_on != was_on and toggle.text == ("Sound: on" if save.sfx_on else "Sound: off"), "the sound toggle")
	var slider: HSlider = control.find_child("SoundRow", true, false).find_children("*", "HSlider", true, false)[0]
	slider.value = 0.35
	control.free() # Saves what still waits.
	save.sfx_volume = 0.9
	save.load_game()
	check(is_equal_approx(save.sfx_volume, 0.35) and save.sfx_on, "the sound volume is saved")
	sfx.set_enabled(was_on)
	sfx.set_volume(was_volume)
	save.save_game()


func _test_menu_buttons() -> void:
	check(ProjectSettings.get_setting("application/config/name") == "WispHalo"
			and OS.get_user_data_dir().ends_with("Godot/app_userdata/Autobattler"), "the new name keeps the old save folder")
	root.size = Vector2i(1280, 720)
	var saves: GDScript = load("res://scripts/autoload/run_save.gd")
	var path: String = saves.file_path
	saves.file_path = "user://test_menu_run.json"
	saves.clear()
	var open := func() -> Control:
		var menu: Control = load("res://scenes/screens/main_menu.tscn").instantiate()
		root.add_child(menu)
		return menu
	var menu: Control = open.call()
	await process_frame
	var hand: Control = menu.find_child("Hand", true, false)
	var new_game: Button = menu.find_child("NewGame", true, false)
	check(menu.find_child("Continue", true, false) == null and hand.main_button() == new_game and hand.selected_button() == new_game,
		"without a saved run New game is the main button")
	await _check_menu(menu, ["NewGame", "BuildDeck", "Unlocks", "Leaderboard", "Quit"])
	menu.free()
	# Looks like a save, but cannot be loaded.
	FileAccess.open(saves.file_path, FileAccess.WRITE).store_string(JSON.stringify({"version": 1, "screen": "map",
		"summary": {"class_name": "Warrior", "place": "Here", "floor": 3}, "state": {}, "objects": []}))
	menu = open.call()
	await process_frame
	hand = menu.find_child("Hand", true, false)
	var resume: Button = menu.find_child("Continue", true, false)
	new_game = menu.find_child("NewGame", true, false)
	check(resume != null and hand.main_button() == resume and hand.selected_button() == resume
			and resume.get_index() < new_game.get_index() and resume.tooltip_text == "Warrior · Here · fight 3"
			and new_game.tooltip_text != "", "Continue is the main button on a saved run")
	await _check_menu(menu, ["Continue", "NewGame", "BuildDeck", "Unlocks", "Leaderboard", "Quit"])
	resume = menu.find_child("Continue", true, false)
	resume.pressed.emit()
	await process_frame
	new_game = menu.find_child("NewGame", true, false)
	check(menu.find_child("Continue", true, false) == null and hand.main_button() == new_game
			and hand.selected_button() == new_game and hand.cards().size() == 5, "a broken save disappears from the menu")
	menu.free()
	saves.clear()
	saves.file_path = path
	var save := root.get_node("SaveManager")
	var was_played: String = save.last_played
	for pair: Array in [["warrior", "player_warrior"], ["mage", "player_mage"], ["", "player_warrior"]]:
		save.last_played = pair[0]
		menu = open.call()
		var scene: Control = menu.find_child("Scene", true, false)
		check(scene.art_of(&"Player").get_file() == pair[1] and scene.art_of(&"Boss") != "",
			"the last played class (%s) faces the final boss" % pair[0])
		menu.free()
	save.last_played = was_played
	var result: Control = load("res://scenes/screens/result.tscn").instantiate()
	root.add_child(result)
	check(result.find_child("NewRun", true, false).theme_type_variation == &"PrimaryButton"
			and result.find_child("MainMenu", true, false).theme_type_variation != &"PrimaryButton", "New run leads after a run")
	result.free()


## The hand of the main menu with the cards `names`, left to right: places, selection, hover,
## keys, sound, sizes and the islands behind it.
func _check_menu(menu: Control, names: Array) -> void:
	var hand: Control = menu.find_child("Hand", true, false)
	var cards: Array = hand.cards()
	var count := names.size()
	check(cards.map(func(c: Button) -> String: return String(c.name)) == names, "the hand holds %s" % [names])
	var ordered := true
	for i in range(1, count):
		ordered = ordered and cards[i].position.x > cards[i - 1].position.x and cards[i].get_index() > cards[i - 1].get_index()
	check(ordered, "the cards lie left to right")
	var start: Button = hand.selected_button()
	check(start == cards[0] and root.gui_get_focus_owner() == start, "the first card is selected and has focus at the start")
	var covered: Array[String] = []
	for i in count:
		var letters: PackedVector2Array = cards[i].get_global_transform() * cards[i].name_polygon()
		# Only cards to the right are drawn over this one.
		for j in range(i + 1, count):
			var other: PackedVector2Array = cards[j].get_global_transform() * cards[j].rest_polygon()
			if not Geometry2D.intersect_polygons(letters, other).is_empty():
				covered.append(String(cards[i].name))
	check(covered.is_empty(), "no neighbor covers a name at rest: %s" % [covered])

	var wash: Node = menu.find_child("Wash", true, false)
	var washes: GDScript = load("res://scripts/ui/menu_wash.gd")
	var scene: Control = menu.find_child("Scene", true, false)
	var deck: Button = menu.find_child("BuildDeck", true, false)
	deck.mouse_entered.emit()
	check(hand.selected_button() == deck and deck.z_index > 0
			and wash.get("_goal")[0] == Color(washes.MOODS[CardData.Element.WATER][0]), "hovering selects and changes the mood")
	check(scene.animation_of(&"Player") == &"cast", "the Player casts for Build deck")
	menu.find_child("NewGame", true, false).mouse_entered.emit()
	check(scene.animation_of(&"Player") == &"attack" and scene.animation_of(&"Boss") == &"cast",
		"the Player and the boss threaten each other for New game")
	check(menu.find_child("Stats", true, false) == null, "no stats in the corner")
	for card: Button in cards:
		# Points near the top, the middle and the left of the resting card.
		for point: Vector2 in [Vector2(96, 20), Vector2(96, 180), Vector2(40, 150)]:
			card.grab_focus()
			hand.advance(1.0)
			check(card._has_point(point), "%s keeps the hovered point after it rises" % card.name)
			for other: Button in cards:
				if other != card:
					var there: Vector2 = other.get_global_transform().affine_inverse() * (card.get_global_transform() * point)
					check(not other._has_point(there), "%s does not take the pointer from %s" % [other.name, card.name])
	for action: StringName in [&"ui_right", &"ui_left"]:
		cards[0].grab_focus()
		var seen := {}
		for i in count:
			var key := InputEventAction.new()
			key.action = action
			key.pressed = true
			root.push_input(key)
			seen[hand.selected] = true
		check(seen.size() == count and hand.selected == 0, "%s goes round all cards" % action)
	for action: StringName in [&"ui_up", &"ui_down"]:
		var key := InputEventAction.new()
		key.action = action
		key.pressed = true
		root.push_input(key)
		check(root.gui_get_focus_owner() == cards[0], "%s stays in the hand" % action)

	var before: Array[Vector2] = []
	var islands: Array[StringName] = [&"Island", &"Ember", &"Spire", &"Frost"]
	for island: StringName in islands:
		before.append(scene.island_offset(island))
	scene.advance(1.5)
	var moves: Array[Vector2] = []
	for i in islands.size():
		var move: Vector2 = scene.island_offset(islands[i]) - before[i]
		check(move.length() > 0.5 and moves.all(func(m: Vector2) -> bool: return not m.is_equal_approx(move)),
			"%s moves on its own" % islands[i])
		moves.append(move)

	var sound: Button = menu.find_child("Sound", true, false)
	var music: Control = menu.find_child("Music", true, false)
	check(not music.visible, "the volume controls start hidden")
	await _click(sound.get_global_rect().get_center())
	check(music.visible, "Sound opens the volume controls")
	await _click(music.get_global_rect().position + Vector2(4, 4))
	check(music.visible, "a click on the volume controls keeps them open")
	await _click(Vector2(100, 100))
	check(not music.visible, "a click elsewhere closes them")
	await _click(sound.get_global_rect().get_center())
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	root.push_input(escape)
	check(not music.visible, "Esc closes the volume controls")
	for window: Vector2 in [Vector2(1280, 720), Vector2(1024, 768), Vector2(1920, 1080)]:
		var frame := Control.new()
		frame.size = window
		root.add_child(frame)
		menu.reparent(frame, false)
		await process_frame
		var texts: Array[Rect2] = [sound.get_global_rect()]
		var clear := true
		for text: Rect2 in texts:
			clear = clear and Rect2(Vector2.ZERO, window).encloses(text)
		for card: Button in cards:
			card.grab_focus()
			hand.advance(1.0)
			for other: Button in cards:
				var shape: PackedVector2Array = other.raised_polygon() if other == card else other.rest_polygon()
				for point: Vector2 in other.get_global_transform() * shape:
					clear = clear and point.x >= 0.0 and point.x <= window.x
				for text: Rect2 in texts:
					var box := PackedVector2Array([text.position, Vector2(text.end.x, text.position.y), text.end,
						Vector2(text.position.x, text.end.y)])
					clear = clear and Geometry2D.intersect_polygons(box, other.get_global_transform() * shape).is_empty()
		check(clear, "cards and Sound stay apart and on the screen at %s" % window)
		menu.reparent(root, false)
		frame.free()
	cards[0].grab_focus()


func _test_player_figure() -> void:
	root.size = Vector2i(1280, 720)
	var run: Node = root.get_node("RunState")
	for id: StringName in [&"warrior", &"mage"]:
		var screen := await _battle_screen(0)
		if id == &"mage":
			screen.free()
			run.player_class = lib.classes[id]
			screen = load("res://scenes/screens/battle.tscn").instantiate()
			root.add_child(screen)
			await process_frame
		check(lib.classes[id].figure != null, "%s has a figure picture" % id)
		var figure: Control = screen.get("_you_figure")
		var area := figure.get_global_rect()
		check(Rect2(0, 360, 150, 220).encloses(area), "%s figure stays left of the island, above the You bar: %s" % [id, area])
		var rect := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
		var covered := 0
		for y in BattleSim.BOARD_HEIGHT:
			for x in BattleSim.BOARD_WIDTH:
				var top: Vector2 = load("res://scripts/ui/board_view.gd").cell_top(Vector2i(x, y))
				var diamond := PackedVector2Array([top, top + Vector2(60, 30), top + Vector2(0, 60), top + Vector2(-60, 30)])
				covered += Geometry2D.intersect_polygons(rect, diamond).size()
		check(covered == 0, "%s figure covers no board cell" % id)
		screen.call("open_place")
		screen.get("_team").call("put_down")
		await _click(area.get_center())
		check((screen.get("_team").get("summary") as Control).visible, "a click on the figure selects You (%s)" % id)
		screen.call("_deselect")
		screen.call("_start_fight")
		figure.animation = &""
		figure.advance(1.0)
		screen.call("_apply_events", [{"type": "attack", "unit": "player", "target": ""}] as Array[Dictionary])
		check(figure.animation == &"attack", "the figure attacks")
		figure.hurt()
		check(figure.animation == &"attack", "a hit does not cut off the attack")
		figure.cast()
		figure.attack()
		check(figure.animation == &"cast", "an attack does not cut off a cast")
		figure.advance(1.0)
		screen.call("_apply_events", [{"type": "lose_hp", "target": "player", "hp": 1, "amount": 1}] as Array[Dictionary])
		check(figure.animation == &"hurt", "damage to the player hurts the figure")
		figure.advance(0.31)
		figure.hurt()
		check(figure.animation == &"" or figure.get("_time") > 0.3, "hurt is not restarted right away")
		var chest: Vector2 = screen.get("_fx").to_global(screen.call("_token_center", "player"))
		check(area.has_point(chest), "projectiles aim at the figure")
		check(screen.call("_cell_of", "player") == BattleSim.PLAYER_CELL, "enemies turn to the player's cell")
		figure.die()
		figure.advance(1.0)
		figure.cast()
		check(figure.dead and figure.animation == &"", "a fallen player stays down")
		screen.free()
	# Sheets are optional, and each may have its own cell size.
	var bar: Control = load("res://scripts/ui/you_bar.gd").new().setup()
	var figure: Control = load("res://scripts/ui/player_figure.gd").new().setup(null, bar)
	root.add_child(bar)
	root.add_child(figure)
	figure.set("_sheets", {&"cast": ImageTexture.create_from_image(Image.create(8 * 64, 64, false, Image.FORMAT_RGBA8))})
	for anim: StringName in [&"attack", &"hurt"]:
		figure.call(anim)
		check(figure.animation == anim, "the figure moves without a %s sheet" % anim)
		figure.advance(1.0)
	figure.cast(2.0)
	figure.advance(0.1)
	var body: TextureRect = figure.get("_body")
	check((body.texture as AtlasTexture).region == Rect2(3 * 64, 0, 64, 64), "the sheet plays at the battle speed")
	figure.free()
	bar.free()
	# A sword held out to one side does not push the body off the rock.
	bar = load("res://scripts/ui/you_bar.gd").new().setup()
	var image := Image.create(80, 80, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(10, 10, 20, 70), Color.WHITE) # Body, feet around x = 20.
	image.fill_rect(Rect2i(30, 50, 40, 6), Color.WHITE) # Sword.
	figure = load("res://scripts/ui/player_figure.gd").new().setup(ImageTexture.create_from_image(image), bar)
	body = figure.get("_body")
	check(is_equal_approx(body.position.x + 20.0 * 2.0, figure.feet().x), "the feet stand on the rock, not the middle of the sword")
	figure.free()
	bar.free()


func _balance_report() -> void:
	print("\nWin rate, 4 starter heroes Lv1, no spells, 50 seeds:")
	for id: StringName in lib.encounters:
		var wins := 0
		var hp := 0
		var seconds := 0.0
		for s in 50:
			var sim := _sim([_hero("ember_knight", Vector2i(3, 5)), _hero("tide_guardian", Vector2i(2, 5)),
				_hero("shadow_rogue", Vector2i(4, 7)), _hero("thorn_archer", Vector2i(3, 9))], String(id), s)
			if sim.run_to_end() == "player":
				wins += 1
				hp += sim.commander.hp
			seconds += sim.tick / 10.0
		print("  %-14s %3d%%  avg player HP left %2d  avg %.0fs" % [id, wins * 2, hp / maxi(wins, 1), seconds / 50])


func _layout_sim(layout: BoardLayout, heroes: Array, encounter_id: String, seed_value: int = 1, act: int = 1) -> BattleSim:
	return BattleSim.new(lib.rules, 50, 50, heroes, lib.encounters[StringName(encounter_id)], 3, [] as Array[RelicData], seed_value, act,
		null, {}, layout)


## Every world has Lightning fights, on its own island and with its own music.
func _test_lightning_encounters() -> void:
	var kinds := {}
	for e: EncounterData in lib.encounters.values():
		if e.main_element() != CardData.Element.LIGHTNING:
			continue
		kinds[[e.kind, e.min_act]] = true
		for slot in e.enemies:
			var dir := "res://art/units/%s/" % slot.unit.id
			for file: String in ["south", "south-west", "walk", "attack", "cast"]:
				check(ResourceLoader.exists(dir + file + ".png"), "%s has %s art" % [slot.unit.id, file])
		var sim := _layout_sim(BoardLayout.for_fight(e.min_act, 1, e.main_element()), [_hero("ember_knight", Vector2i(3, 5))],
			String(e.id), 1, e.min_act)
		sim.run_to_end()
		check(sim.finished, "%s ends" % e.id)
	for wanted: Array in [[EncounterData.Kind.NORMAL, 1], [EncounterData.Kind.NORMAL, 2], [EncounterData.Kind.NORMAL, 3],
			[EncounterData.Kind.ELITE, 1], [EncounterData.Kind.ELITE, 2]]:
		check(kinds.has(wanted), "a Lightning fight of kind %d from world %d" % wanted)


## Every final boss has its own arena in every world, with its own sky, map picture and life in it.
func _test_boss_arenas() -> void:
	var life: GDScript = load("res://scripts/ui/arena_life.gd")
	var backdrop: GDScript = load("res://scripts/ui/battle_backdrop.gd")
	var found := 0
	for e: EncounterData in lib.encounters.values():
		if not e.final_boss:
			check(e.arena() == &"", "%s has no own arena" % e.id)
			continue
		found += 1
		for act in [1, 2, 3, 6]:
			var layout := BoardLayout.for_fight(act, 1, e.main_element(), e.arena())
			check(layout.id == e.id and layout.island == e.id and layout.spots.is_empty(), "%s: own arena without spots in world %d" % [e.id, act])
		check(life.ARENAS.has(e.id) and backdrop.OWN_SKIES.has(e.id), "%s: own sky with life in it" % e.id)
		for picture: String in ["sky_%s", "card_%s"]:
			check(ResourceLoader.exists("res://art/map/%s.png" % (picture % e.id)), "%s: %s" % [e.id, picture])
		for near: bool in [false, true]:
			var layer: Control = life.create(e.id, near)
			check(layer != null and layer.near == near, "%s: layer" % e.id)
			layer.free()
	check(found == life.ARENAS.size(), "an arena for every final boss")
	check(life.create(&"verdant", false) == null, "other islands have no such life")
	for i in life.BUTTERFLIES_NEAR:
		var sat := false
		var flew := false
		for step in 170:
			var rest: float = life.resting(i, step * 0.1)
			sat = sat or is_equal_approx(rest, 1.0)
			flew = flew or is_zero_approx(rest)
			if is_equal_approx(rest, 1.0):
				check(life.butterfly_at(i, step * 0.1, true).distance_to(life.FLOWERS[i]) < 1.0, "a butterfly sits on its flower")
			check(life.butterfly_at(i, step * 0.1, true).distance_to(life.butterfly_at(i, step * 0.1 + 0.02, true)) < 12.0, "a butterfly never jumps")
		check(sat and flew, "butterfly %d flies and rests" % i)
	check(is_zero_approx(life.hand_alpha(0.0)) and life.hand_alpha(2.0) > 0.99 and is_zero_approx(life.hand_alpha(life.HAND_SECONDS)),
		"the ghost hands fade in and out")
	for i in life.HANDS:
		check(load("res://scripts/ui/board_view.gd").point_to_cell(life.hand_at(i)) != Vector2i(-1, -1), "ghost hand %d comes out of the floor" % i)


## Every fight is on the battlefield of its element, under a sky that fits, in every world.
func _test_element_battlefields() -> void:
	var islands := {CardData.Element.EARTH: ["verdant"], CardData.Element.FIRE: ["ember"], CardData.Element.DARK: ["spire"],
		CardData.Element.LIGHTNING: ["storm"], CardData.Element.LIGHT: ["light"], CardData.Element.WATER: ["water", "frost"]}
	var backdrop: GDScript = load("res://scripts/ui/battle_backdrop.gd")
	for e: EncounterData in lib.encounters.values():
		var element := e.main_element()
		check(islands.has(element), "%s has an element with a battlefield" % e.id)
		if e.final_boss or not islands.has(element):
			continue
		for act in [1, 2, 3, 4, 5, 6]:
			for floor_number in range(1, 5):
				var layout := BoardLayout.for_fight(act, floor_number, element, e.arena())
				var family := String(layout.island).get_slice("_", 0)
				check(islands[element].has(family), "%s is on %s in world %d" % [e.id, layout.id, act])
				check(layout.spots.size() == mini((act - 1) % 4, 2), "%s: number of debuff spots in world %d" % [layout.id, act])
				if family != "frost":
					check(backdrop.sky_name(layout.island, act) == family, "%s: sky of its island" % layout.id)
	var graveyard: EncounterData = lib.encounters[&"graveyard"]
	check(BoardLayout.for_fight(1, 4, graveyard.main_element()).id == &"spire_cross_1", "the Graveyard is on the Dark battlefield in world 1")
	check(backdrop.sky_name(&"frost", 3) == "spire", "the ice island has the sky of the world")


## HaloWisp floats around the Light sky: always in sight, never jumping, clear of the corners.
func _test_light_wisp(backdrop: GDScript) -> void:
	var inside := true
	var smooth := true
	var facings := {}
	var sky := Rect2(220, 80, 840, 130)
	for i in 6000:
		var at: Vector2 = backdrop.wisp_at(i * 0.1)
		inside = inside and sky.has_point(at)
		smooth = smooth and at.distance_to(backdrop.wisp_at((i + 1) * 0.1)) < 12.0
		facings[backdrop.wisp_facing(i * 0.1)] = true
	check(inside, "HaloWisp stays in the sky")
	check(smooth, "HaloWisp floats without jumps")
	check(facings.has("east") and facings.has("west"), "HaloWisp faces the way it goes")


func _test_board_layouts() -> void:
	for names: Array in BoardLayout.WORLDS:
		for layout_id: StringName in names:
			check(BoardLayout.LAYOUTS.has(layout_id), "world layout %s exists" % layout_id)
	check(BoardLayout.for_fight(4, 1).id == &"light" and BoardLayout.for_fight(5, 2).id == &"verdant_steps", "the Eternal cycles through the layouts")
	var lightning := CardData.Element.LIGHTNING
	check(BoardLayout.for_fight(1, 2, lightning).id == &"storm" and BoardLayout.for_fight(3, 1, lightning).id == &"storm_3"
		and BoardLayout.for_fight(4, 1, lightning).id == &"storm_3" and BoardLayout.for_fight(6, 1, lightning).id == &"storm_2", "Lightning fights are on the storm island in every world")
	check(BoardLayout.for_fight(2, 1, CardData.Element.LIGHT).id == &"light_2" and BoardLayout.for_fight(1, 1, CardData.Element.WATER).id == &"water",
		"Light and Water fights have their own island")
	_test_element_battlefields()
	_test_boss_arenas()
	# Loaded here: these scripts need the autoloads, which don't exist yet when this file compiles.
	var board_view: GDScript = load("res://scripts/ui/board_view.gd")
	var backdrop: GDScript = load("res://scripts/ui/battle_backdrop.gd")
	check(is_equal_approx(board_view.glow_alpha(0.0), board_view.GLOW_MIN)
		and is_equal_approx(board_view.glow_alpha(board_view.GLOW_SECONDS / 2.0), board_view.GLOW_MAX), "the floor lines dim and brighten")
	_test_light_wisp(backdrop)
	_test_lightning_encounters()
	var full := BattleSim.BOARD_WIDTH * BattleSim.BOARD_HEIGHT
	for layout_id: StringName in BoardLayout.LAYOUTS:
		var layout := BoardLayout.of(layout_id)
		check(layout.spots.size() <= 2,
			"%s: number of debuff spots" % layout_id)
		for cell: Vector2i in layout.spots:
			check(cell.y < BattleSim.PLAYER_FIRST_ROW, "%s: only debuffs, on the enemy half" % layout_id)
			check(layout.has_cell(cell), "%s: spot %s is on the floor" % [layout_id, cell])
		for e: EncounterData in lib.encounters.values():
			for s in e.enemies:
				check(layout.has_cell(s.cell), "%s: %s enemy at %s is on the floor" % [layout_id, e.id, s.cell])
		var reached: Array[Vector2i] = [Vector2i(3, 5)]
		var index := 0
		while index < reached.size():
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var cell := reached[index] + Vector2i(dx, dy)
					if layout.has_cell(cell) and not reached.has(cell):
						reached.append(cell)
			index += 1
		check(reached.size() == full - layout.gone.size(), "%s: the floor is one piece" % layout_id)

		var off := 0
		var encounters: Array = lib.encounters.keys()
		encounters.sort()
		for seed_value in 12:
			# The corner heroes stand on a missing cell in the cut-off layouts.
			var sim := _layout_sim(layout, [_hero("ember_knight", Vector2i(0, 9)), _hero("grove_warden", Vector2i(6, 9)),
				_hero("ember_knight", Vector2i(3, 5)), _hero("grove_warden", Vector2i(2, 7))],
				String(encounters[seed_value % encounters.size()]), seed_value, 3)
			sim.start()
			var cells: Dictionary = {}
			for unit in sim.units:
				cells[unit.cell] = true
			check(cells.size() == sim.units.size(), "%s: everyone starts on an own cell" % layout_id)
			while not sim.finished:
				step(sim)
				for unit in sim.units:
					off += int(unit.is_alive() and not layout.has_cell(unit.cell))
		check(off == 0, "%s: no unit ever stands on a missing cell (%d)" % [layout_id, off])

	# A wall with one hole at the side: walking straight at the foe ends against it.
	var wall := BoardLayout.plain()
	for x in range(0, 6):
		wall.gone[Vector2i(x, 5)] = true
		wall.gone[Vector2i(x, 6)] = true
	var sim := _layout_sim(wall, [_hero("ember_knight", Vector2i(0, 7))], "slimes")
	sim.start()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	for enemy in sim.living(BattleSim.Team.ENEMY):
		enemy.stun_ticks = 100000
		if enemy != foe:
			enemy.hp = 0
	foe.cell = Vector2i(0, 4)
	for i in 300:
		if sim.cells_apart(hero.cell, foe.cell) <= hero.attack_range:
			break
		step(sim)
	check(sim.cells_apart(hero.cell, foe.cell) <= hero.attack_range, "a melee hero walks around a gap to its foe")


func _test_floor_spots() -> void:
	var heroes := func() -> Array: return [_hero("ember_knight", Vector2i(3, 5)), _hero("grove_warden", Vector2i(2, 8))]
	var a := _layout_sim(null, heroes.call(), "slimes", 5, 2)
	var b := _layout_sim(BoardLayout.of(&"verdant"), heroes.call(), "slimes", 5, 2)
	var log_a := a.start()
	var log_b := b.start()
	while not a.finished:
		log_a.append_array(step(a))
	while not b.finished:
		log_b.append_array(step(b))
	check(str(log_a) == str(log_b) and a.rng.state == b.rng.state, "a plain layout changes nothing")

	var layout := BoardLayout.plain()
	layout.spots = {Vector2i(3, 9): BoardLayout.Spot.MIRE, Vector2i(4, 9): BoardLayout.Spot.EMBER}
	var sim := _layout_sim(layout, [_hero("ember_knight", Vector2i(6, 9))], "slimes")
	sim.start()
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	hero.max_hp = 1000
	hero.hp = 520
	sim.take_events()
	sim.place_unit(hero, Vector2i(4, 9))
	sim._tick_spot(hero)
	check(hero.hp == 520 - int(round(1000 * lib.rules.spot_ember_percent / 100.0)), "Ember burns once per turn")
	hero.hp = 1
	sim._tick_spot(hero)
	check(not hero.is_alive(), "Ember can kill")
	hero.hp = 500
	sim.take_events()
	sim.place_unit(hero, Vector2i(6, 9))
	check(sim.take_events().any(func(e: Dictionary) -> bool: return e["type"] == "spot" and not e["on"]), "stepping off is reported")
	var interval := sim._attack_interval(hero)
	sim.place_unit(hero, Vector2i(3, 9))
	check(is_equal_approx(sim.turn_ticks() / sim._attack_interval(hero), sim.turn_ticks() / interval - 0.5), "Mire: slower attacks")
	check(sim.spot_of(sim.commander) == -1, "You stand on no spot")
	var enemy: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	enemy.cell = Vector2i(4, 9)
	check(sim.spot_of(enemy) == BoardLayout.Spot.EMBER, "a debuff spot works on enemies too")


func _test_boss_tiles() -> void:
	var counts := {}
	for tile: BuffTileData in lib.buff_tiles.values():
		counts[[tile.zone, tile.tier]] = counts.get([tile.zone, tile.tier], 0) + 1
		check(tile.icon != null and not tile.describe().contains("{"), "%s: icon and numbers in the text" % tile.id)
		check(tile.rule != &"" or not tile.mods.is_empty(), "%s does something" % tile.id)
		for stat: String in tile.mods:
			check(tile.values.has(tile.mods[stat]), "%s: value of %s" % [tile.id, stat])
	check(lib.buff_tiles.size() == 61 and counts.size() == 9, "61 tiles over three zones and tiers")
	for layout_id: StringName in BoardLayout.LAYOUTS:
		for zone: UnitData.Zone in BoardLayout.TILE_CELLS:
			for cell: Vector2i in BoardLayout.TILE_CELLS[zone]:
				check(BoardLayout.of(layout_id).has_cell(cell) and BattleSim.is_player_cell(cell) and BattleSim.zone_of_row(cell.y) == zone,
					"%s: tile cell %s lies in its zone" % [layout_id, cell])

	var run := _fresh_run()
	run.start_run(lib.classes[&"warrior"], 5)
	_starters(run)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.BOSS:
			run.current_node = id
	run.map[run.current_node].encounter = lib.encounters[&"slimes"]
	check(run.board_layout().tiles.is_empty(), "no tiles before the first boss")
	for count in range(1, 5):
		run.finish_battle("player", 50)
		var zones: Array = run.tile_offer.map(func(t: BuffTileData) -> int: return t.zone)
		check(zones == ([0, 1, 2] if count <= 3 else []), "boss %d offers a tile per zone: %s" % [count, zones])
		check(run.tile_offer.all(func(t: BuffTileData) -> bool: return t.tier == count), "boss %d offers tier %d" % [count, count])
		run.add_buff_tile(lib.buff_tiles[&"iron_tile"] if count > 1 else lib.buff_tiles[&"death_ray"])
		check(run.buff_tiles.size() == mini(count - 1, 3), "only an offered tile can be taken")
		if count <= 3:
			run.add_buff_tile(run.tile_offer[0])
		check(run.buff_tiles.size() == mini(count, 3) and run.board_layout().tiles.size() == mini(count, 3), "tiles after boss %d" % count)
	run.start_run(lib.classes[&"warrior"], 6)
	check(run.buff_tiles.is_empty(), "a new run starts without tiles")


func _test_buff_tile_rules() -> void:
	var cell := Vector2i(3, 6)
	# A melee hero without a bar of its own on the tile, two bare enemies.
	var make := func(id: String, encounter: String = "golem_pair", with_ally: bool = false) -> BattleSim:
		var layout := BoardLayout.plain()
		layout.tiles[cell] = lib.buff_tiles[StringName(id)]
		var heroes := [_hero("ember_knight", cell)]
		if with_ally:
			heroes.append(_hero("thorn_archer", Vector2i(4, 6)))
		var sim := BattleSim.new(lib.rules, 50, 50, heroes, lib.encounters[StringName(encounter)], 1, [], 1, 1, null, {}, layout)
		for unit in sim.units:
			_clear_defenses(unit)
			unit.crit_chance = 0
			unit.on_hit_effects.clear()
			unit.ability_effects = []
			if unit.team == BattleSim.Team.ENEMY:
				unit.hp = 1000
				unit.max_hp = 1000
		return sim
	var foes := func(sim: BattleSim) -> Array[BattleUnit]: return sim.living(BattleSim.Team.ENEMY)
	var hit := func(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int = 100, basic: bool = false) -> int:
		var before := target.hp + target.block
		sim.deal_damage(source, target, amount, basic)
		return before - target.hp - target.block
	var skill := func(sim: BattleSim, amount: int = 100) -> int:
		var effect := DamageEffect.new()
		effect.amount = amount
		effect.target = Effect.Target.ENEMY
		var hero := sim.units[0]
		hero.ability_effects = [effect]
		hero.target = sim.living(BattleSim.Team.ENEMY)[0]
		var before := hero.target.hp
		sim.cast_all(hero)
		return before - sim.living(BattleSim.Team.ENEMY)[0].hp
	var events := func(sim: BattleSim, type: String) -> int:
		return sim.take_events().filter(func(e: Dictionary) -> bool: return e["type"] == type).size()

	# Plain mods and the "tile" event.
	var sim: BattleSim = make.call("sharp_edge")
	var hero := sim.units[0]
	check(hero.mod_of("crit") == 10.0 and hero.tile.id == &"sharp_edge", "a tile's mods reach its hero")
	check(sim.start().filter(func(e: Dictionary) -> bool: return e["type"] == "tile").size() == 1, "the tile is announced at the start")

	sim = make.call("wooden_barricade")
	var plain := _sim([_hero("ember_knight", cell)], "golem_pair").units[0].max_hp
	check(sim.units[0].max_hp == plain + 80 and sim.units[0].hp == plain + 80, "barricade adds max HP")
	var wounded := _hero("ember_knight", cell)
	wounded["card"].wound = 0.5
	var layout := BoardLayout.plain()
	layout.tiles[cell] = lib.buff_tiles[&"throne_of_the_colossus"]
	hero = BattleSim.new(lib.rules, 50, 50, [wounded], lib.encounters[&"golem_pair"], 1, [], 1, 1, null, {}, layout).units[0]
	check(hero.max_hp == int(round(plain * 1.4)) and absi(hero.hp * 2 - hero.max_hp) <= 2 and hero.mod_of("unstoppable") > 0.0,
		"throne keeps the wounded share")

	sim = make.call("vantage_point")
	check(sim.units[0].attack_range == 2, "vantage point adds range")
	sim = make.call("sharpshooter_nest")
	hero = sim.units[0]
	sim.start()
	for i in 20:
		step(sim)
	check(hero.attack_range == 3 and hero.cell == cell, "the nest never walks")

	sim = make.call("pebble_shield")
	sim.start()
	check(sim.units[0].block == 1 and sim.units[0].get_status(BattleUnit.Status.THORNS) == 4, "pebble shield starts with block")
	check(sim._sources.rows().any(func(r: Dictionary) -> bool: return r["kind"] == &"tile" and r["id"] == &"pebble_shield" and r["shield"] == 1),
		"the victory screen can show what the tile did")

	sim = make.call("artillery_tower")
	hero = sim.units[0]
	foes.call(sim)[0].cell = Vector2i(3, 0)
	foes.call(sim)[1].cell = Vector2i(3, 5)
	check(hero.attack_range == 99 and hit.call(sim, hero, foes.call(sim)[0]) == 130 and hit.call(sim, hero, foes.call(sim)[1]) == 100,
		"far enemies take more")
	sim = make.call("blood_trail")
	foes.call(sim)[0].hp = 400
	check(hit.call(sim, sim.units[0], foes.call(sim)[0]) == 110 and hit.call(sim, sim.units[0], foes.call(sim)[1]) == 100, "low enemies take more")
	sim = make.call("eclipse_point")
	foes.call(sim)[0].cell = Vector2i(0, 0)
	foes.call(sim)[1].cell = Vector2i(6, 0)
	check(hit.call(sim, sim.units[0], foes.call(sim)[0]) == 135, "a lone enemy takes more")
	foes.call(sim)[1].cell = Vector2i(1, 0)
	check(hit.call(sim, sim.units[0], foes.call(sim)[0]) == 100, "not with a neighbour")

	# Crits.
	sim = make.call("razor_edge")
	hero = sim.units[0]
	var foe: BattleUnit = foes.call(sim)[0]
	foe.cell = Vector2i(3, 5)
	check(hit.call(sim, hero, foe, 100, true) == 100, "no backstab from the front")
	foe.target = foes.call(sim)[1]
	check(hit.call(sim, hero, foe, 100, true) == 150, "backstab on a busy enemy")
	sim = make.call("perfect_precision")
	hero = sim.units[0]
	hero.attacks_made = 3
	check(hit.call(sim, hero, foes.call(sim)[0], 100, true) == 300, "every third attack is a mega crit")
	sim = make.call("chrono_cut")
	hero = sim.units[0]
	hero.max_mana = 50
	hero.mana = 0
	hero.crit_chance = 100
	hit.call(sim, hero, foes.call(sim)[0], 10, true)
	check(hero.mana == GameRules.charge_share(5), "a crit gives charge")
	sim = make.call("void_blade")
	foes.call(sim)[0].block = 500
	check(hit.call(sim, sim.units[0], foes.call(sim)[0], 100, true) == 100, "attacks ignore Block")
	sim = make.call("twin_blade")
	hero = sim.units[0]
	sim.take_events()
	sim._attack(hero, foes.call(sim)[0])
	check(events.call(sim, "damage") == 2, "the first attack strikes twice")
	sim._attack(hero, foes.call(sim)[0])
	check(events.call(sim, "damage") == 1, "only the first")

	# Mana and skills.
	sim = make.call("primordial_star")
	hero = sim.units[0]
	check(hero.max_mana == 0 or hero.mana == hero.max_mana - 1, "full mana at the start")
	var class_hero := _class_heroes()[0]
	for entry: Array in [["water_drop", 0.9, 0], ["primordial_star", 1.0, 100], ["mana_crystal", 1.0, 50]]:
		layout = BoardLayout.plain()
		layout.tiles[cell] = lib.buff_tiles[StringName(entry[0])]
		var with: BattleUnit = BattleSim.new(lib.rules, 50, 50, [{"card": CardInstance.new(class_hero, 3), "cell": cell}],
			lib.encounters[&"slimes"], 1, [], 1, 1, null, {}, layout).units[0]
		var bare: BattleUnit = _sim([{"card": CardInstance.new(class_hero, 3), "cell": cell}], "slimes").units[0]
		check(with.max_mana == int(round(bare.max_mana * entry[1])), "%s bar" % entry[0])
		if entry[2] > 0:
			check(with.mana == mini(maxi(bare.mana, with.max_mana * entry[2] / 100), with.max_mana - 1), "%s start" % entry[0])
	layout = BoardLayout.plain()
	layout.tiles[cell] = lib.buff_tiles[&"mana_spring"]
	hero = BattleSim.new(lib.rules, 50, 50, [{"card": CardInstance.new(class_hero, 3), "cell": cell}],
		lib.encounters[&"slimes"], 1, [], 1, 1, null, {}, layout).units[0]
	check(is_equal_approx(hero.charge_rate, 1.15), "mana spring charges faster")

	sim = make.call("death_ray")
	check(skill.call(sim) == 250 and skill.call(sim) == 100, "only the first skill is a death ray")
	sim = make.call("overload")
	check(skill.call(sim) == 100 and skill.call(sim) == 100 and skill.call(sim) == 150, "every third skill crits")
	sim = make.call("triple_shot")
	foes.call(sim)[0].block = 1000
	var through: int = skill.call(sim)
	foes.call(sim)[0].block = 1000
	var hp: int = foes.call(sim)[0].hp
	hit.call(sim, sim.units[0], foes.call(sim)[0], 100)
	check(through == 50 and foes.call(sim)[0].hp == hp, "half of a skill ignores Block, attacks do not: %d" % through)
	sim = make.call("chain_reaction")
	var other: BattleUnit = foes.call(sim)[1]
	skill.call(sim)
	check(1000 - other.hp == 50 and other.mark == CardData.Element.NEUTRAL, "the skill jumps once, without a mark")
	sim = make.call("double_cast")
	hero = sim.units[0]
	sim.start()
	foe = foes.call(sim)[0]
	for unit: BattleUnit in foes.call(sim):
		unit.stun_ticks = 1000
	hero.stun_ticks = 1000
	var first: int = skill.call(sim)
	var before := foe.hp
	for i in 30:
		step(sim)
	check(first == 100 and before - foe.hp == 70, "the skill echoes once at 70%%, got %d" % (before - foe.hp))

	sim = make.call("hunting_hawk")
	foe = foes.call(sim)[0]
	sim._attack(sim.units[0], foe)
	sim._attack(sim.units[0], foe)
	check(foe.mod_of("speed") == -0.5, "attacks slow, without stacking")
	sim = make.call("super_toxin")
	hero = sim.units[0]
	foe = foes.call(sim)[0]
	foe.cell = Vector2i(3, 5)
	sim._attack(hero, foe)
	check(foe.get_status(BattleUnit.Status.POISON) == 1 and hit.call(sim, foe, hero, 40) == 30, "poisoned enemies hit softer")
	before = foe.hp
	sim.tile_rules.on_turn_end(sim)
	check(foe.hp < before, "and lose HP every turn: %d" % (before - foe.hp))

	# Survival.
	sim = make.call("alchemist_pool")
	sim.add_status(sim.units[0], BattleUnit.Status.BURN, 5)
	sim.add_status(sim.units[0], BattleUnit.Status.POISON, 5)
	check(sim.units[0].statuses.is_empty(), "no burn or poison")
	sim = make.call("unbreakable_fort")
	check(hit.call(sim, foes.call(sim)[0], sim.units[0], 40) == 20, "the fort halves damage at first")
	sim.tick = 60
	check(hit.call(sim, foes.call(sim)[0], sim.units[0], 40) == 40, "then not")
	sim = make.call("diamond_crust")
	hero = sim.units[0]
	before = hero.hp
	for i in 3:
		sim._attack(foes.call(sim)[0], hero)
		if i == 1:
			check(hero.hp == before, "two attacks do nothing")
	check(hero.hp < before, "the third one hits")
	sim = make.call("crystal_colossus")
	foe = foes.call(sim)[0]
	hit.call(sim, foe, sim.units[0], 40)
	check(1000 - foe.hp == 14, "damage is reflected")
	sim = make.call("celestial_bastion", "golem_pair", true)
	hero = sim.units[0]
	var ally := sim.units[1]
	ally.block = 0
	before = hero.hp
	check(hit.call(sim, foes.call(sim)[0], ally, 30) == 21 and before - hero.hp == 7 and ally.block == 0, "the guardian takes a share")
	sim = make.call("lionheart")
	hero = sim.units[0]
	sim.lose_hp(hero, 100000, "Burn")
	sim.lose_hp(hero, 100000, "Burn")
	check(hero.hp == 1, "cannot die")
	sim.tick = sim.turn_ticks()
	sim.lose_hp(hero, 100000, "Burn")
	check(not hero.is_alive(), "until the time is up")
	sim = make.call("regen_core")
	hero = sim.units[0]
	hero.max_hp = 1000
	hero.hp = 1000
	sim.deal_damage(foes.call(sim)[0], hero, 810)
	check(hero.hp == 310, "heals once at 20%%: %d" % hero.hp)
	sim.deal_damage(foes.call(sim)[0], hero, 220)
	check(hero.hp == 90, "only once")
	sim = make.call("time_reversal")
	hero = sim.units[0]
	sim.place_unit(hero, Vector2i(0, 5))
	sim.deal_damage(foes.call(sim)[0], hero, 100000)
	check(hero.hp == int(round(hero.max_hp * 0.4)) and hero.cell == cell, "rewinds to the tile")
	sim.deal_damage(foes.call(sim)[0], hero, 100000)
	check(not hero.is_alive(), "once")
	sim = make.call("blood_king_tile")
	hero = sim.units[0]
	sim.heal(hero, 30)
	check(hero.block == 1, "overheal becomes 1 Block")
	sim.heal(hero, 100000)
	check(hero.block == 1, "once per turn")
	sim = make.call("bloodstone")
	hero = sim.units[0]
	hero.hp = 1
	foes.call(sim)[0].cell = Vector2i(3, 5)
	hit.call(sim, hero, foes.call(sim)[0], 100, true)
	check(hero.hp == 6, "melee lifesteal")
	sim = make.call("lifewood_root")
	hero = sim.units[0]
	hero.hp = 1
	sim._sync_spots()
	check(hero.mod_of("regen") == 15.0, "regen while low")
	hero.hp = hero.max_hp
	sim._sync_spots()
	check(hero.mod_of("regen") == 0.0, "off again")

	# Deaths and executes.
	sim = make.call("altar_of_the_martyr")
	hero = sim.units[0]
	foe = foes.call(sim)[0]
	foe.cell = Vector2i(3, 4)
	foes.call(sim)[1].cell = Vector2i(0, 0)
	sim.lose_hp(hero, 100000, "Burn")
	check(1000 - foe.hp == int(round(hero.max_hp * 0.25)) and foes.call(sim)[1].hp == 1000, "explodes on death")
	sim = make.call("ascension", "golem_pair", true)
	sim.lose_hp(sim.units[1], 100000, "Burn")
	check(sim.units[0].mod_of("strength") == 7.0 and sim.units[0].mod_of("speed") == 0.5, "grows when an ally dies")
	sim = make.call("execution_mark")
	foe = foes.call(sim)[0]
	foe.hp = 200
	hit.call(sim, sim.units[0], foe, 60)
	check(not foe.is_alive(), "a hit executes below 15%")
	sim = make.call("throne_of_death", "golem_pair", true)
	foe = foes.call(sim)[0]
	foe.hp = 300
	sim.lose_hp(foe, 60, "Poison")
	check(not foe.is_alive() and sim.units[0].stats["kills"] == 1, "throne of death executes for its hero")
	sim = make.call("flashing_phantom")
	hero = sim.units[0]
	var weak: BattleUnit = foes.call(sim)[1]
	weak.hp = 500
	weak.cell = Vector2i(1, 2)
	foes.call(sim)[0].hp = 1
	hit.call(sim, hero, foes.call(sim)[0])
	check(hero.cell == Vector2i(1, 1) and hero.target == weak, "teleports behind the weakest after a kill")
	sim = make.call("warm_ash")
	foes.call(sim)[0].cell = Vector2i(3, 5)
	foes.call(sim)[1].cell = Vector2i(0, 0)
	sim.tile_rules.on_turn_end(sim)
	check(foes.call(sim)[0].hp == 950 and foes.call(sim)[1].hp == 1000, "burn aura")

	# Movement.
	sim = make.call("gust")
	hero = sim.units[0]
	hero.move_ticks = 7
	check(hero.mod_of("dodge") == 10.0 and sim.tile_rules.step_factor(sim, hero) < 1.0, "gust: faster steps")
	sim = make.call("war_drum")
	hero = sim.units[0]
	check(hero.mod_of("speed") == 0.0 and sim.tile_rules.step_factor(sim, hero) < 1.0 and hero.mod_of("speed") == 1.0,
		"faster steps and attacks from the first step off the tile")
	sim = make.call("speed_crystal")
	check(sim.units[0].mod_of("strength") == 5.0, "movement speed becomes Strength")
	sim = make.call("night_hunt")
	hero = sim.units[0]
	hero.hp = 1
	sim._sync_spots()
	check(hero.mod_of("speed") == 0.5 and hero.mod_of("lifesteal") == 20.0, "night hunt wakes up when low")

	# Every tile on a hero in act 3; starting elsewhere changes nothing.
	var heroes := _class_heroes()
	var ids := lib.buff_tiles.keys()
	ids.sort()
	var encounters := ["golem_march", "imp_legion", "void_lich"]
	for i in ids.size():
		var tile: BuffTileData = lib.buff_tiles[ids[i]]
		var spot: Vector2i = BoardLayout.TILE_CELLS[tile.zone][0]
		for seed_value in 3:
			var floor_layout := BoardLayout.for_fight(3, seed_value + 1)
			floor_layout.add_tiles([tile] as Array[BuffTileData])
			var team := [{"card": CardInstance.new(heroes[(i + seed_value * 7) % heroes.size()], 4), "cell": spot},
				{"card": CardInstance.new(heroes[(i * 3 + 11) % heroes.size()], 3), "cell": spot + Vector2i(1, 0)}]
			var run := BattleSim.new(lib.rules, 50, 50, team, lib.encounters[StringName(encounters[seed_value])], 10, [], seed_value + 1, 3,
				null, {}, floor_layout)
			run.run_to_end()
			check(run.finished, "%s: a fight ends" % tile.id)
		var away: Array[String] = []
		for with_tile: bool in [true, false]:
			var floor_layout := BoardLayout.plain()
			if with_tile:
				floor_layout.add_tiles([tile] as Array[BuffTileData])
			var run := BattleSim.new(lib.rules, 50, 50, [{"card": CardInstance.new(heroes[i % heroes.size()], 3), "cell": Vector2i(0, 6)}],
				lib.encounters[&"golem_pair"], 1, [], 9, 1, null, {}, floor_layout)
			var log := run.start()
			while not run.finished:
				log.append_array(step(run))
			check(run.tile_rules == null and run.units[0].tile == null, "%s: nothing elsewhere" % tile.id)
			away.append(str(log))
		check(away[0] == away[1], "%s: same fight without standing on it" % tile.id)
