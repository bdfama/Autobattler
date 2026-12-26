class_name RunRewards
extends RefCounted
## What a fight gives and how it ends: battle gold, fight rating, boss chest, finishing a battle,
## reward cards, relics and the end of the run.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## Gold for winning the current fight. The victory screen shows it before finish_battle() pays it out.
## `earned`: what heroes and cards earned during the fight (BattleSim.gold_earned), counted by the first call.
static func roll_battle_gold(run: Node, earned: int = 0) -> int:
	if run._rolled_gold < 0:
		var encounter: EncounterData = run.current_encounter()
		run._rolled_gold = roundi(run.rng.randi_range(encounter.gold_min, encounter.gold_max) * run.rules.gold_factor) \
				+ run.perk_bonus(&"gold_per_win") + earned
		if run.is_elite_node():
			run._rolled_gold += run.rules.epic_bonus_gold
	return run._rolled_gold


## Call once for a won fight, before finish_battle(): the turns played and the real seconds
## they took count toward the next boss chest and rate this fight's card reward.
static func note_pace(run: Node, turns: int, play_seconds: float) -> void:
	run.chest_turns += turns
	run.chest_seconds += play_seconds
	var par := ChestRating.par_turns(run.rules, run.current_encounter().kind) + opening_par(run)
	run.chest_par_turns += par
	run.fight_rating = ChestRating.rate(run.rules, turns, play_seconds, par)
	run._pace_noted = true
	run._pace_turns = turns


## Gold for winning the current fight in this many turns; 0 without a turn count.
static func fast_gold(run: Node, turns: int) -> int:
	if turns <= 0 or run.current_encounter() == null:
		return 0
	return maxi(fast_turns(run) - turns, 0) * run.rules.fast_win_gold


## The turn limit of fast_gold(): that of the fight's kind, plus the par turns of its opening.
static func fast_turns(run: Node) -> int:
	if run.current_encounter() == null:
		return 0
	var kind := clampi(run.current_encounter().kind, 0, run.rules.fast_win_turns.size() - 1)
	return run.rules.fast_win_turns[kind] + opening_par(run)


## Par turns that round 1 adds to the current fight; 0 with one round.
static func opening_par(run: Node) -> int:
	var opening: EncounterData = run.map[run.current_node].opening if run.current_node >= 0 else null
	return ChestRating.par_turns(run.rules, opening.kind) if opening != null else 0


## The class (ChestRating.Grade) the card reward follows: the boss chest's, else the last fight's.
static func reward_grade(run: Node) -> int:
	var rating: Dictionary = run.fight_rating if run.boss_chest.is_empty() else run.boss_chest
	return int(rating.get("grade", ChestRating.Grade.C))


## The chest class so far (ChestRating.rate), {} when no fight was noted since the last chest.
static func chest_progress(run: Node) -> Dictionary:
	if run.chest_par_turns <= 0:
		return {}
	return ChestRating.rate(run.rules, run.chest_turns, run.chest_seconds, run.chest_par_turns)


## Fills boss_chest, pays its gold and starts counting anew. Class C without noted pace.
static func open_chest(run: Node) -> void:
	var chest := chest_progress(run)
	if chest.is_empty():
		chest = {"turns": 0, "seconds": 0.0, "par_turns": 0, "turn_grade": ChestRating.Grade.C,
				"time_grade": ChestRating.Grade.C, "grade": ChestRating.Grade.C}
	var grade: int = chest["grade"]
	chest["gold"] = run.rules.chest_gold[grade]
	chest["relic_options"] = run.rules.chest_relic_options[grade]
	chest["legendary_relics"] = run.rules.chest_legendary_relics[grade]
	chest["card_options"] = run.rules.chest_card_options[grade]
	chest["card_picks"] = run.rules.chest_card_picks[grade]
	chest["act"] = run.act_name()
	run.gold += run.rules.chest_gold[grade]
	run.boss_chest = chest
	run.chest_turns = 0
	run.chest_seconds = 0.0
	run.chest_par_turns = 0


## Called after a battle. Returns the next screen.
## A win in Eternal gives only gold: no rewards screen, the map after a fight and the shop after a boss.
## `player_hp`: the Player's HP at the end of the fight, in fight points (PlayerHp).
## `wounds`: CardInstance -> fraction of HP missing for heroes that survived.
## `seconds`: length of the fight, -1 if unknown.
static func finish_battle(run: Node, winner: String, player_hp: int, downed: Array[CardInstance] = [], wounds: Dictionary = {},
		seconds: float = -1.0) -> String:
	# Taken before fallen heroes leave the board.
	var team_print := fingerprint(run)
	var team_changed: bool = run._team_fingerprint != "" and team_print != run._team_fingerprint
	run._team_fingerprint = team_print
	run._granted.clear()
	run.merges_left = run.rules.merges_per_fight
	run.hp = mini(PlayerHp.to_hp(player_hp), run.max_hp)
	# Damage stays on heroes until it is healed.
	for hero: CardInstance in wounds:
		if not hero.offstage:
			hero.wound = clampf(wounds[hero], 0.0, 0.95)
	# Whoever fell leaves the board. A hero leaves the run after a won fight (_bury), a totem
	# goes back to the bench. A revived hero that stood at the end has wounds and stays.
	var dead: Array[CardInstance] = []
	for hero in downed:
		if hero.offstage or wounds.has(hero):
			continue
		if run.tutorial.keeps_fallen(run, winner) and not hero.data.is_totem():
			hero.wound = run.rules.fallen_wound # On the board, where it stood.
			continue
		if hero.data.is_totem():
			hero.wound = run.rules.fallen_wound
		elif not dead.has(hero):
			dead.append(hero)
		if run.is_on_board(hero):
			run.board.erase(run.hero_cell(hero))
	run._tick_blessings()
	run._update_you_slots()
	run.last_interest = 0
	run.last_fast_gold = 0
	# Won or lost, what a thief or a toll took is gone.
	run.last_gold_lost = 0
	if run._fight_sim != null:
		run.last_gold_lost = clampi(run._fight_sim.gold_lost(), 0, run.gold)
		run.ultimate_charge = run._fight_sim.ultimate_charge
	run.gold -= run.last_gold_lost
	run._fight_sim = null
	# There is no retreat: a fight that isn't won ends the run.
	if run.hp <= 0 or winner != "player":
		end_run(run, false)
		return "result"
	run.boss_chest = {}
	run.rewards_done = false
	run.world_unlocks.clear()
	if not run._pace_noted:
		run.fight_rating = {}
		run._pace_turns = 0
	run._pace_noted = false
	var eternal: bool = run.is_eternal()
	bury(run, dead)
	var encounter: EncounterData = run.current_encounter()
	run.last_gold_reward = roll_battle_gold(run)
	run._rolled_gold = -1
	# Interest counts the gold held before this fight's own gold.
	run.last_interest = run.interest()
	run.last_fast_gold = fast_gold(run, run._pace_turns)
	run._pace_turns = 0
	run.gold += run.last_interest + run.last_gold_reward + run.last_fast_gold
	grow_relics(run, not downed.is_empty(), team_changed, seconds)
	add_scars(run, wounds)
	if run.map[run.current_node].type == MapNode.Type.BOSS:
		# Every boss of the run gives a relic. The last boss of an act opens the next act.
		run.has_ban_breaker = false
		run.bosses_beaten += 1
		if not eternal:
			run.pending_relic_choice = true
			open_chest(run)
			# The first three also give a totem to classes that place no heroes.
			if not run.places_heroes():
				run._offer_totems()
		# Everyone is whole again the moment the boss falls.
		run.hp = run.max_hp
		for card in run.deck:
			card.wound = 0.0
		if run.map[run.current_node].floor_index == run.act_floors() - 1:
			var spells := RunMap.spells_ahead(run)
			run.pending_next_act = true
			run.card_raise = not eternal and not CardRaise.raisable(run).is_empty()
			if spells:
				for i in run.rules.boss_spells:
					run._queue_pick(&"deck_spell", &"boss")["world"] = run.act
			CardFinds.survived(run)
			if run.act == 2:
				run._goal_event(&"boss_world_2")
			if run.act == run.rules.worlds_per_run and not run.cleared_all_acts:
				clear_all_acts(run)
	else:
		run.pending_relic_choice = false
	if eternal:
		_skip_rewards(run)
	run.changed.emit()
	if not eternal:
		return "rewards"
	return "shop" if run.pending_next_act else "map"


## Nothing is handed out, and nothing from before is left waiting.
static func _skip_rewards(run: Node) -> void:
	run._drop_free_offers()
	run.card_raise = false
	run.chest_turns = 0
	run.chest_seconds = 0.0
	run.chest_par_turns = 0
	run.rewards_done = true


## Fallen heroes are gone for good, a merged one with both halves; their gear goes to the bag,
## unlocked. Together they queue one pick of a new hero, not in Eternal. The shop sells each back once;
## the pick names those in "back", "gone" is true without any.
static func bury(run: Node, dead: Array[CardInstance]) -> void:
	if dead.is_empty():
		return
	var exclude: Array[CardData] = []
	var starter := dead.any(run.starter_levels.holds)
	for hero in dead:
		exclude.append(hero.data)
		if hero.part != null:
			exclude.append(hero.part)
		run.pending_level_ups = run.pending_level_ups.filter(func(e: Dictionary) -> bool: return e["card"] != hero)
		run.remove_card(hero)
		hero.wound = 0.0
		run.fallen.append(hero)
	if run.is_eternal():
		return
	var lowest := 0
	for hero in run.heroes():
		lowest = hero.level if lowest == 0 else mini(lowest, hero.level)
	var pick: Dictionary = run._queue_pick(&"deck_hero", &"fallen")
	pick["fallen"] = " and ".join(dead.map(func(hero: CardInstance) -> String: return hero.data.display_name))
	pick["level"] = dead.map(func(hero: CardInstance) -> int: return replacement_level(lowest, hero.level)).max()
	pick["exclude"] = exclude
	var back := dead.filter(func(hero: CardInstance) -> bool: return not hero.bought_back)
	pick["back"] = " and ".join(back.map(func(hero: CardInstance) -> String: return hero.data.display_name))
	pick["gone"] = back.is_empty()
	if starter:
		pick["starter"] = true # The hero taken here becomes the starter.


## Level of the hero that replaces a fallen one: that of your weakest living hero, but below the
## fallen one. At least 1; `lowest_alive` is 0 when nobody lives.
static func replacement_level(lowest_alive: int, dead_level: int) -> int:
	return clampi(lowest_alive, 1, maxi(dead_level - 1, 1))


## Now and not in end_run(), so a run that goes on in Eternal counts, however it ends.
static func record_class_win(run: Node) -> void:
	if run.player_class == null or not SaveManager.record_class_win(run.player_class.id):
		return
	for other in CardDB.all_classes():
		if other.unlocked_by != &"" and other.unlocked_by == run.player_class.id:
			run.last_unlocked_class = other.id
			return


## Sorted board heroes (or companions) and the skills of those heroes and you, without position,
## level or items.
static func fingerprint(run: Node) -> String:
	var team: Array[String] = []
	var skills: Array[String] = []
	var holders: Array = run.board.values() + run.companions()
	for hero: CardInstance in holders:
		team.append("%s:%d:%s" % [hero.data.id, hero.origin, hero.part.id if hero.part != null else &""])
	if run.you != null:
		holders.append(run.you)
	for holder: CardInstance in holders:
		for skill in holder.skills:
			skills.append("%s:%s" % [skill.data.id, skill.part.id if skill.part != null else &""])
	team.sort()
	skills.sort()
	return ",".join(team) + "|" + ",".join(skills)


## Stacks of the growth relics after a won fight.
static func grow_relics(run: Node, fell: bool, team_changed: bool, seconds: float) -> void:
	for relic in run.relics:
		for effect in relic.effects:
			var rule := effect as RuleRelicEffect
			if rule == null or rule.growth == RuleRelicEffect.Growth.NONE:
				continue
			var stacks := int(run.relic_stacks.get(relic.id, 0))
			match rule.growth:
				RuleRelicEffect.Growth.WIN:
					stacks += 1
				RuleRelicEffect.Growth.WIN_KEEP_ALIVE:
					stacks += -1 if fell else 1
				RuleRelicEffect.Growth.FLAWLESS:
					stacks = stacks / 2 if fell else stacks + 1
				RuleRelicEffect.Growth.HARD_WIN:
					stacks += int(fell)
				RuleRelicEffect.Growth.FAST_WIN:
					if seconds >= 0.0 and seconds <= float(rule.values["fast"]):
						stacks += 1
						var bonus := int(rule.values["gold"])
						run.gold += bonus
						run.last_gold_reward += bonus
					elif seconds > float(rule.values["slow"]):
						stacks -= 1
				RuleRelicEffect.Growth.CHANGED:
					stacks += int(team_changed)
			run.relic_stacks[relic.id] = clampi(stacks, 0, rule.max_stacks)


## Veteran's Scar: survivors that ended the fight low on HP gain a scar.
static func add_scars(run: Node, wounds: Dictionary) -> void:
	var veteran: RuleRelicEffect = run._rule_effect(run.relics, &"veteran")
	if veteran == null:
		return
	for hero: CardInstance in wounds:
		if hero.offstage or hero.data.is_totem():
			continue
		if (1.0 - float(wounds[hero])) * 100.0 < float(veteran.values["limit"]):
			hero.scars = mini(hero.scars + 1, int(veteran.values["max"]))


## The run is won: once per run.
static func clear_all_acts(run: Node) -> void:
	run.cleared_all_acts = true
	SaveManager.add_gems(run.rules.victory_gems)
	run._goal_event(&"run_won")
	record_class_win(run)


static func end_run(run: Node, victory: bool) -> void:
	victory = victory or run.cleared_all_acts
	run.last_victory = victory
	run.gems_earned = run.total_floor() * 3 + (run.rules.victory_gems if run.cleared_all_acts else 0)
	SaveManager.add_gems(run.total_floor() * 3)
	SaveManager.record_run(victory, run.total_floor())
	if run.is_eternal():
		Leaderboard.submit(run.eternal_score(), String(run.player_class.id) if run.player_class else "", run.total_floor())
	run.active = false
	run.recipe_slot.clear()
	run.shop_locked = false
	run.shop_kept = {}
	if run.owns_save:
		RunSave.clear()
		run.owns_save = false
	run.changed.emit()


## Rewards after a win, only deck cards (no items or skills: the shop sells those): up to two from
## your own deck (the reserve), one spell upgrade and the found
## cards (new to you, more and rarer with a better reward_grade(), locked ones included). The
## found places come last and are always kept free; what is left comes from every card.
## Never heroes: those come from the picks (the Mage can still find totems).
static func reward_cards(run: Node, count: int) -> Array[CardData]:
	var fixed: Array[CardData] = run.tutorial.rewards(run)
	if not fixed.is_empty():
		return fixed
	var grade := reward_grade(run)
	var found_places := clampi(run.rules.rating_found_cards[grade], 0, count)
	var places := count - found_places
	var spells: Array[CardInstance] = run.upgradable_spells()
	var picked: Array[CardData] = []
	var own: Array[CardData] = run.reserve.duplicate()
	var own_places := mini(2, places - (0 if spells.is_empty() else 1))
	while picked.size() < own_places and not own.is_empty():
		var card: CardData = own.pop_at(run.rng.randi_range(0, own.size() - 1))
		if card.is_castable() and not picked.has(card) and not card.shelved and run._suits(card) and run.can_acquire(card):
			picked.append(card)
	spells = spells.filter(func(c: CardInstance) -> bool: return not picked.has(c.data))
	if not spells.is_empty() and picked.size() < places:
		picked.append(spells[run.rng.randi_range(0, spells.size() - 1)].data)
	fill_reward(run, picked, places)
	picked.append_array(found_offers(run, found_places, grade, picked))
	fill_reward(run, picked, count)
	return picked


## Adds random cards until `picked` holds `size`.
static func fill_reward(run: Node, picked: Array[CardData], size: int) -> void:
	picked.append_array(run.random_cards(size - picked.size(), false, false, picked))


## Up to `count` cards you don't have yet. A better `grade` makes a place extra: drawn by its rarity
## weights and not counted by the quota.
static func found_offers(run: Node, count: int, grade: int, taken: Array[CardData]) -> Array[CardData]:
	var found: Array[CardData] = []
	if count <= 0:
		return found
	var fresh := func(c: CardData) -> bool:
		return c.is_castable() and run.find_instance(c) == null and not taken.has(c)
	var weights: Dictionary = run.rules.rating_rarity_weights[grade]
	var pool: Array = run._offer_pool().filter(fresh)
	while found.size() < count and not pool.is_empty():
		var extra: bool = found.size() >= run.rules.rating_found_cards[0] or run.rng.randf() < run.rules.rating_bonus_chance[grade]
		var card: CardData
		if extra:
			card = RarityQuota.by_weights(run.rng, pool, weights)
		else:
			var tier: Array = run.quota.narrow(run, pool)
			card = tier[run.rng.randi_range(0, tier.size() - 1)]
		pool.erase(card)
		found.append(card)
	return found


## The relics to choose from after a boss (boss_chest, class C without one): Epics, one of them
## fitting your build when possible, in class S one Legendary. Other tiers only fill up.
static func chest_relics(run: Node) -> Array[RelicData]:
	var fixed: Array[RelicData] = run.tutorial.boss_relics(run)
	if not fixed.is_empty():
		return fixed
	var count := int(run.boss_chest.get("relic_options", run.rules.chest_relic_options[0]))
	var pool: Array[RelicData] = run._relic_pool()
	var is_epic := func(r: RelicData) -> bool: return r.rarity == CardData.Rarity.EPIC
	var is_legendary := func(r: RelicData) -> bool: return r.rarity == CardData.Rarity.LEGENDARY
	var picked: Array[RelicData] = []
	var left := func(r: RelicData) -> bool: return not picked.has(r)
	picked.append_array(RunOffers.draw_fresh_relics(run, pool.filter(is_legendary), int(run.boss_chest.get("legendary_relics", 0)), [], false))
	picked.append_array(RunOffers.draw_fresh_relics(run, pool.filter(is_epic).filter(run.fits_build), 1, [], false))
	picked.append_array(RunOffers.draw_fresh_relics(run, pool.filter(is_epic).filter(left), count - picked.size(), [], false))
	picked.append_array(RunOffers.draw_fresh_relics(run,
			pool.filter(func(r: RelicData) -> bool: return not is_legendary.call(r)).filter(left), count - picked.size(), [], false))
	picked.append_array(RunOffers.draw_fresh_relics(run, pool.filter(left), count - picked.size(), [], false))
	RunOffers.shuffle(run, picked)
	return picked


## Gains a relic; there is no limit. Returns false if you already own it.
static func add_relic(run: Node, relic: RelicData) -> bool:
	if run.relics.has(relic):
		return false
	run.relics.append(relic)
	for effect in relic.effects:
		if effect is SwapCardRelicEffect:
			swap_cards(run, effect.from, effect.to)
	run._update_you_slots()
	run.changed.emit()
	return true


## Every copy of `from` becomes `to`. If you own both, all copies get the best level and its perks.
static func swap_cards(run: Node, from: CardData, to: CardData) -> void:
	var copies: Array[CardInstance] = run.copies_of(from)
	copies.append_array(run.copies_of(to))
	if copies.is_empty():
		return
	var best: CardInstance = copies[0]
	for card in copies:
		if card.level > best.level:
			best = card
	for card in copies:
		card.data = to
		card.level = best.level
		if card != best:
			card.perks = best.perks.duplicate()
