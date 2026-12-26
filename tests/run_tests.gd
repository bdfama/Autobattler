extends SceneTree
## Headless tests. Run from the project folder:
##   godot --headless --path . -s tests/run_tests.gd
## Exit code 0 = all passed. Also prints a balance report.
## Four times faster, the same tests: bash tests/run_parallel.sh
## (PART=1/4 runs every fourth test; ONLY=fusion runs the tests with that in their line below.)
## This file holds the list and the shared helpers. The tests are in tests/core/ (by topic) and tests/*_tests.gd.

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
	if _mine(): _group("cards").test_content_loads()
	if _mine(): _group("cards").test_default_deck()
	if _mine(): _group("cards").test_classes()
	if _mine(): _group("cards").test_perks()
	if _mine(): _group("cards").test_curses()
	if _mine(): _group("battle_rules").test_mana_and_abilities()
	if _mine(): _group("battle_rules").test_acts_and_seasons()
	if _mine(): _group("battle_rules").test_wounds_and_nasty_enemies()
	if _mine(): _with_hero_pairs(func() -> void: _group("cards").test_skills_and_combos())
	if _mine(): _group("cards").test_bench_and_bag()
	if _mine(): _group("cards").test_spell_upgrades_and_passives()
	if _mine(): _group("cards").test_deck_comes_back()
	if _mine(): _group("cards").test_descriptions()
	if _mine(): _group("save").test_notes()
	if _mine(): _group("battle_rules").test_damage_block_thorns()
	if _mine(): _group("battle_rules").test_units_fight_and_move()
	if _mine(): _group("battle_rules").test_no_heroes_hits_player()
	if _mine(): _group("battle_rules").test_enemies_walk_to_player()
	if _mine(): _group("battle_rules").test_nothing_left_to_do()
	if _mine(): await _group("battle_rules").test_screen_skips_lost_fight()
	if _mine(): _group("battle_rules").test_energy_regen()
	if _mine(): _without_mult_gain(func() -> void: _group("spells").test_spells_and_relics())
	if _mine(): _group("battle_rules").test_combat_stats()
	if _mine(): _group("battle_rules").test_twelve_terms()
	if _mine(): _group("battle_rules").test_deterministic()
	if _mine(): _group("victory").test_fight_stats()
	if _mine(): _group("victory").test_source_stats()
	if _mine(): _group("victory").test_victory_judging()
	if _mine(): await _group("victory").test_victory_screen()
	if _mine(): _group("unit_looks").test_board_geometry()
	if _mine(): _group("unit_looks").test_bars_below_header() # board bars
	if _mine(): _group("unit_looks").test_low_health_sound() # board sounds
	if _mine(): _group("unit_looks").test_aim_geometry()
	if _mine(): _group("unit_looks").test_damage_bar()
	if _mine(): _group("unit_looks").test_unit_sprite()
	if _mine(): _group("unit_looks").test_unit_looks()
	if _mine(): _group("unit_looks").test_enemy_art()
	if _mine(): _group("unit_looks").test_boss_size()
	if _mine(): _group("unit_looks").test_ui_style()
	if _mine(): _group("unit_looks").test_rules_text()
	if _mine(): _group("battle_rules").test_hit_count_passives()
	if _mine(): _group("merging").test_you_and_gem_lock()
	if _mine(): _group("merging").test_origins_and_merging()
	if _mine(): _group("merging").test_merge_takes_board_spot()
	if _mine(): await _with_templates(func() -> void: _group("merging").test_merge_part_pick())
	if _mine(): _with_hero_pairs(func() -> void: _group("merging").test_skill_fusing())
	if _mine(): _group("battle_rules").test_every_encounter_ends()
	if _mine(): _group("map_and_boards").test_board_layouts()
	if _mine(): _group("map_and_boards").test_floor_spots()
	if _mine(): _group("elements").test_element_wheel()
	if _mine(): _group("elements").test_element_of_merged_heroes()
	if _mine(): _group("elements").test_neutral_hero_relics()
	if _mine(): _without_mult_gain(func() -> void: _group("elements").test_reactions())
	if _mine(): _group("elements").test_combo_types()
	if _mine(): _group("skills").test_player_skills()
	if _mine(): _group("skills").test_come_at_me_skills()
	if _mine(): _group("mult").test_bridge_card_mult()
	if _mine(): await _with_templates(func() -> void: await _group("skills").test_player_skill_bar())
	if _mine(): _group("mult").test_mult_damage()
	if _mine(): _group("mult").test_mult_gain()
	if _mine(): await _with_templates(func() -> void: _group("skills").test_skill_cards())
	if _mine(): _group("spells").test_you_fights()
	if _mine(): await _with_templates(func() -> void: _with_hero_pairs(func() -> void: _group("skills").test_hybrids_and_fused_skills()))
	if _mine(): _group("spells").test_prepared_cards()
	if _mine(): _group("relics").test_you_relics()
	if _mine(): _group("relics").test_rule_relics(0)
	if _mine(): _group("relics").test_rule_relics(1)
	if _mine(): _group("relics").test_rule_relics(2)
	if _mine(): _group("relics").test_rule_relics(3)
	if _mine(): _group("relics").test_relic_balance_rules()
	if _mine(): _group("relics").test_trigger_relics()
	if _mine(): _group("relics").test_unlimited_relics()
	if _mine(): _group("relics").test_relic_growth()
	if _mine(): _group("relics").test_relic_offers()
	if _mine(): _group("shop_screen").test_spell_offers()
	if _mine(): _group("shop_screen").test_shop_services()
	if _mine(): await _group("relics").test_relic_screen()
	if _mine(): await _group("screens").test_run_header()
	if _mine(): await _with_templates(func() -> void: _with_hero_pairs(func() -> void: _group("merging").test_merge_popup()))
	if _mine(): await _with_templates(func() -> void: await _group("merging").test_merge_choice())
	if _mine(): _group("merging").test_fusion_fx()
	if _mine(): await _with_hero_pairs(func() -> void: await _group("merging").test_merge_morph())
	if _mine(): _group("elements").test_effect_icons()
	if _mine(): _group("elements").test_term_list()
	if _mine(): _group("relics").test_rarity_marks()
	if _mine(): _with_hero_pairs(_without_mult_gain.bind(func() -> void: _group("elements").test_reaction_numbers()))
	if _mine(): await _group("screens").test_placement_spots()
	if _mine(): await _group("screens").test_missing_cells_on_screen()
	if _mine(): await _group("screens").test_battle_steps()
	if _mine(): await _with_templates(func() -> void: await _group("screens").test_placement_under_details())
	if _mine(): await _group("screens").test_battle_speed()
	if _mine(): await _group("screens").test_hero_row()
	if _mine(): await _with_templates(func() -> void: _group("skills").test_skill_popups())
	if _mine(): await _with_templates(func() -> void: _group("skills").test_class_heroes())
	if _mine(): await _with_templates(func() -> void: _group("skills").test_aimed_skills())
	if _mine(): _group("spells").test_light_root_shock()
	if _mine(): _group("spells").test_aimed_spells()
	if _mine(): _without_mult_gain(func() -> void: _group("spells").test_spell_effects())
	if _mine(): await _group("spells").test_spell_screens()
	if _mine(): await _group("map_and_boards").test_map_screen()
	if _mine(): await _group("screens").test_team_screen()
	if _mine(): await _group("map_and_boards").test_player_selection()
	if _mine(): _group("map_and_boards").test_loose_icons()
	if _mine(): await _group("shop_screen").test_place_screens()
	if _mine(): await _group("shop_screen").test_shop_reroll_and_pack()
	if _mine(): await _group("shop_screen").test_offer_popup_texts()
	if _mine(): await _group("victory").test_victory_interest()
	if _mine(): await _group("music").test_music()
	if _mine(): preload("res://tests/hero_kit_tests.gd").new(self).run() # kits
	if _mine(): preload("res://tests/bought_level_tests.gd").new(self).run() # bought_level: arrivals, Retrain, merged level-ups
	if _mine(): await load("res://tests/bought_level_ui_tests.gd").new(self).run() # bought_level ui: Retrain in the shop, merged level-up panel
	if _mine(): await _with_templates(func() -> void: preload("res://tests/steer_tests.gd").new(self).run()) # steer
	if _mine(): load("res://tests/gear_relic_tests.gd").new(self).run() # gear and element relics
	if _mine(): load("res://tests/flat_number_tests.gd").new(self).run() # flatnumbers
	if _mine(): load("res://tests/legendary_item_tests.gd").new(self).run() # legendary items
	if _mine(): load("res://tests/start_relic_tests.gd").new(self).run() # start relics
	if _mine(): load("res://tests/stolen_item_tests.gd").new(self).run() # stolen_items
	if _mine(): await _with_templates(func() -> void: await load("res://tests/build_relic_tests.gd").new(self).run()) # build_relics
	if _mine(): load("res://tests/spirit_card_tests.gd").new(self).run() # spirit_cards
	if _mine(): load("res://tests/slow_card_tests.gd").new(self).run() # slow_cards
	if _mine(): load("res://tests/relic_flat_tests.gd").new(self).run() # relicflat
	if _mine(): load("res://tests/david_tests.gd").new(self).run() # david: prices, fast win gold, one hero, ready decks
	if _mine(): await _with_templates(func() -> void: preload("res://tests/fusion_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: preload("res://tests/reach_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: preload("res://tests/reach_heal_tests.gd").new(self).run()) # reach_heal
	if _mine(): preload("res://tests/warrior_card_tests.gd").new(self).run()
	if _mine(): preload("res://tests/build_card_tests.gd").new(self).run()
	if _mine(): load("res://tests/skill_line_tests.gd").new(self).run() # skill lines, live damage
	if _mine(): await load("res://tests/detonate_say_tests.gd").new(self).run() # detonate_say: HaloWisp on a Detonate
	if _mine(): load("res://tests/surge_tests.gd").new(self).run() # surge: element surges
	if _mine(): await load("res://tests/round_ui_tests.gd").new(self).run() # round_ui: banner, peek, both rounds
	if _mine(): await load("res://tests/eternal_panel_ui_tests.gd").new(self).run() # eternal_panel_ui: panels stay clear of the bench and buttons
	if _mine(): await load("res://tests/surge_ui_tests.gd").new(self).run() # surge_ui: banner, pictures, glow
	if _mine(): await _with_templates(func() -> void: await preload("res://tests/pick_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: preload("res://tests/mage_battle_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: await preload("res://tests/fight_screen_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: await load("res://tests/five_points_ui_tests.gd").new(self).run()) # five_points_ui
	if _mine(): await load("res://tests/prep_screen_tests.gd").new(self).run() # prep: equip screen and hero row
	if _mine(): await _with_templates(func() -> void: await load("res://tests/pickup_ui_tests.gd").new(self).run()) # pickup: a click only picks a card or skill up
	if _mine(): await load("res://tests/bench_ui_tests.gd").new(self).run() # bench ui
	if _mine(): await _with_templates(func() -> void: await load("res://tests/field_notes_tests.gd").new(self).run()) # field notes
	if _mine(): await load("res://tests/plate_merge_tests.gd").new(self).run() # plate and merge
	if _mine(): await _with_templates(func() -> void: await load("res://tests/enemy_list_tests.gd").new(self).run()) # enemy_list: tiles, targets, details
	if _mine(): await _with_templates(func() -> void: await load("res://tests/ally_list_tests.gd").new(self).run()) # ally_list: your heroes left of the field
	if _mine(): await _with_templates(func() -> void: await load("res://tests/panel_dock_tests.gd").new(self).run()) # panel_dock: panels move and close
	if _mine(): preload("res://tests/card_look_tests.gd").new(self).run()
	if _mine(): preload("res://tests/map_text_tests.gd").new(self).run() # map_text: no levels on the map, card names centered
	if _mine(): await load("res://tests/player_setup_tests.gd").new(self).run()
	if _mine(): await load("res://tests/deck_code_tests.gd").new(self).run()
	if _mine(): await load("res://tests/deck_editor_tests.gd").new(self).run() # deck_editor
	if _mine(): await _with_templates(func() -> void: load("res://tests/granted_card_tests.gd").new(self).run())
	if _mine(): preload("res://tests/fight_deck_tests.gd").new(self).run()
	if _mine(): await _with_templates(func() -> void: preload("res://tests/turns_tests.gd").new(self).run()) # turns
	if _mine(): await _with_templates(func() -> void: preload("res://tests/formula_tests.gd").new(self).run())
	if _mine(): await _with_templates(func() -> void: preload("res://tests/lasting_tests.gd").new(self).run()) # lasting
	if _mine(): preload("res://tests/block_turns_tests.gd").new(self).run() # block_turns
	if _mine(): preload("res://tests/poison_tests.gd").new(self).run() # poison
	if _mine(): load("res://tests/blow_limit_tests.gd").new(self).run() # blow_limit
	if _mine(): await preload("res://tests/enemy_plan_tests.gd").new(self).run() # enemy_plans
	if _mine(): preload("res://tests/turn_forecast_tests.gd").new(self).run() # turn_forecast
	if _mine(): preload("res://tests/back_row_tests.gd").new(self).run() # back_row
	if _mine(): load("res://tests/cleric_enemy_tests.gd").new(self).run() # cleric: enemy heals and cleanses
	if _mine(): load("res://tests/call_tests.gd").new(self).run() # call_tests: enemies that call more enemies
	if _mine(): await load("res://tests/call_ui_tests.gd").new(self).run() # call_ui: their tokens in the battle
	if _mine(): await preload("res://tests/danger_ui_tests.gd").new(self).run() # danger_ui
	if _mine(): await _with_templates(func() -> void: await load("res://tests/hero_loss_ui_tests.gd").new(self).run()) # hero_loss: tags over heroes, faces, fallen words
	if _mine(): await _with_templates(func() -> void: preload("res://tests/ban_trick_battle_tests.gd").new(self).run()) # ban battle, trick, hunters
	if _mine(): await _with_templates(func() -> void: preload("res://tests/mark_tests.gd").new(self).run()) # mark: enemies that go for You
	if _mine(): await _with_templates(func() -> void: preload("res://tests/ultimate_tests.gd").new(self).run()) # ultimate: meter, ultimates, signatures
	if _mine(): await _with_templates(func() -> void: await preload("res://tests/ultimate_ui_tests.gd").new(self).run()) # ultimate_ui: meter, show, choices, setup, popup
	if _mine(): preload("res://tests/mage_run_tests.gd").new(self).run()
	if _mine(): preload("res://tests/run_structure_tests.gd").new(self).run()
	if _mine(): preload("res://tests/ban_run_tests.gd").new(self).run() # bans and tricks
	if _mine(): preload("res://tests/run_choice_tests.gd").new(self).run() # choices ahead, fallen heroes
	if _mine(): load("res://tests/buy_back_tests.gd").new(self).run() # buy_back: once, a level lower
	if _mine(): preload("res://tests/shop_tests.gd").new(self).run() # shop after every fight
	if _mine(): load("res://tests/starter_level_tests.gd").new(self).run() # starter_level: one shop level per world
	if _mine(): load("res://tests/tutorial_tests.gd").new(self).run() # tutorial
	if _mine(): await load("res://tests/tutorial_ui_tests.gd").new(self).run() # tutorial_ui
	if _mine(): preload("res://tests/item_rule_tests.gd").new(self).run() # item_rule: items once, several Legendaries
	if _mine(): preload("res://tests/run_build_tests.gd").new(self).run() # run build: start relic, prices, boss epics, shop fit
	if _mine(): await load("res://tests/shop_ui_tests.gd").new(self).run() # shop screen and lock
	if _mine(): await load("res://tests/offer_fit_ui_tests.gd").new(self).run() # offer_fit: close-up text stays inside
	if _mine(): await load("res://tests/choice_screen_tests.gd").new(self).run() # choice screens
	if _mine(): await preload("res://tests/mage_ui_tests.gd").new(self).run()
	if _mine(): await load("res://tests/run_structure_ui_tests.gd").new(self).run()
	if _mine(): await load("res://tests/world_screen_tests.gd").new(self).run() # world screen, heal
	if _mine(): await load("res://tests/short_run_ui_tests.gd").new(self).run() # short_run_ui: start relic, fits, fast win, ready decks, hero swap, pace
	if _mine(): await load("res://tests/live_number_ui_tests.gd").new(self).run() # live_number_ui: live damage on cards, SKILL lines
	if _mine(): await load("res://tests/ban_ui_tests.gd").new(self).run() # ban_ui: bans and tricks on map and shop
	if _mine(): await load("res://tests/ban_fight_ui_tests.gd").new(self).run() # ban_fight_ui: bans and tricks in the battle
	if _mine(): preload("res://tests/final_boss_tests.gd").new(self).run()
	if _mine(): preload("res://tests/boss_rule_tests.gd").new(self).run()
	if _mine(): preload("res://tests/boss_skill_tests.gd").new(self).run()
	if _mine(): preload("res://tests/tipping_point_tests.gd").new(self).run() # tipping_point: Tipping Point, the growing Moth Empress
	if _mine(): preload("res://tests/legend_tests.gd").new(self).run() # legends: Stolen Hour, Déjà Vu, Prism Night, Army of the Fallen, Reckoning, Shared Fate
	if _mine(): preload("res://tests/passive_tests.gd").new(self).run() # passives: passives of enemies
	if _mine(): load("res://tests/passive_run_tests.gd").new(self).run() # passive_run: boss and Elite passives on the map
	if _mine(): await load("res://tests/tipping_ui_tests.gd").new(self).run() # tipping_point_ui: the preview, her gains
	if _mine(): await load("res://tests/legend_ui_tests.gd").new(self).run_all() # legend_ui: the Legendary cards and passives on screen
	if _mine(): preload("res://tests/round_tests.gd").new(self).run() # rounds
	if _mine(): preload("res://tests/round_run_tests.gd").new(self).run() # round_run
	if _mine(): load("res://tests/eternal_run_tests.gd").new(self).run() # eternal_run
	if _mine(): preload("res://tests/eternal_fight_tests.gd").new(self).run() # eternal_fight
	if _mine(): preload("res://tests/content_json_tests.gd").new(self).run()
	if _mine(): preload("res://tests/fx_list_tests.gd").new(self).run()
	if _mine(): preload("res://tests/recipe_run_tests.gd").new(self).run()
	if _mine(): preload("res://tests/recipe_tests.gd").new(self).run()
	if _mine(): preload("res://tests/terms_tests.gd").new(self).run() # terms
	if _mine(): await _with_templates(func() -> void: preload("res://tests/card_rules_tests.gd").new(self).run()) # card_rules
	if _mine(): await _with_templates(func() -> void: preload("res://tests/card_effects_tests.gd").new(self).run()) # card_effects
	if _mine(): preload("res://tests/gold_tests.gd").new(self).run() # gold
	if _mine(): preload("res://tests/unlock_facts_tests.gd").new(self).run() # unlockfacts
	if _mine(): preload("res://tests/boss_sprite_tests.gd").new(self).run()
	if _mine(): await preload("res://tests/boss_fx_tests.gd").new(self).run() # boss fx
	if _mine(): await load("res://tests/run_end_tests.gd").new(self).run()
	if _mine(): preload("res://tests/run_log_tests.gd").new(self).run()
	if _mine(): preload("res://tests/fight_log_tests.gd").new(self).run() # fight_log
	if _mine(): preload("res://tests/chest_tests.gd").new(self).run() # chest
	if _mine(): preload("res://tests/card_find_tests.gd").new(self).run() # card find
	if _mine(): load("res://tests/deck_helper_tests.gd").new(self).run() # deck_helper
	if _mine(): await load("res://tests/deck_helper_ui_tests.gd").new(self).run() # deck_helper_ui
	if _mine(): load("res://tests/quota_tests.gd").new(self).run() # quota: fair rarity
	if _mine(): preload("res://tests/unlock_tests.gd").new(self).run() # unlock: rules, finds, old saves
	if _mine(): preload("res://tests/deed_tests.gd").new(self).run() # unlock: deed cards
	if _mine(): await load("res://tests/chest_ui_tests.gd").new(self).run() # chest screen
	if _mine(): await load("res://tests/relic_column_ui_tests.gd").new(self).run() # relic_column: one click takes a relic
	if _mine(): await load("res://tests/card_find_ui_tests.gd").new(self).run() # card find screen
	if _mine(): await load("res://tests/pause_menu_tests.gd").new(self).run() # pause
	if _mine(): preload("res://tests/guide_size_tests.gd").new().run(self) # guides
	if _mine(): await _group("mult").test_mult_view()
	if _mine(): await _with_templates(func() -> void: await _group("skills").test_skill_aiming())
	if _mine(): await load("res://tests/notes25dec_ui_tests.gd").new(self).run() # notes25dec_ui
	if _mine(): load("res://tests/strong_weak_ui_tests.gd").new(self).run() # strong_weak_ui
	if _mine(): await preload("res://tests/recipe_ui_tests.gd").new(self).run()
	if _mine(): await load("res://tests/map_choice_tests.gd").new(self).run()
	if _mine(): await preload("res://tests/fusion_fx_tests.gd").new(self).run()
	if _mine(): preload("res://tests/bench_run_tests.gd").new(self).run() # bench_run
	if _mine(): preload("res://tests/figure_name_tests.gd").new(self).run() # figure_name: texts name DAVID or GWYN, never You
	if _mine(): load("res://tests/bench_battle_tests.gd").new(self).run() # bench_battle
	if _mine(): load("res://tests/money_passive_tests.gd").new(self).run() # money_passive
	if _mine(): load("res://tests/wisp_card_tests.gd").new(self).run() # wisp_cards
	if _mine(): await load("res://tests/perfect_fx_tests.gd").new(self).run() # perfect
	if _mine(): await load("res://tests/cheer_fx_tests.gd").new(self).run() # cheer
	if _mine(): await load("res://tests/wisp_card_fx_tests.gd").new(self).run() # wisp_card_fx
	if _mine(): await load("res://tests/wisp_stage_tests.gd").new(self).run() # wisp_stage
	if _mine(): await _group("victory").test_victory_count()
	if _mine(): await _group("victory").test_victory_tabs()
	if _mine(): _group("music").test_sound_setting()
	if _mine(): await _group("music").test_menu_buttons()
	if _mine(): await preload("res://tests/portrait_ui_tests.gd").new(self).run() # portrait_ui: David on the plate
	if _mine(): _group("save").test_run_save()
	if _mine(): _group("save").test_card_locks()
	if _mine(): _group("save").test_shelved_cards()
	if _mine(): _group("save").test_missing_content()
	if _mine(): load("res://tests/adventure_tests.gd").new(self).run() # adventure
	if _mine(): await load("res://tests/adventure_ui_tests.gd").new(self).run() # adventure ui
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


## A topic file of tests/core/, loaded once the autoloads exist. Takes the runner like the other test files.
func _group(topic: String) -> RefCounted:
	return load("res://tests/core/%s_tests.gd" % topic).new(self)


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


## A passive skill with only flat stats, for tests.
func _plain_gear(attack: int, hp: int) -> CardData:
	var data := CardData.new()
	data.id = &"plain_gear"
	data.kind = CardData.Kind.SKILL
	data.bonus_attack = attack
	data.bonus_hp = hp
	return data


func press_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)


func _clear_defenses(unit: BattleUnit) -> void:
	unit.block = 0
	unit.start_block = 0.0
	unit.element = CardData.Element.NEUTRAL
	unit.skill_factor = 1.0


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
	run.bosses_beaten = 0
	run.pending_level_ups.clear()
	run._acquired_heroes.clear()
	run.you = CardInstance.new()
	run.you.is_you = true
	run._update_you_slots()
	return run


func _fill(sim: BattleSim, unit: BattleUnit) -> void:
	unit.mana = 0
	unit.charge_carry = 0
	sim.gain_mana(unit, unit.max_mana)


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


## A plain relic of the given rarity, with a rule when `rule` is set.
func plain_relic(id: String, rarity: CardData.Rarity, rule: bool = false) -> RelicData:
	var relic := RelicData.new()
	relic.id = StringName(id)
	relic.rarity = rarity
	if rule:
		relic.effects.append(RuleRelicEffect.new())
	return relic


## The UI scripts use the autoloads, so they are loaded at run time.
func _press(node: Node, child: String) -> bool:
	var button := node.find_child(child, true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true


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


func _center(screen: Control, cell: Vector2i) -> Vector2:
	return screen.get("_board").call("cell_center", cell)


func make_effect(effect: Effect, values: Dictionary) -> Effect:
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


func _check_on_screen(screen: Control, what: String) -> void:
	var area := Rect2(0, 0, 1280, 720)
	var out := screen.find_children("*", "Button", true, false) + screen.find_children("Section_*", "Control", true, false)
	out = out.filter(func(c: Node) -> bool: return (c as Control).is_visible_in_tree() and not area.encloses((c as Control).get_global_rect()))
	check(out.is_empty(), "%s stays on screen: %s" % [what, ", ".join(out.map(func(c: Node) -> String: return "%s %s" % [c.name, (c as Control).get_global_rect()]))])


## The team of a fresh run: two heroes and a skill, from the picks.
func starters(run: Node) -> void:
	for extra in 2: # The picks of the start, then one more hero.
		while not run.next_pick().is_empty():
			run.take_pick(0)
		if extra == 0:
			run._queue_pick(&"deck_hero")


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


## Not pass/fail: win rate of a basic board (4 starting heroes, no spells) per encounter.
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
