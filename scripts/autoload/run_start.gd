class_name RunStart
extends RefCounted
## A new run: resets every state variable and deals the starting cards.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## `p_deck` replaces the saved deck of the class.
static func start_run(run: Node, p_class: PlayerClassData, p_seed: int = 0, p_deck: Array[CardData] = []) -> void:
	run.tutorial = TutorialRun.new()
	run.chooses_cards = true
	run.rules = CardDB.rules
	BossRuleData.worlds = run.rules.worlds_per_run
	run.owns_save = false
	run.player_class = p_class
	run.player_skills = SaveManager.get_player_skills(run.player_class)
	run.ultimate_charge = 0.0
	run.awakening_seen = 0
	run._noted_fight = Vector2i(-1, -1)
	run.seed_value = p_seed if p_seed != 0 else int(Time.get_unix_time_from_system())
	run.rng.seed = run.seed_value
	run.max_hp = run.player_class.max_hp
	run.hp = run.max_hp
	run.gold = run.player_class.starting_gold
	run.deck.clear()
	run.recipe_slot.clear()
	run.fallen.clear()
	run._rolled_gold = -1
	run.last_interest = 0
	run.last_fast_gold = 0
	run._pace_noted = false
	run.rewards_done = false
	run.shop_rerolls = 0
	run.retrained = false
	run.shop_locked = false
	run.shop_kept = {}
	run.pack_state = PackRules.new()
	run.starter_levels = StarterLevels.new()
	run.theft = RunSteal.new()
	run.quota = RarityQuota.new()
	run.quota.begun = true
	run.board.clear()
	run.relics.clear()
	run.relics_off.clear()
	run.items_off.clear()
	run.last_off = PackedStringArray()
	run.relic_stacks.clear()
	run.fight_log.clear()
	run.bosses_beaten = 0
	run.chest_turns = 0
	run.chest_seconds = 0.0
	run.chest_par_turns = 0
	run.boss_chest = {}
	run.fight_rating = {}
	run.found_cards.clear()
	run.world_unlocks.clear()
	run.spare_finds.clear()
	run.afflictions.clear()
	run.blessings.clear()
	run.last_curse_text = ""
	run.pending_level_ups.clear()
	run._acquired_heroes.clear()
	run._granted.clear()
	run._companions.clear()
	run.totem_offer.clear()
	run.last_unlocked_class = &""
	run.merges_left = 0 # The first merge comes after the first fight.
	run.act = 1
	run.you = CardInstance.new()
	run.you.is_you = true
	run.pending_picks.clear()
	run.used_encounters.clear()
	run.used_tricks.clear()
	run.start_element = CardData.Element.NEUTRAL
	run.start_relic_exclude.assign(SaveManager.last_start_relics)
	run.bans.clear()
	run.boss_swaps = 0
	run.has_ban_breaker = false
	run.last_gold_lost = 0
	run._fight_sim = null
	run._deal_starting_cards(SaveManager.get_deck(run.player_class) if p_deck.is_empty() else p_deck)
	for card in run.player_class.starting_extras:
		run._add_or_merge(card)
	if run.rules.start_relic_enabled:
		run._queue_pick(&"relic", &"start")
	run.current_node = -1
	_join_deck(run)
	run.gems_earned = 0
	run.pending_relic_choice = false
	run.floor_offset = 0
	run.cleared_all_acts = false
	run.pending_next_act = false
	run.card_raise = false
	run.final_boss_id = SaveManager.next_boss()
	run.boss_ids.clear()
	RunMap.draw_bosses(run)
	run._update_you_slots()
	RunMap.generate_map(run)
	RunMap.roll_bans(run)
	run.active = true
	run.changed.emit()


## You start with all combat cards. Heroes and gear wait in the reserve for the picks, and so
## do the cards of a later world.
static func _deal_starting_cards(run: Node, cards: Array[CardData]) -> void:
	run.reserve.clear()
	var shuffled := cards.filter(func(c: CardData) -> bool: return c.fits_class(run._class_id()))
	for i in range(shuffled.size() - 1, 0, -1):
		var j: int = run.rng.randi_range(0, i)
		var tmp: CardData = shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp
	for card: CardData in shuffled:
		if not card.is_combat_card() or card.min_act > run.act:
			run.reserve.append(card)
			continue
		run._add_or_merge(card)
		if run.player_class.own_cards.has(card):
			run.deck.back().own_card = true


## A class with a hero or item limit has no start pick for it: those of its deck join at once.
static func _join_deck(run: Node) -> void:
	if run.player_class.hero_limit > 0 and run.places_heroes():
		for data: CardData in run.reserve.filter(run._is_hero):
			run.acquire(data, true)
			run.starter_levels.note(data) # After, so joining takes no shop level.
	else:
		run._queue_pick(&"deck_hero", &"start")
	if run.player_class.item_limit > 0:
		for data: CardData in run.reserve.filter(func(c: CardData) -> bool: return c.is_gear()):
			run.acquire(data)
	else:
		run._queue_pick(&"deck_skill", &"start")
