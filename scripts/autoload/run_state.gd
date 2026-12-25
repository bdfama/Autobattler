extends Node
## Everything about the current run: deck, board, HP, gold, relics, map and position.

signal changed

## Third answer of the love scene, after love_answer and "Friends for life." (BondData).
const LOVE_FRIENDS := "Friends for life."
const LOVE_LATER := "Not yet."
const LOVE_REPLIES: Array[String] = ["For life, then. That is worth more than gold.", "Then I wait. The fire is not going anywhere."]
## Kinds of surprise pack a shop can sell; a new kind also needs a case in _pack_pool().
const PACK_KINDS: Array[StringName] = [&"heroes", &"cards", &"charms", &"recipes"]
const TOTEM_OFFERS := 3
const CHARM_OFFERS := 3 ## Charms to choose from at the start and after elites and bosses.
const PICK_OPTIONS := 3 ## Heroes or skills to choose from in one pick.
const START_RELIC_CARDS := 2 ## Cards that come with a start relic of an element.
const HERO_PICKS: Array[StringName] = [&"deck_hero", &"recruit"]
const SHOP_FALLEN := 3 ## Fallen heroes a shop sells back at most.
const LOW_HP_WIN := 15 ## "Win with low HP" unlock goal: fewer HP than this.

var active: bool = false
## This run is the one in the autosave (RunSave), so ending it clears the file. Runs that
## are only driven headless never save and leave the file alone.
var owns_save: bool = false
var rules: GameRules
var hp: int = 0
var max_hp: int = 0
var gold: int = 0
var deck: Array[CardInstance] = []
## Heroes and gear from your deck that you don't have yet. Hero and skill picks come from
## here; rewards keep offering the gear.
var reserve: Array[CardData] = []
## Heroes that died this run, as they were; shops sell them back (buy_back).
var fallen: Array[CardInstance] = []
## Choices waiting for the player, oldest first: {"kind": &"deck_hero" | &"deck_skill" |
## &"deck_spell" | &"recruit", "options": Array[CardData]}. Read them with next_pick(), which rolls the options.
## The &"relic" pick at the start has Array[RelicData] as options and "cards": relic id -> Array[CardData].
## The deck_hero pick that replaces a fallen hero also has "level": int and "exclude": Array[CardData].
var pending_picks: Array[Dictionary] = []
## Heroes that stay on the board between fights: Vector2i -> CardInstance.
var board: Dictionary = {}
## Owned relics in the order they were gained; all of them are always active.
var relics: Array[RelicData] = []
## Relic id -> stacks of relics that grow during the run.
var relic_stacks: Dictionary = {}
## Charms in their seats, left to right (at most rules.charm_seats); they raise the Mult.
var charms: Array[CharmData] = []
## Charms to take one of (run start, elite, boss); empty = no choice.
var charm_offer: Array[CharmData] = []
## Charms of a save from before they were switched off, out of play (settle_charms()).
var shelved_charms: Array[CharmData] = []
## Recipe id -> level in this run (missing = 1); what is known is in SaveManager.recipe_book().
var recipe_levels: Dictionary = {}
## Element (int) -> upgrade pages of it taken in this run.
var recipe_elements: Dictionary = {}
## Recipe pages to take one of (elite, boss); empty = no choice.
var recipe_offer: Array[RecipeData] = []
var bosses_beaten: int = 0
## Turns, real play seconds and par turns of the won fights since the last chest (note_pace).
var chest_turns: int = 0
var chest_seconds: float = 0.0
var chest_par_turns: int = 0
## The treasure chest of the boss just beaten, for the reward screen: chest_progress() plus
## gold (already paid), relic_options, legendary_relics, card_options, card_picks and act (name).
## Empty after any other won fight.
var boss_chest: Dictionary = {}
## ChestRating.rate() of the last won fight alone (note_pace); {} without noted pace = class C.
var fight_rating: Dictionary = {}
## note_pace() ran for the fight that finish_battle() has yet to close.
var _pace_noted: bool = false
## Locked cards taken or bought in this world; unlocked when the world is survived.
var found_cards: Array[CardData] = []
## Cards unlocked by surviving the world, for the reward screen; empty after the next won fight.
var world_unlocks: Array[CardData] = []
## Encounter id of this run's final boss (&"" without content).
var final_boss_id: StringName = &""
## Encounter ids of the bosses of the worlds before the last one, in order.
var boss_ids: Array[StringName] = []
## Heroes and skills of the previous fight ("" = no fight yet), see _fingerprint().
var _team_fingerprint: String = ""
## Negative lasting effects from elites. Removed at the shop (gold) or a campfire.
var afflictions: Array[RelicData] = []
## Temporary buffs from wells: [{"relic": RelicData, "fights": int}], counted down per fight.
var blessings: Array[Dictionary] = []
## What the last elite did to you, shown on the reward screen ("" = nothing).
var last_curse_text: String = ""
## The character the player chose for this run ("you").
var player_class: PlayerClassData:
	set(value):
		player_class = value
		CardData.on_you_text = value == null or value.you_wears_items
## The two skills of "you" for the whole run: the Detonate first.
var player_skills: Array[CardData] = []
## Meter of the ultimate (0..100), kept between fights and worlds.
var ultimate_charge: float = 0.0
## The awakening of the ultimate the player was last told about (take_awakening).
var awakening_seen: int = 0
## Skills and looks opened by a goal, until the UI takes them. Not saved (RunSave.SKIP).
var new_unlocks: Array[StringName] = []
## (act, node) of the last fight counted for goals.
var _noted_fight := Vector2i(-1, -1)
## The player as a gear holder (is_you, `slots` gear slots, no unit).
var you: CardInstance
## Hero card id -> times acquired, so the next offer rolls a new origin.
var _acquired_heroes: Dictionary = {}
## Campfire options of the node in `_rest_key` (act, node).
var _rest_options: Array[StringName] = []
var _rest_key := Vector2i(-1, -1)
## Campfire (act, node) where a hero was talked to; one talk per campfire.
var _talk_key := Vector2i(-1, -1)
## Hero unit id -> chat indexes had this run, the one longest ago first.
var _chats_had: Dictionary = {}
## Heroes that gained half a heart in the last fight.
var last_bond_gains: Array[CardInstance] = []
## The bond card of this fight and what it was built from. Not saved (RunSave.SKIP).
var _bond_card: CardInstance
var _bond_card_key: String = ""
## "skill uid:half" -> {"key": String, "cards": Array[CardInstance]}, see granted_cards().
var _granted: Dictionary = {}
## Cards that leveled up and still wait for the player to pick a perk.
## Each entry: {"card": CardInstance, "options": Array[PerkData]}, for spells also "copies":
## the Array[CardInstance] that gets the perk.
var pending_level_ups: Array[Dictionary] = []
var map: Array[MapNode] = []
var current_node: int = -1
## Map nodes entered this act, in order (the path drawn on the map).
var visited: Array[int] = []
var last_gold_reward: int = 0
## One packed RunLog entry per fight of this run; kept after it ends for the run end screen.
var fight_log: PackedStringArray = PackedStringArray()
## Interest paid by the last fight, not part of last_gold_reward.
var last_interest: int = 0
## Fast win gold paid by the last fight (fast_gold), not part of last_gold_reward.
var last_fast_gold: int = 0
## Turns of the fight that note_pace() noted.
var _pace_turns: int = 0
## Rerolls done in the current shop.
var shop_rerolls: int = 0
## The player locked the current shop (free): leave_shop() keeps what is unsold for the next one.
var shop_locked: bool = false
## Offers locked in the last shop, for the next open_shop(): {"heroes", "gear", "cards", "relics", "packs"}
## (old saves: "pack", one name).
var shop_kept: Dictionary = {}
var _rolled_gold: int = -1
var pending_relic_choice: bool = false
## Buff tiles earned from the first bosses; on every battlefield of the run.
var buff_tiles: Array[BuffTileData] = []
## The tiles to choose from after a boss (one front, one middle, one back); empty = no choice.
var tile_offer: Array[BuffTileData] = []
## Totems to take one of after a boss, instead of tiles (classes that place no heroes); empty = no choice.
var totem_offer: Array[CardData] = []
## Heroes that lend their skill cards, for classes that place none. See companions().
var _companions: Array[CardInstance] = []
const NO_MERGE_LEFT := "No merge left: you get one after each fight."
const NO_SPELL_ROOM := "No room for another merged spell: beat a boss for more."
## Merges of heroes or spells still free before the next fight (GameRules.merges_per_fight).
var merges_left: int = 1
## Class (id) that winning this run unlocked, for the result screen; "" = none.
var last_unlocked_class: StringName = &""
var last_victory: bool = false
var gems_earned: int = 0
var seed_value: int = 0
## Current act (world): 1 to rules.worlds_per_run, then Eternal.
var act: int = 1
## Floors cleared in earlier acts. total_floor() adds the floor in this act.
var floor_offset: int = 0
## True once all worlds of a run are cleared (the run counts as a win).
var cleared_all_acts: bool = false
## A boss that ended the act was beaten: leaving the shop starts the next act.
var pending_next_act: bool = false
## A beaten world boss owes one free level for a card or a hero (CardRaise).
var card_raise: bool = false
## Encounter ids of the normal and elite fights put on a map this run.
var used_encounters: Array[StringName] = []
## What the boss of this world forbids, from its first fight: {"id": StringName (BanData), "element": int
## (CardData.Element, 0 when unused)}.
var bans: Array[Dictionary] = []
## Trick ids of the Epics put on a map this run.
var used_tricks: Array[StringName] = []
## Boss swaps bought or spent in this world; each makes the next one dearer and rolls new bans.
var boss_swaps: int = 0
## Element of the relic taken at the start (NEUTRAL without one): the start hero pick follows it.
var start_element: CardData.Element = CardData.Element.NEUTRAL
## Relics offered at the start of the previous run, not offered again.
var start_relic_exclude: Array[StringName] = []
## Bought for this world's boss fight: the bans start later.
var has_ban_breaker: bool = false
## Gold the last fight cost (thief, toll), apart from last_gold_reward.
var last_gold_lost: int = 0
## The fight set up by prepare_sim(), for the gold it takes. Not saved (RunSave.SKIP).
var _fight_sim: BattleSim
var rng := RandomNumberGenerator.new()


func start_run(p_class: PlayerClassData, p_seed: int = 0) -> void:
	rules = CardDB.rules
	BossRuleData.worlds = rules.worlds_per_run
	owns_save = false
	player_class = p_class
	player_skills = SaveManager.get_player_skills(player_class)
	ultimate_charge = 0.0
	awakening_seen = 0
	_noted_fight = Vector2i(-1, -1)
	seed_value = p_seed if p_seed != 0 else int(Time.get_unix_time_from_system())
	rng.seed = seed_value
	max_hp = player_class.max_hp
	hp = max_hp
	gold = player_class.starting_gold
	deck.clear()
	fallen.clear()
	_rolled_gold = -1
	last_interest = 0
	last_fast_gold = 0
	_pace_noted = false
	shop_rerolls = 0
	shop_locked = false
	shop_kept = {}
	board.clear()
	relics.clear()
	relic_stacks.clear()
	fight_log.clear()
	charms.clear()
	charm_offer.clear()
	shelved_charms.clear()
	recipe_levels.clear()
	recipe_elements.clear()
	recipe_offer.clear()
	bosses_beaten = 0
	chest_turns = 0
	chest_seconds = 0.0
	chest_par_turns = 0
	boss_chest = {}
	fight_rating = {}
	found_cards.clear()
	world_unlocks.clear()
	_team_fingerprint = ""
	afflictions.clear()
	blessings.clear()
	last_curse_text = ""
	pending_level_ups.clear()
	_acquired_heroes.clear()
	_rest_key = Vector2i(-1, -1)
	_talk_key = Vector2i(-1, -1)
	_chats_had.clear()
	last_bond_gains.clear()
	_bond_card = null
	_granted.clear()
	_companions.clear()
	totem_offer.clear()
	last_unlocked_class = &""
	merges_left = 0 # The first merge comes after the first fight.
	act = 1
	you = CardInstance.new()
	you.is_you = true
	pending_picks.clear()
	used_encounters.clear()
	used_tricks.clear()
	start_element = CardData.Element.NEUTRAL
	start_relic_exclude.assign(SaveManager.last_start_relics)
	bans.clear()
	boss_swaps = 0
	has_ban_breaker = false
	last_gold_lost = 0
	_fight_sim = null
	_deal_starting_cards(SaveManager.get_deck(player_class))
	for card in player_class.starting_extras:
		_add_or_merge(card)
	if rules.start_relic_enabled:
		_queue_pick(&"relic", &"start")
	current_node = -1
	if player_class.hero_limit > 0 and places_heroes():
		_join_deck_heroes()
	else:
		_queue_pick(&"deck_hero", &"start")
	_queue_pick(&"deck_skill", &"start")
	gems_earned = 0
	pending_relic_choice = false
	buff_tiles.clear()
	tile_offer.clear()
	floor_offset = 0
	cleared_all_acts = false
	pending_next_act = false
	card_raise = false
	final_boss_id = SaveManager.next_boss()
	boss_ids.clear()
	_draw_bosses()
	_update_you_slots()
	_generate_map()
	_roll_bans()
	_offer_start_charms()
	active = true
	changed.emit()


## You start with all combat cards. Heroes and gear wait in the reserve for the picks, and so
## do the cards of a later world.
func _deal_starting_cards(cards: Array[CardData]) -> void:
	reserve.clear()
	var shuffled := cards.filter(func(c: CardData) -> bool: return c.fits_class(_class_id()))
	for i in range(shuffled.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: CardData = shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp
	for card: CardData in shuffled:
		if not card.is_combat_card() or card.min_act > act:
			reserve.append(card)
			continue
		_add_or_merge(card)
		if player_class.own_cards.has(card):
			deck.back().own_card = true


## A class with a hero limit has no start hero pick: the heroes of its deck join at once.
func _join_deck_heroes() -> void:
	for data: CardData in reserve.filter(_is_hero):
		acquire(data)


## Run saves from before Player setup have no skills, older ones may hold a skill that was replaced.
func ensure_player_skills() -> void:
	if player_skills.is_empty() and player_class != null:
		player_skills.assign(player_class.skills)
	for i in player_skills.size():
		var id := String(player_skills[i].id)
		player_skills[i] = CardDB.library.player_skills.get(StringName(SaveManager.REPLACED_CARDS.get(id, id)), player_skills[i])


## The ultimate of this run; null without one.
func ultimate() -> CardData:
	for skill in player_skills:
		if skill.ultimate:
			return skill
	return null


## How far the ultimate is awake: one stage per beaten boss, at most UltimateRules.STAGES.
func awakening() -> int:
	return UltimateRules.stage_of(act)


## The stage the ultimate woke up to since the last call, 0 = nothing new.
func take_awakening() -> int:
	var stage := awakening()
	if stage <= awakening_seen or ultimate() == null:
		return 0
	awakening_seen = stage
	return stage


## Counts a finished fight (BattleSim.unlock_facts()) for the unlock goals, once per node.
func note_fight(facts: Dictionary) -> Array[StringName]:
	var unlocked: Array[StringName] = []
	var fight := Vector2i(act, current_node)
	if fight == _noted_fight:
		return unlocked
	_noted_fight = fight
	for event in UnlockRules.DEED_EVENTS:
		unlocked.append_array(_goal_event(event, facts.get(event, 0)))
	if facts.get("won", false):
		var placed: int = facts.get("heroes_placed", 0)
		if facts.get("heroes_alive", 0) == 1 and placed >= 2:
			unlocked.append_array(_goal_event(&"win_last_hero"))
		if placed >= 1 and facts.get("heroes_lost", 0) == 0:
			unlocked.append_array(_goal_event(&"win_no_loss"))
		if facts.get("your_hp", max_hp) < LOW_HP_WIN:
			unlocked.append_array(_goal_event(&"win_low_hp"))
	unlocked.append_array(_goal_event(&"element_row", facts.get("element_rows", 0)))
	return unlocked


func take_new_unlocks() -> Array[StringName]:
	var taken := new_unlocks.duplicate()
	new_unlocks.clear()
	return taken


func _goal_event(event: StringName, amount: int = 1) -> Array[StringName]:
	var unlocked := SaveManager.add_goal_event(event, amount)
	new_unlocks.append_array(unlocked)
	return unlocked


## 1-based floor in the current act (or the one about to be entered).
func floor_number() -> int:
	return 1 if current_node < 0 or current_node >= map.size() else map[current_node].floor_index + 1


## 1-based floor counted over the whole run (all acts).
func total_floor() -> int:
	return floor_offset + floor_number()


func is_eternal() -> bool:
	return act > rules.worlds_per_run


## On the node of the very last boss before Eternal.
func is_final_boss() -> bool:
	return act == rules.worlds_per_run and current_node >= 0 and current_node < map.size() \
		and map[current_node].type == MapNode.Type.BOSS and map[current_node].floor_index == act_floors() - 1


## Eternal floors cleared: the leaderboard score.
func eternal_score() -> int:
	if not is_eternal():
		return 0
	var normal_floors := rules.worlds_per_run * rules.map_floors
	return maxi(total_floor() - normal_floors - 1, 0)


## Floors in this act. The map decides, because one from an older save can be longer.
func act_floors() -> int:
	return rules.map_floors if map.is_empty() else map.back().floor_index + 1


func act_name() -> String:
	if is_eternal():
		return "Eternal %d" % (act - rules.worlds_per_run)
	return rules.act_names[act - 1] if act <= rules.act_names.size() else "Act %d" % act


## Starts the next act: new map, full heal. After the last world the run goes Eternal.
func start_next_act() -> void:
	floor_offset += act_floors()
	act += 1
	pending_next_act = false
	current_node = -1
	hp = max_hp
	unlock_gear()
	_update_you_slots()
	_fill_companions()
	boss_swaps = 0
	has_ban_breaker = false
	_generate_map()
	_roll_bans()
	changed.emit()


## Relics plus the class passive: everything that gives the team a passive bonus.
func bonuses() -> Array[RelicData]:
	var list: Array[RelicData] = []
	if player_class != null and player_class.passive != null:
		list.append(player_class.passive)
	list.append_array(relics)
	list.append_array(afflictions)
	for blessing in blessings:
		list.append(blessing["relic"])
	return list


func hand_size() -> int:
	var size := rules.base_hand_size + perk_bonus(&"draw_bonus")
	for relic in bonuses():
		for effect in relic.effects:
			if effect != null:
				size += effect.draw_bonus()
	return mini(size, rules.max_hand_size)


## Energy that comes with every hand.
func energy_per_hand() -> int:
	var energy := rules.energy_per_round + perk_bonus(&"energy_bonus")
	for relic in bonuses():
		for effect in relic.effects:
			if effect != null:
				energy += effect.energy_bonus()
	return energy


# ---------------------------------------------------------------- map

## A world is one line of rules.map_floors places: fights, then the elite, then the boss.
func _generate_map() -> void:
	map.clear()
	visited.clear()
	for f in rules.map_floors:
		var node := MapNode.new()
		node.index = f
		node.floor_index = f
		node.x = (f + 0.5) / rules.map_floors
		if f == rules.map_floors - 1:
			node.type = MapNode.Type.BOSS
		elif f == rules.map_floors - 2:
			node.type = MapNode.Type.ELITE
		if f < rules.map_floors - 1:
			node.next.append(f + 1)
		map.append(node)
	for node in map:
		node.encounter = _pick_encounter(node.type, floor_offset + node.floor_index + 1)
	_place_boss()


## The last floor of a world before Eternal holds the run's boss of that world.
func _place_boss() -> void:
	if is_eternal() or (act < rules.worlds_per_run and act > boss_ids.size()):
		return
	var encounter := CardDB.final_boss_encounter(final_boss_id if act == rules.worlds_per_run else boss_ids[act - 1])
	if encounter == null:
		return
	for node in map:
		if node.type == MapNode.Type.BOSS and node.floor_index == act_floors() - 1:
			node.encounter = encounter


## Gives this run another final boss (balance runs, old saves). False for an unknown id.
func set_final_boss(id: StringName) -> bool:
	if CardDB.final_boss_encounter(id) == null:
		return false
	final_boss_id = id
	_draw_bosses()
	_place_boss()
	return true


## Picks bosses if the run lacks one that exists.
func ensure_final_boss() -> void:
	if not set_final_boss(final_boss_id):
		set_final_boss(SaveManager.next_boss())


## The bosses of the worlds before the last: all different, and never the final boss. Drawn
## from the run's seed, apart from `rng`. Those a run already has stay, a longer run fills up.
func _draw_bosses() -> void:
	var wanted := rules.worlds_per_run - 1
	var pool := CardDB.final_bosses().filter(func(id: StringName) -> bool: return id != final_boss_id)
	var kept: Array[StringName] = []
	for i in boss_ids.size():
		var id := boss_ids[i]
		# A beaten world keeps its boss, also when a swap in the last world made it the final one.
		var beaten := i < act - 1 and CardDB.final_boss_encounter(id) != null
		if (id in pool or beaten) and kept.size() < wanted:
			kept.append(id)
			pool.erase(id)
	boss_ids.assign(kept)
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	while boss_ids.size() < wanted and not pool.is_empty():
		boss_ids.append(pool.pop_at(dice.randi_range(0, pool.size() - 1)))


## The boss at the end of this world, known from its start; in Eternal the next one ahead.
## Null without content.
func boss_encounter() -> EncounterData:
	for node in map:
		if node.type == MapNode.Type.BOSS and node.floor_index >= floor_number() - 1 \
				and not (node.index == current_node and pending_next_act):
			return node.encounter
	return null


## True for a run of the real game: headless runs don't touch the boss rotation.
func tracks_bosses() -> bool:
	return owns_save and RunSave.file_path == RunSave.game_path


## A normal or elite fight does not come back in a run while an unused fitting one is left. A normal
## fight fits its place in the world (EncounterData.fight), comes from the latest world there is one
## for, and differs in main element from the other one when possible. An Epic brings a trick not met
## yet while there is one.
func _pick_encounter(type: MapNode.Type, floor_no: int) -> EncounterData:
	var kind := EncounterData.Kind.NORMAL
	if type == MapNode.Type.ELITE:
		kind = EncounterData.Kind.ELITE
	elif type == MapNode.Type.BOSS:
		kind = EncounterData.Kind.BOSS
	var world := rules.content_world(act, floor_no - floor_offset)
	var options := CardDB.encounters_for(kind, floor_no, world)
	if options.is_empty():
		options = CardDB.encounters_for(EncounterData.Kind.NORMAL, floor_no, world)
	if kind == EncounterData.Kind.BOSS:
		return options[rng.randi_range(0, options.size() - 1)]
	if kind == EncounterData.Kind.NORMAL:
		# World 1 keeps to the gentle fights; later both kinds (with hunters) can come.
		if act == 1:
			_narrow(options, func(e: EncounterData) -> bool: return e.fight <= 1)
	elif kind == EncounterData.Kind.ELITE:
		_narrow(options, func(e: EncounterData) -> bool: return e.trick == null or not used_tricks.has(e.trick.id))
	_narrow(options, func(e: EncounterData) -> bool: return not used_encounters.has(e.id))
	if kind == EncounterData.Kind.NORMAL:
		var latest := 1
		for e: EncounterData in options:
			latest = maxi(latest, e.min_act)
		_narrow(options, func(e: EncounterData) -> bool: return e.min_act == latest)
		var taken: Array = []
		for node in map:
			if node.type == MapNode.Type.FIGHT and node.encounter != null:
				taken.append(node.encounter.main_element())
		_narrow(options, func(e: EncounterData) -> bool: return not taken.has(e.main_element()))
	var picked := options[rng.randi_range(0, options.size() - 1)]
	used_encounters.append(picked.id)
	if picked.trick != null and not used_tricks.has(picked.trick.id):
		used_tricks.append(picked.trick.id)
	return picked


## Keeps the options that pass, unless none does.
func _narrow(options: Array[EncounterData], passes: Callable) -> void:
	var left := options.filter(passes)
	if not left.is_empty():
		options.assign(left)


# ---------------------------------------------------------------- bans

## Bans for a save from before they existed.
func ensure_bans() -> void:
	if bans.is_empty():
		_roll_bans()


## The bans of this world, from the seed (not `rng`): all different, and never the set that was there
## before (the last world, or the boss swapped away).
func _roll_bans() -> void:
	var before := _ban_set(bans)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("bans:%d:%d:%d" % [seed_value, act, boss_swaps])
	var rolled: Array[Dictionary] = []
	for attempt in 20:
		rolled = _draw_bans(dice)
		if _ban_set(rolled) != before:
			break
	bans.assign(rolled)


func _draw_bans(dice: RandomNumberGenerator) -> Array[Dictionary]:
	var elements := _deck_elements()
	var ids: Array = CardDB.library.bans.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var pool := ids.filter(func(id: StringName) -> bool:
		var ban: BanData = CardDB.library.bans[id]
		return (ban.mild or act > 1) and (places_heroes() or not ban.needs_heroes) \
				and (not ban.needs_element or not elements.is_empty()))
	var drawn: Array[Dictionary] = []
	var count: int = 0 if rules.bans_per_world.is_empty() else rules.bans_per_world[mini(act, rules.bans_per_world.size()) - 1]
	while drawn.size() < count and not pool.is_empty():
		var id: StringName = pool.pop_at(dice.randi_range(0, pool.size() - 1))
		var element := 0
		if (CardDB.library.bans[id] as BanData).needs_element:
			element = elements[dice.randi_range(0, elements.size() - 1)]
		drawn.append({"id": id, "element": element})
	return drawn


## The elements your combat cards and heroes really have; a merged hero has none of its own.
func _deck_elements() -> Array[int]:
	var elements: Array[int] = []
	for card in deck:
		var element := card.defense_element() if _is_hero(card.data) else int(card.data.element)
		if (card.data.is_castable() or _is_hero(card.data)) and element != CardData.Element.NEUTRAL \
				and not elements.has(element):
			elements.append(element)
	elements.sort()
	return elements


static func _ban_set(list: Array[Dictionary]) -> Array:
	var keys := list.map(func(ban: Dictionary) -> String: return "%s:%d" % [ban["id"], ban["element"]])
	keys.sort()
	return keys


## The boss of this world is still to be fought, and you are between fights.
func _boss_ahead() -> bool:
	return active and current_node >= 0 and current_node < map.size() and not pending_next_act \
			and map[current_node].type != MapNode.Type.BOSS and boss_encounter() != null


func can_swap_boss() -> bool:
	return _boss_ahead() and CardDB.final_bosses().size() > 1


func boss_swap_price() -> int:
	return rules.boss_swap_price + rules.boss_swap_price_step * boss_swaps


## Another boss and other bans for this world. The boss of a later world trades places with it; in
## the last world and in Eternal any other can come.
func swap_boss() -> bool:
	if not can_swap_boss():
		return false
	var old := boss_encounter().id
	var others := CardDB.final_bosses().filter(func(id: StringName) -> bool: return id != old)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("swap:%d:%d:%d" % [seed_value, act, boss_swaps])
	var new_id: StringName = others[dice.randi_range(0, others.size() - 1)]
	if not spend_gold(boss_swap_price()):
		return false
	boss_swaps += 1
	if act == rules.worlds_per_run:
		final_boss_id = new_id
	elif not is_eternal() and act <= boss_ids.size():
		var later := boss_ids.find(new_id, act)
		if later >= 0:
			boss_ids[later] = old
		elif new_id == final_boss_id:
			final_boss_id = old
		boss_ids[act - 1] = new_id
	for node in map:
		if node.type == MapNode.Type.BOSS:
			node.encounter = CardDB.final_boss_encounter(new_id)
	_roll_bans()
	changed.emit()
	return true


## Once per world, for its boss fight. False when short of gold, already bought or no boss is ahead.
func buy_ban_breaker() -> bool:
	if has_ban_breaker or not _boss_ahead() or not spend_gold(rules.ban_breaker_price):
		return false
	has_ban_breaker = true
	changed.emit()
	return true


## Call on the sim of the current fight before start(): the bans (boss fights), the Ban Breaker and
## your purse. finish_battle() takes what that fight cost.
func prepare_sim(sim: BattleSim) -> void:
	_fight_sim = sim
	if map[current_node].type == MapNode.Type.BOSS:
		sim.use_bans(bans.duplicate(true), rules.ban_breaker_turns if has_ban_breaker else 0)
	sim.use_purse(gold)


func available_nodes() -> Array[int]:
	var result: Array[int] = []
	if current_node < 0:
		for node in map:
			if node.floor_index == 0:
				result.append(node.index)
	else:
		result.assign(map[current_node].next)
	return result


## The choices the map still holds, so it can announce them: node index -> Array of
## {"id": StringName} for every node still reachable (from `from` if that is one of
## available_nodes()); nodes without choices are left out. Ids, in this order: &"hero" (with a slot) or
## &"spells", &"tile" or &"totem", &"relic", &"recipe", &"reward" (also "count": picks).
## Changes nothing, no rng.
func choices_ahead(from: int = -1) -> Dictionary:
	var result := {}
	var start := available_nodes()
	if start.has(from):
		start = [from]
	var open := {} ## Node index -> true: can still be reached.
	for index in start:
		open[index] = true
	for node in map: # In floor order.
		if not open.has(node.index):
			continue
		var elite := node.type == MapNode.Type.ELITE
		var boss := node.type == MapNode.Type.BOSS
		var list: Array[Dictionary] = []
		var add := func(id: StringName) -> void: list.append({"id": id})
		if boss:
			if _slot_ahead():
				add.call(&"hero")
			if _spells_ahead():
				add.call(&"spells")
			if places_heroes() and _has_tile(buff_tiles.size() + 1):
				add.call(&"tile")
			elif not places_heroes() and bosses_beaten < BuffTileData.MAX_TIER \
					and _offer_pool().any(func(c: CardData) -> bool: return c.is_totem()):
				add.call(&"totem")
		if boss:
			add.call(&"relic")
		if elite or boss:
			if rules.recipes_enabled:
				add.call(&"recipe")
		if node.is_battle() and not elite:
			add.call(&"reward")
			list.back()["count"] = 1
		if not list.is_empty():
			result[node.index] = list
		for next in node.next:
			open[next] = true
	return result


## Bosses of worlds beaten so far; the one just beaten counts at once.
func worlds_beaten() -> int:
	return act - 1 + (1 if pending_next_act else 0)


## The boss of this world will give a slot and a hero.
func _slot_ahead() -> bool:
	return places_heroes() and not pending_next_act and board_limit() < mini(rules.max_slots, rules.roster_size)


## The boss of this world will give a spell and room for another merged one.
func _spells_ahead() -> bool:
	return player_class != null and player_class.merges_spells and not pending_next_act


## Fights still to do, this world's boss included, until the next slot and hero (or spell and
## merge room); 0 = nothing comes.
func places_to_hero_pick() -> int:
	if not (_slot_ahead() or _spells_ahead()):
		return 0
	var done := map[current_node].floor_index + 1 if current_node >= 0 else 0
	return maxi(act_floors() - done, 0)


## A save from older rules: heroes without a slot go to the bench, the lowest levels first.
func settle_slots() -> void:
	var placed: Array = board.values().filter(func(c: CardInstance) -> bool: return not c.data.is_totem())
	placed.sort_custom(func(a: CardInstance, b: CardInstance) -> bool: return a.level > b.level)
	for hero: CardInstance in placed.slice(board_limit()):
		bench_hero(hero)


## A saved map from older rules (branches, shops, more floors) is left: the world starts again on
## a new line, the next one if its boss was beaten already. Everything else stays. True if so.
func settle_route() -> bool:
	if _is_line():
		return false
	if pending_next_act:
		floor_offset = act * rules.map_floors - act_floors() # start_next_act() adds the old map's floors.
		start_next_act()
	else:
		floor_offset = (act - 1) * rules.map_floors
		current_node = -1
		_generate_map()
	return true


func _is_line() -> bool:
	if map.size() != rules.map_floors:
		return false
	for i in map.size():
		var type := MapNode.Type.BOSS if i == map.size() - 1 \
				else (MapNode.Type.ELITE if i == map.size() - 2 else MapNode.Type.FIGHT)
		var next: Array[int] = []
		if i < map.size() - 1:
			next.append(i + 1)
		if map[i].floor_index != i or map[i].type != type or map[i].next != next:
			return false
	return true


## Moves to a map node. Returns the screen to open.
func enter_node(index: int) -> String:
	current_node = index
	visited.append(index)
	last_curse_text = ""
	shop_rerolls = 0
	_fight_sim = null
	if tracks_bosses() and is_final_boss():
		SaveManager.meet_boss(final_boss_id)
	changed.emit()
	match map[index].type:
		MapNode.Type.SHOP:
			return "shop"
		MapNode.Type.REST:
			return "rest"
		MapNode.Type.WELL:
			return "well"
		MapNode.Type.TREASURE:
			pending_relic_choice = true
			return "reward"
	return "battle"


## The shop's offers: what was locked in the last one and is still possible, filled up with new
## ones. {"fallen": Array[CardInstance], "heroes", "gear", "cards": Array[CardData],
## "relics": Array[RelicData], "packs": Array[StringName] (shop_packs), "service": StringName
## (shop_service), "free": Array[Dictionary] (_free_offers)}
func open_shop() -> Dictionary:
	var free := _free_offers() # Rolled before the stock.
	var kept := {}
	for key: String in ["heroes", "gear", "cards"]:
		var cards: Array[CardData] = []
		cards.assign(shop_kept.get(key, []).filter(_still_offered))
		kept[key] = cards
	var relic_list: Array[RelicData] = []
	relic_list.assign(shop_kept.get("relics", []).filter(func(r: RelicData) -> bool: return not relics.has(r)))
	var offers := _shop_offers([], kept)
	var gifts: Array = []
	for offer in free:
		if offer["kind"] == &"relic":
			gifts = offer["options"]
	offers["relics"] = shop_relics([], relic_list, gifts)
	var old_pack: Array = [shop_kept["pack"]] if shop_kept.has("pack") else []
	offers["packs"] = shop_packs(shop_kept.get("packs", old_pack))
	offers["service"] = shop_service()
	shop_kept = {}
	offers["free"] = free
	return offers


## What the won fight of this node gives away in the shop, in this order and only what there is:
## {"kind": &"totem" | &"tile" | &"relic" | &"card" | &"recipe" | &"charm", "options": Array, "picks": int}.
## Empty on a node without a fight (the SHOP nodes of old saves). Picks (next_pick) are not in it.
func _free_offers() -> Array[Dictionary]:
	var free: Array[Dictionary] = []
	if current_node < 0 or not map[current_node].is_battle():
		return free
	var add := func(kind: StringName, options: Array, picks: int) -> void:
		if not options.is_empty():
			free.append({"kind": kind, "options": options.duplicate(), "picks": picks})
	add.call(&"totem", totem_offer, 1)
	add.call(&"tile", tile_offer, 1)
	var chest := boss_chest if map[current_node].type == MapNode.Type.BOSS else {}
	if pending_relic_choice:
		add.call(&"relic", chest_relics() if map[current_node].type == MapNode.Type.BOSS else random_relics(3), 1)
	if not is_elite_node(): # The elite pays in bonus gold and a recipe page instead.
		var picks := 1
		var count := rules.reward_options
		if not chest.is_empty():
			picks = int(chest["card_picks"])
			count = int(chest["card_options"])
		var cards := reward_cards(count)
		add.call(&"card", cards, mini(picks, cards.size()))
	add.call(&"recipe", recipe_offer, 1)
	add.call(&"charm", charm_offer, 1)
	return free




## A locked card can still be offered. A full roster only stops the buying, not the offer.
func _still_offered(data: CardData) -> bool:
	return not data.shelved and _can_grow(data) and not _is_fallen(data)


## Leaves the shop. `unsold` (the keys of open_shop(), only what is still for sale) is kept if the
## shop is locked; a lock lasts one shop. Free offers not taken are gone (pending picks stay).
## After a world's boss the next world starts now.
func leave_shop(unsold: Dictionary = {}) -> void:
	shop_kept = {}
	if shop_locked:
		for key: String in ["heroes", "gear", "cards"]:
			var cards: Array[CardData] = []
			cards.assign(unsold.get(key, []))
			shop_kept[key] = cards
		var relic_list: Array[RelicData] = []
		relic_list.assign(unsold.get("relics", []))
		shop_kept["relics"] = relic_list
		var packs: Array[StringName] = []
		packs.assign(unsold.get("packs", []))
		shop_kept["packs"] = packs
	shop_locked = false
	_drop_free_offers()
	if pending_next_act:
		start_next_act()
	else:
		changed.emit()


func _drop_free_offers() -> void:
	tile_offer.clear()
	totem_offer.clear()
	recipe_offer.clear()
	charm_offer.clear()
	pending_relic_choice = false


func current_encounter() -> EncounterData:
	return map[current_node].encounter if current_node >= 0 else null


## Gold for winning the current fight. The victory screen shows it before finish_battle() pays it out.
## `earned`: what heroes and cards earned during the fight (BattleSim.gold_earned), counted by the first call.
func roll_battle_gold(earned: int = 0) -> int:
	if _rolled_gold < 0:
		var encounter := current_encounter()
		_rolled_gold = roundi(rng.randi_range(encounter.gold_min, encounter.gold_max) * rules.gold_factor) \
				+ perk_bonus(&"gold_per_win") + earned
		if is_elite_node():
			_rolled_gold += rules.epic_bonus_gold
	return _rolled_gold


## Call once per fight, before finish_battle(); `gold` as the victory screen shows it.
func log_fight(sim: BattleSim, won: bool, gold_reward: int) -> void:
	fight_log.append(RunLog.pack(RunLog.entry(sim, current_encounter(), act, floor_number(), gold_reward, won)))


## The fights of this run in order; broken entries are left out.
func fights() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for text in fight_log:
		var fight := RunLog.unpack(text)
		if not fight.is_empty():
			list.append(fight)
	return list


## Call once for a won fight, before finish_battle(): the turns played and the real seconds
## they took count toward the next boss chest and rate this fight's card reward.
func note_pace(turns: int, play_seconds: float) -> void:
	chest_turns += turns
	chest_seconds += play_seconds
	var par := ChestRating.par_turns(rules, current_encounter().kind)
	chest_par_turns += par
	fight_rating = ChestRating.rate(rules, turns, play_seconds, par)
	_pace_noted = true
	_pace_turns = turns


## Gold for winning the current fight in this many turns; 0 without a turn count.
func fast_gold(turns: int) -> int:
	if turns <= 0 or current_encounter() == null:
		return 0
	var kind := clampi(current_encounter().kind, 0, rules.fast_win_turns.size() - 1)
	return maxi(rules.fast_win_turns[kind] - turns, 0) * rules.fast_win_gold


## The class (ChestRating.Grade) the card reward follows: the boss chest's, else the last fight's.
func reward_grade() -> int:
	var rating := fight_rating if boss_chest.is_empty() else boss_chest
	return int(rating.get("grade", ChestRating.Grade.C))


## The chest class so far (ChestRating.rate), {} when no fight was noted since the last chest.
func chest_progress() -> Dictionary:
	if chest_par_turns <= 0:
		return {}
	return ChestRating.rate(rules, chest_turns, chest_seconds, chest_par_turns)


## Fills boss_chest, pays its gold and starts counting anew. Class C without noted pace.
func _open_chest() -> void:
	var chest := chest_progress()
	if chest.is_empty():
		chest = {"turns": 0, "seconds": 0.0, "par_turns": 0, "turn_grade": ChestRating.Grade.C,
				"time_grade": ChestRating.Grade.C, "grade": ChestRating.Grade.C}
	var grade: int = chest["grade"]
	chest["gold"] = rules.chest_gold[grade]
	chest["relic_options"] = rules.chest_relic_options[grade]
	chest["legendary_relics"] = rules.chest_legendary_relics[grade]
	chest["card_options"] = rules.chest_card_options[grade]
	chest["card_picks"] = rules.chest_card_picks[grade]
	chest["act"] = act_name()
	gold += rules.chest_gold[grade]
	boss_chest = chest
	chest_turns = 0
	chest_seconds = 0.0
	chest_par_turns = 0


## Gold the gold you hold now earns when you win a fight.
func interest() -> int:
	if rules.interest_step <= 0:
		return 0
	return mini(gold / rules.interest_step, rules.interest_max)


## Called after a battle. Returns the next screen.
## `player_hp`: the Player's HP at the end of the fight, in fight points (PlayerHp).
## `wounds`: CardInstance -> fraction of HP missing for heroes that survived.
## `seconds`: length of the fight, -1 if unknown.
func finish_battle(winner: String, player_hp: int, downed: Array[CardInstance] = [], wounds: Dictionary = {},
		seconds: float = -1.0) -> String:
	# Taken before fallen heroes leave the board.
	var fingerprint := _fingerprint()
	var team_changed := _team_fingerprint != "" and fingerprint != _team_fingerprint
	_team_fingerprint = fingerprint
	last_bond_gains.clear()
	_bond_card = null
	_granted.clear()
	merges_left = rules.merges_per_fight
	hp = mini(PlayerHp.to_hp(player_hp), max_hp)
	# Damage stays on heroes until a campfire or well heals it.
	for hero: CardInstance in wounds:
		if not hero.offstage:
			hero.wound = clampf(wounds[hero], 0.0, 0.95)
	# Whoever fell leaves the board. A hero leaves the run after a won fight (_bury), a totem
	# goes back to the bench. A revived hero that stood at the end has wounds and stays.
	var dead: Array[CardInstance] = []
	for hero in downed:
		if hero.offstage or wounds.has(hero):
			continue
		if hero.data.is_totem():
			hero.wound = rules.fallen_wound
		elif not dead.has(hero):
			dead.append(hero)
		if is_on_board(hero):
			board.erase(hero_cell(hero))
	_tick_blessings()
	_update_you_slots()
	last_interest = 0
	last_fast_gold = 0
	# Won or lost, what a thief or a toll took is gone.
	last_gold_lost = 0
	if _fight_sim != null:
		last_gold_lost = clampi(_fight_sim.gold_lost(), 0, gold)
		ultimate_charge = _fight_sim.ultimate_charge
	gold -= last_gold_lost
	_fight_sim = null
	# There is no retreat: a fight that isn't won ends the run.
	if hp <= 0 or winner != "player":
		end_run(false)
		return "result"
	boss_chest = {}
	world_unlocks.clear()
	if not _pace_noted:
		fight_rating = {}
		_pace_turns = 0
	_pace_noted = false
	_bury(dead)
	var encounter := current_encounter()
	last_gold_reward = roll_battle_gold()
	_rolled_gold = -1
	# Interest counts the gold held before this fight's own gold.
	last_interest = interest()
	last_fast_gold = fast_gold(_pace_turns)
	_pace_turns = 0
	gold += last_interest + last_gold_reward + last_fast_gold
	_grow_relics(not downed.is_empty(), team_changed, seconds)
	_add_scars(wounds)
	if map[current_node].type in [MapNode.Type.ELITE, MapNode.Type.BOSS]:
		_grow_bonds()
	if map[current_node].type == MapNode.Type.BOSS:
		# Every boss gives a relic. The last boss of an act opens the next act.
		pending_relic_choice = true
		has_ban_breaker = false
		bosses_beaten += 1
		_open_chest()
		# The first three also give a buff tile, or a totem.
		if places_heroes():
			_offer_tiles()
		else:
			_offer_totems()
		# Everyone is whole again the moment the boss falls.
		hp = max_hp
		for card in deck:
			card.wound = 0.0
		if map[current_node].floor_index == act_floors() - 1:
			var slot := _slot_ahead()
			var spells := _spells_ahead()
			pending_next_act = true
			card_raise = not CardRaise.raisable(self).is_empty()
			if slot:
				_queue_pick(&"deck_hero", &"boss")["world"] = act
			if spells:
				for i in rules.boss_spells:
					_queue_pick(&"deck_spell", &"boss")["world"] = act
			_unlock_found()
			if act == 2:
				_goal_event(&"boss_world_2")
			if act == rules.worlds_per_run and not cleared_all_acts:
				_clear_all_acts()
		_offer_after_fight()
		changed.emit()
		return "shop"
	pending_relic_choice = false
	if is_elite_node():
		_offer_after_fight()
	changed.emit()
	return "shop"


## The world is survived: its locked finds are yours.
func _unlock_found() -> void:
	for card in found_cards:
		if SaveManager.unlock_card(card):
			world_unlocks.append(card)
	found_cards.clear()


## Fallen heroes are gone for good, a merged one with both halves; their gear goes to the bag,
## unlocked. Together they queue one pick of a new hero.
func _bury(dead: Array[CardInstance]) -> void:
	if dead.is_empty():
		return
	var exclude: Array[CardData] = []
	for hero in dead:
		exclude.append(hero.data)
		if hero.part != null:
			exclude.append(hero.part)
		pending_level_ups = pending_level_ups.filter(func(e: Dictionary) -> bool: return e["card"] != hero)
		remove_card(hero)
		hero.wound = 0.0
		fallen.append(hero)
	var lowest := 0
	for hero in heroes():
		lowest = hero.level if lowest == 0 else mini(lowest, hero.level)
	var pick := _queue_pick(&"deck_hero", &"fallen")
	pick["fallen"] = " and ".join(dead.map(func(hero: CardInstance) -> String: return hero.data.display_name))
	pick["level"] = dead.map(func(hero: CardInstance) -> int: return replacement_level(lowest, hero.level)).max()
	pick["exclude"] = exclude


## Level of the hero that replaces a fallen one: that of your weakest living hero, but below the
## fallen one. At least 1; `lowest_alive` is 0 when nobody lives.
static func replacement_level(lowest_alive: int, dead_level: int) -> int:
	return clampi(lowest_alive, 1, maxi(dead_level - 1, 1))


## Now and not in end_run(), so a run that goes on in Eternal counts, however it ends.
func _record_class_win() -> void:
	if player_class == null or not SaveManager.record_class_win(player_class.id):
		return
	for other in CardDB.all_classes():
		if other.unlocked_by != &"" and other.unlocked_by == player_class.id:
			last_unlocked_class = other.id
			return


## Sorted board heroes (or companions) and the skills of those heroes and you, without position,
## level or items.
func _fingerprint() -> String:
	var team: Array[String] = []
	var skills: Array[String] = []
	var holders: Array = board.values() + companions()
	for hero: CardInstance in holders:
		team.append("%s:%d:%s" % [hero.data.id, hero.origin, hero.part.id if hero.part != null else &""])
	if you != null:
		holders.append(you)
	for holder: CardInstance in holders:
		for skill in holder.skills:
			skills.append("%s:%s" % [skill.data.id, skill.part.id if skill.part != null else &""])
	team.sort()
	skills.sort()
	return ",".join(team) + "|" + ",".join(skills)


## Stacks of the growth relics after a won fight.
func _grow_relics(fell: bool, team_changed: bool, seconds: float) -> void:
	for relic in relics:
		for effect in relic.effects:
			var rule := effect as RuleRelicEffect
			if rule == null or rule.growth == RuleRelicEffect.Growth.NONE:
				continue
			var stacks := int(relic_stacks.get(relic.id, 0))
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
						gold += bonus
						last_gold_reward += bonus
					elif seconds > float(rule.values["slow"]):
						stacks -= 1
				RuleRelicEffect.Growth.CHANGED:
					stacks += int(team_changed)
			relic_stacks[relic.id] = clampi(stacks, 0, rule.max_stacks)


## Veteran's Scar: survivors that ended the fight low on HP gain a scar.
func _add_scars(wounds: Dictionary) -> void:
	var veteran := _rule_effect(relics, &"veteran")
	if veteran == null:
		return
	for hero: CardInstance in wounds:
		if hero.offstage or hero.data.is_totem():
			continue
		if (1.0 - float(wounds[hero])) * 100.0 < float(veteran.values["limit"]):
			hero.scars = mini(hero.scars + 1, int(veteran.values["max"]))


## Half a heart for every hero still standing after a hard fight (fallen ones left the board),
## or for every companion.
func _grow_bonds() -> void:
	if not rules.hearts_enabled:
		return
	for hero: CardInstance in board.values() if places_heroes() else companions():
		if not hero.data.is_totem() and hero.bond < BondData.CLOSE:
			hero.bond += 1
			last_bond_gains.append(hero)


# ---------------------------------------------------------------- hearts

## A campfire, nobody talked at it yet, and this hero of yours has something to say.
func can_talk(hero: CardInstance) -> bool:
	if not active or not rules.hearts_enabled or current_node < 0 or map[current_node].type != MapNode.Type.REST:
		return false
	if _talk_key == Vector2i(act, current_node) or hero == null or not deck.has(hero):
		return false
	return hero.data.kind == CardData.Kind.HERO and BondData.of(hero.data.unit) != null


## {"love": bool, "line": String, "answers": Array[String] in shown order}, {} if you can't talk.
## The same on every call; the talk only counts once it is answered.
func start_talk(hero: CardInstance) -> Dictionary:
	if not can_talk(hero):
		return {}
	var bond := BondData.of(hero.data.unit)
	if _is_love_scene(hero):
		var answers: Array[String] = [bond.love_answer, LOVE_FRIENDS, LOVE_LATER]
		if not bond.romance:
			answers.erase(LOVE_FRIENDS)
		return {"love": true, "line": bond.love_line, "answers": answers}
	var chat: Dictionary = bond.chats[_pick_chat(bond)]
	var shown: Array[String] = []
	for index in _answer_order(bond):
		shown.append(chat["answers"][index])
	return {"love": false, "line": chat["line"], "answers": shown}


## {"reply": String, "gain": half hearts, "love": bool}, {} if you can't talk or there is no such answer.
func answer_talk(hero: CardInstance, shown_index: int) -> Dictionary:
	if not can_talk(hero) or shown_index < 0 or shown_index > 2:
		return {}
	var bond := BondData.of(hero.data.unit)
	var before := hero.bond
	var reply: String
	var love := false
	if _is_love_scene(hero):
		if not bond.romance and shown_index == 1:
			shown_index = 2 # "Not yet." is the second answer here.
		love = shown_index < 2
		if love:
			hero.bond = BondData.LOVE
		reply = bond.love_reply if shown_index == 0 else LOVE_REPLIES[shown_index - 1]
	else:
		var chat := _pick_chat(bond)
		var answer: int = _answer_order(bond)[shown_index]
		if answer == 0:
			hero.bond = maxi(hero.bond, mini(hero.bond + 2, BondData.CLOSE))
		reply = bond.chats[chat]["replies"][answer]
		var had: Array = _chats_had.get(bond.id, [])
		had.erase(chat)
		had.append(chat)
		_chats_had[bond.id] = had
		SaveManager.mark_chat_seen(bond.id, chat)
	_talk_key = Vector2i(act, current_node)
	changed.emit()
	return {"reply": reply, "gain": hero.bond - before, "love": love}


func _is_love_scene(hero: CardInstance) -> bool:
	return hero.bond >= BondData.CLOSE and beloved() == null


## The first chat not had this run, never seen ones first; else the one had longest ago.
func _pick_chat(bond: BondData) -> int:
	var had: Array = _chats_had.get(bond.id, [])
	var fresh: Array = range(bond.chats.size()).filter(func(i: int) -> bool: return not had.has(i))
	if fresh.is_empty():
		return had[0]
	for index: int in fresh:
		if not SaveManager.has_seen_chat(bond.id, index):
			return index
	return fresh[0]


## Shown position -> answer index in the data, fixed per node and hero.
func _answer_order(bond: BondData) -> Array[int]:
	var roll := RandomNumberGenerator.new()
	roll.seed = hash("talk:%d:%d:%d:%s" % [seed_value, act, current_node, bond.id])
	var left: Array[int] = [0, 1, 2]
	var order: Array[int] = []
	while not left.is_empty():
		order.append(left.pop_at(roll.randi_range(0, left.size() - 1)))
	return order


## The hero you are in love with, or null.
func beloved() -> CardInstance:
	if not rules.hearts_enabled:
		return null
	for card in deck:
		if card.bond >= BondData.LOVE and card.data.kind == CardData.Kind.HERO:
			return card
	return null


## The card you share with your love while that hero is on the board, else null. Built here,
## never part of the deck; the same instance for the whole fight. None for companions:
## BondRules only casts for heroes on the board.
func bond_card() -> CardInstance:
	var hero := beloved()
	if hero == null or not is_on_board(hero):
		return null
	var bond := hero.bond_skill()
	if bond == null:
		return null
	var key := "%d:%s:%d:%d:%d" % [hero.uid, bond.id, hero.level, act, current_node]
	if _bond_card == null or key != _bond_card_key:
		var data := CardData.new()
		data.id = StringName("bond_%s" % bond.id)
		data.kind = CardData.Kind.PLAYER
		data.display_name = bond.skill_name
		data.art = UnitSprite.portrait_of(hero.data.unit.art)
		var unit: UnitData = CardDB.library.units.get(bond.id)
		data.element = unit.element if unit != null else hero.data.element
		data.cost = rules.bond_card_cost
		data.in_reward_pool = false
		data.description = bond.describe(hero.data.unit.skill_power_at(hero.level))
		var effect := BondEffect.new()
		effect.bond_id = bond.id
		data.effects = [effect]
		_bond_card = CardInstance.new(data)
		_bond_card_key = key
	return _bond_card


## The run is won: once per run.
func _clear_all_acts() -> void:
	cleared_all_acts = true
	SaveManager.add_gems(rules.victory_gems)
	_goal_event(&"run_won")
	_record_class_win()


## A save of a run with another number of worlds. A run that was won stays in Eternal; one with
## more worlds than a run has now keeps the boss it shows for the last world, and is won and goes
## on as Eternal if it is past that world. True if it is won by this. A shorter run just goes on.
func settle_worlds() -> bool:
	var worlds := rules.worlds_per_run
	if boss_ids.size() >= worlds:
		if act == worlds:
			final_boss_id = boss_ids[worlds - 1]
		boss_ids.resize(worlds - 1)
	if cleared_all_acts:
		# Won in a shorter game: Eternal starts after the worlds of now.
		if act < worlds or (act == worlds and not pending_next_act):
			act = worlds + 1
			pending_next_act = false
			current_node = -1
			map.clear() # settle_route() makes the new one.
		return false
	if not (is_eternal() or (act == worlds and pending_next_act)):
		return false
	_clear_all_acts()
	return true


func end_run(victory: bool) -> void:
	victory = victory or cleared_all_acts
	last_victory = victory
	gems_earned = total_floor() * 3 + (rules.victory_gems if cleared_all_acts else 0)
	SaveManager.add_gems(total_floor() * 3)
	SaveManager.record_run(victory, total_floor())
	if is_eternal():
		Leaderboard.submit(eternal_score(), String(player_class.id) if player_class else "", total_floor())
	active = false
	shop_locked = false
	shop_kept = {}
	if owns_save:
		RunSave.clear()
		owns_save = false
	changed.emit()


# ---------------------------------------------------------------- deck and board

## Cards you can draw in a fight: spells, player cards and curses.
## Heroes and gear are not cards you draw; see bench() and bag().
func draw_pile() -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data.is_combat_card())


## The hands, pile and energy of the fight that starts now.
func fight_deck() -> FightDeck:
	var fight := FightDeck.new(rules, draw_pile(), hand_size(), energy_per_hand(), rng, _first_hand_less())
	fight.set_granted(granted_cards())
	return fight


## Cards the first hand of a boss fight misses because of its bans.
func _first_hand_less() -> int:
	if has_ban_breaker or current_node < 0 or current_node >= map.size() or map[current_node].type != MapNode.Type.BOSS:
		return 0
	var less := 0
	for ban in bans:
		var data: BanData = CardDB.library.bans.get(ban["id"])
		if data != null and data.id == &"small_hand":
			less += int(data.value("cards"))
	return less


## The extra cards that worn skills give (CardData.granted_card), never part of the deck itself.
## The same instances as long as nothing about the skill or its wearer changes. `fighting` leaves
## out the skills of heroes on the bench.
func granted_cards(fighting := true) -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	for holder in _holders():
		if fighting and not holder.is_you and not is_on_board(holder):
			continue
		for gear in holder.items:
			for half: Array in [[gear.data, gear.level], [gear.part, gear.part_level]]:
				if half[0] != null and half[0].granted_card != null:
					list.append_array(_granted_by(holder, gear, half[0], half[1]))
		if holder.uses_kit():
			list.append_array(_hero_cards(holder))
	return list


## The CARDs and the ULTIMATE of a hero. The same instances for the whole run; their text follows its stats.
func _hero_cards(hero: CardInstance) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	var stats := HeroStats.of(hero, rules)
	var last: CardInstance = null
	for move in hero.hero_moves():
		if move.is_ultimate() and last != null:
			last.data = last.data.with_move(move, stats) # Merged: both ultimates in one card.
			continue
		var slot := "%d:%s" % [hero.uid, move.id]
		if not _granted.has(slot):
			var made := CardInstance.new(null, 1)
			made.hero = hero
			_granted[slot] = {"key": "", "cards": [made] as Array[CardInstance]}
		var card: CardInstance = _granted[slot]["cards"][0]
		card.data = move.make_card(hero.data.unit if HeroMoveData.owns(hero.data.unit, move) else hero.part.unit, stats)
		cards.append(card)
		if move.is_ultimate():
			last = card
	return cards


func _granted_by(holder: CardInstance, gear: CardInstance, skill: CardData, level: int) -> Array[CardInstance]:
	var cards: Array[CardInstance] = []
	var extra := 0 if holder.is_you else roundi(preview_unit(holder).skill_armor * skill.granted_thorns_per_def)
	var slot := "%d:%s" % [gear.uid, skill.id]
	var key := "%d:%d:%d" % [holder.uid, level, extra]
	if not _granted.has(slot) or _granted[slot]["key"] != key:
		var data := skill.granted_card.with_thorns(level, extra, holder.data.display_name if holder.data != null else "")
		for i in skill.granted_count:
			cards.append(CardInstance.new(data, level))
		_granted[slot] = {"key": key, "cards": cards}
	cards.assign(_granted[slot]["cards"])
	return cards


## Every hero you own, on the board or not. Without totems.
func heroes() -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.HERO and not c.data.is_totem())


func totems() -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data.is_totem())


## False: the heroes of this class stay off the board and lend their skills (companions()).
func places_heroes() -> bool:
	return player_class == null or player_class.places_heroes


func _class_id() -> StringName:
	return player_class.id if player_class != null else &""


## Everything of yours that can stand on the board: totems, and heroes if your class places them.
func board_pieces() -> Array[CardInstance]:
	return deck.filter(_can_stand)


func _can_stand(card: CardInstance) -> bool:
	return card.data.kind == CardData.Kind.HERO and (card.data.is_totem() or places_heroes())


## Pieces that wait to be placed.
func bench() -> Array[CardInstance]:
	return board_pieces().filter(func(c: CardInstance) -> bool: return not is_on_board(c))


# ---------------------------------------------------------------- places and picks

## Heroes that can stand on the board now (the slots, see GameRules); totems do not count.
func board_limit() -> int:
	return mini(mini(rules.start_slots + worlds_beaten(), rules.max_slots), rules.roster_size)


## Heroes you can own at once, on the board or not; totems do not count.
func roster_limit() -> int:
	if not places_heroes():
		return rules.roster_size
	return mini(board_limit() + rules.bench_places, rules.roster_size)


## Energy it takes to put this piece on the board: heroes are free, totems are not.
func place_cost(card: CardInstance) -> int:
	return card.get_cost() if card.data.is_totem() else 0


static func _is_hero(data: CardData) -> bool:
	return data.kind == CardData.Kind.HERO and not data.is_totem()


## True if this would be a hero or totem you have no place for.
func _roster_refuses(data: CardData) -> bool:
	if data.is_totem():
		return totems().size() >= rules.max_totems and find_instance(data) == null
	return _is_hero(data) and heroes().size() >= roster_limit() and find_instance(data) == null


## `why` tells the screens where the pick comes from: &"start", &"boss" (with "world"), &"fallen" (the pick also
## gets "fallen": the name of who died) or &"campfire". Old saves have none, or &"places" and &"elite".
## One place gives one new hero at most: a second hero pick joins the one that waits already, with
## the latest reason. The campfire is apart: it costs you the rest, and so are the two picks a run
## starts with. Returns the pick.
func _queue_pick(kind: StringName, why: StringName = &"") -> Dictionary:
	var options: Array[CardData] = []
	var place := Vector2i(act, current_node)
	if kind in HERO_PICKS and why != &"campfire" and why != &"start":
		for pick in pending_picks:
			if not pick["kind"] in HERO_PICKS or pick.get("place") != place:
				continue
			if kind == &"deck_hero":
				pick["kind"] = kind
				pick["why"] = why
				pick["options"] = options # They may be rolled for a recruit.
			return pick
	pending_picks.append({"kind": kind, "options": options, "why": why, "place": place})
	return pending_picks.back()


## The pick the player has to make now, {} without one. Its options are rolled the first time
## (a hero pick with too few is filled up); picks without any option disappear.
func next_pick() -> Dictionary:
	while not pending_picks.is_empty():
		var pick := pending_picks[0]
		if pick["kind"] == &"relic":
			if _fill_relic_pick(pick):
				return pick
			pending_picks.pop_front()
			continue
		var options: Array[CardData] = []
		options.assign((pick["options"] as Array).filter(can_acquire))
		if pick.get("why") == &"start" and pick["kind"] == &"deck_hero":
			options.assign(options.filter(func(c: CardData) -> bool: return find_instance(c) == null))
		if options.is_empty() and pick["kind"] != &"deck_hero":
			options = _roll_pick(pick["kind"])
		elif pick["kind"] == &"deck_hero" and options.size() < PICK_OPTIONS:
			_fill_hero_options(options, pick.get("exclude", []))
		if pick.get("why") == &"start" and pick["kind"] == &"deck_hero":
			_offer_start_element(options)
		if not options.is_empty():
			pick["options"] = options
			return pick
		pending_picks.pop_front()
	return {}


## Takes option `index` of next_pick(). Returns the text of acquire(), "" without such an option.
func take_pick(index: int) -> String:
	var pick := next_pick()
	if pick.is_empty() or index < 0 or index >= pick["options"].size():
		return ""
	if pick["kind"] == &"relic":
		return _take_start_relic(pick["options"][index])
	var data: CardData = pick["options"][index]
	var level := pick_level(data)
	pending_picks.pop_front()
	var owned := deck.size()
	var text := acquire(data)
	# Replacements and heroes of later worlds start above level 1, with a perk for every level.
	if deck.size() > owned and data.kind == CardData.Kind.HERO:
		var card: CardInstance = deck.back()
		while card.level < mini(level, max_level_of(data)):
			card.level += 1
			_queue_level_up(card)
		changed.emit()
	return text


## The level `data` has after taking it in the pick of next_pick().
func pick_level(data: CardData) -> int:
	if find_instance(data) != null:
		return level_after_acquire(data)
	var level := int(next_pick().get("level", 1))
	if data.kind == CardData.Kind.HERO and not data.is_totem():
		return maxi(level, rules.hero_join_levels[clampi(act, 1, rules.hero_join_levels.size()) - 1])
	return level


## Only a recruit or a spell can be turned down.
func skip_pick() -> bool:
	if next_pick().get("kind") not in [&"recruit", &"deck_spell"]:
		return false
	pending_picks.pop_front()
	changed.emit()
	return true


# ---------------------------------------------------------------- start relic

## Rolls the options of the &"relic" pick once. False when there is nothing to offer.
func _fill_relic_pick(pick: Dictionary) -> bool:
	var options: Array[RelicData] = []
	for relic: Variant in pick["options"]: # An unrolled pick holds an empty Array[CardData].
		if relic is RelicData and not relics.has(relic):
			options.append(relic)
	if not options.is_empty():
		pick["options"] = options
		return true
	var all: Array[RelicData] = []
	for relic in CardDB.all_relics():
		if relic.start_choice and not relics.has(relic) and (places_heroes() or not relic.needs_heroes):
			all.append(relic)
	# One with an element and one without, the third any.
	for with_element: bool in [true, false]:
		_pick_start_relic(options, all.filter(func(r: RelicData) -> bool:
				return (r.element != CardData.Element.NEUTRAL) == with_element))
	while options.size() < PICK_OPTIONS and options.size() < all.size():
		_pick_start_relic(options, all.filter(func(r: RelicData) -> bool: return not options.has(r)))
	if options.is_empty():
		return false
	_shuffle(options)
	_set_start_relics(pick, options)
	if tracks_bosses():
		var ids: Array[StringName] = []
		ids.assign(options.map(func(r: RelicData) -> StringName: return r.id))
		SaveManager.note_start_relics(ids)
	return true


## One of `pool`, if it has any: preferably not offered at the start of the previous run.
func _pick_start_relic(options: Array[RelicData], pool: Array) -> void:
	var fresh := pool.filter(func(r: RelicData) -> bool: return not start_relic_exclude.has(r.id))
	var from := pool if fresh.is_empty() else fresh
	if not from.is_empty():
		options.append(from[rng.randi_range(0, from.size() - 1)])


## Puts these options in the start relic pick, each with its two cards.
func _set_start_relics(pick: Dictionary, options: Array[RelicData]) -> void:
	var cards := {}
	for relic in options:
		cards[relic.id] = _roll_start_cards(relic)
	pick["options"] = options
	pick["cards"] = cards


## For balance runs and tests: these relics are the options of the waiting start relic pick.
func offer_start_relics(options: Array[RelicData]) -> bool:
	if next_pick().get("kind") != &"relic":
		return false
	_set_start_relics(pending_picks[0], options)
	return true


## Two Common combat cards of the relic's element (the same one twice if there is only one).
func _roll_start_cards(relic: RelicData) -> Array[CardData]:
	if relic.element == CardData.Element.NEUTRAL:
		return [] as Array[CardData]
	var pool := _offer_pool().filter(func(c: CardData) -> bool:
		return c.is_castable() and c.element == relic.element and c.rarity == CardData.Rarity.COMMON)
	var cards := _draw_offers(pool, START_RELIC_CARDS, Callable(), 0.0, false)
	if cards.size() == 1:
		cards.append(cards[0])
	return cards


## The cards that come with `relic` in the waiting start relic pick; none without an element.
func start_relic_cards(relic: RelicData) -> Array[CardData]:
	var cards: Array[CardData] = []
	for pick in pending_picks:
		if pick["kind"] == &"relic":
			cards.assign(pick.get("cards", {}).get(relic.id, []))
	return cards


func _take_start_relic(relic: RelicData) -> String:
	var cards := start_relic_cards(relic)
	pending_picks.pop_front()
	add_relic(relic)
	start_element = relic.element
	for card in cards:
		if find_instance(card) == null and is_locked_find(card):
			_record_find(card)
		_add_or_merge(card)
	changed.emit()
	return "%s joins your relics." % relic.display_name


## A start relic with an element brings at least one hero of it into the start hero pick, if your
## reserve has one and you have none yet.
func _offer_start_element(options: Array[CardData]) -> void:
	var of_element := func(c: CardData) -> bool: return c.element == start_element
	if start_element == CardData.Element.NEUTRAL or options.any(of_element) \
			or heroes().any(func(hero: CardInstance) -> bool: return hero.defense_element() == start_element):
		return
	var pool := reserve.filter(func(c: CardData) -> bool:
		return _is_hero(c) and not c.shelved and _suits(c) and can_acquire(c) and of_element.call(c))
	if pool.is_empty():
		return
	var hero: CardData = pool[rng.randi_range(0, pool.size() - 1)]
	if options.size() < PICK_OPTIONS:
		options.append(hero)
	else:
		options[rng.randi_range(0, options.size() - 1)] = hero


## deck_skill comes from the reserve; a deck_spell is any spell, often one you own (it levels up);
## a recruit is any other hero, often one you own. A class that places no heroes gets no hero
## picks after the start, so its recruits can also be the heroes left in its deck.
func _roll_pick(kind: StringName) -> Array[CardData]:
	if kind == &"deck_spell":
		return _draw_offers(_offer_pool().filter(func(c: CardData) -> bool: return c.is_castable()),
				PICK_OPTIONS, _is_known_spell, rules.known_spell_share, true)
	if kind == &"recruit":
		var pool := _recruit_pool()
		if not places_heroes():
			pool.append_array(reserve.filter(func(c: CardData) -> bool:
				return _is_hero(c) and not c.shelved and _suits(c) and can_acquire(c)))
		return _draw_offers(pool, PICK_OPTIONS, _is_known_hero, rules.known_hero_share, false)
	var pool := reserve.filter(func(c: CardData) -> bool:
		return c.is_gear() and not c.shelved and _suits(c) and can_acquire(c))
	return _draw_offers(pool, PICK_OPTIONS, Callable(), 0.0, false)


## A hero pick always has PICK_OPTIONS choices while there are enough: your own heroes from the
## reserve first, then (not for a replacement) those of the class's starting deck, then any
## hero you could recruit. Never one you own, the pick has to bring an extra hero; only with a
## full roster it levels one of yours up instead.
func _fill_hero_options(options: Array[CardData], exclude: Array) -> void:
	var groups: Array = [reserve]
	# With a hero limit the starting deck is just the hero you began with.
	if exclude.is_empty() and player_class.hero_limit == 0:
		groups.append(player_class.starting_deck)
	groups.append(_recruit_pool())
	for group: Array in groups:
		var pool: Array = []
		for c: CardData in group:
			if _is_hero(c) and not c.shelved and _suits(c) and can_acquire(c) \
					and not options.has(c) and not exclude.has(c) and not pool.has(c) and find_instance(c) == null:
				pool.append(c)
		if options.size() < PICK_OPTIONS and not pool.is_empty():
			options.append_array(_draw_offers(pool, PICK_OPTIONS - options.size(), Callable(), 0.0, false))
	if player_class.hero_limit > 0:
		_fit_one_hero(options, exclude)
	if options.is_empty() and heroes().size() >= roster_limit():
		var own: Array = []
		for hero in heroes():
			if not own.has(hero.data) and can_acquire(hero.data):
				own.append(hero.data)
		options.append_array(_draw_offers(own, PICK_OPTIONS, Callable(), 0.0, false))


## At least one of the heroes to choose from fits your build, while there is such a hero.
func _fit_one_hero(options: Array[CardData], exclude: Array) -> void:
	if options.is_empty() or options.any(fits_build):
		return
	var pool := _recruit_pool().filter(func(c: CardData) -> bool:
		return fits_build(c) and can_acquire(c) and not exclude.has(c) and find_instance(c) == null)
	if not pool.is_empty():
		options[rng.randi_range(0, options.size() - 1)] = pool[rng.randi_range(0, pool.size() - 1)]


func _recruit_pool() -> Array:
	return _offer_pool().filter(_is_hero)


## Room for a new hero, or one of yours can level up.
func can_recruit() -> bool:
	return not _recruit_pool().is_empty()


## Campfire "recruit", instead of resting: queues a recruit pick.
func rest_recruit() -> bool:
	if not can_recruit():
		return false
	_queue_pick(&"recruit", &"campfire")
	changed.emit()
	return true


# ---------------------------------------------------------------- companions

## Heroes that can come along in this world; 0 for a class that places its heroes.
func companion_limit() -> int:
	return 0 if places_heroes() else rules.companions_in(act)


## The heroes that lend their skill cards in a fight, in deck order.
func companions() -> Array[CardInstance]:
	return heroes().filter(func(c: CardInstance) -> bool: return _companions.has(c)).slice(0, companion_limit())


## Takes a hero along or lets it rest. False if there is no room or it is not such a hero.
func set_companion(card: CardInstance, on: bool) -> bool:
	if places_heroes() or not heroes().has(card):
		return false
	var chosen := companions()
	if chosen.has(card) == on:
		return true
	if on and chosen.size() >= companion_limit():
		return false
	if on:
		_companions.append(card)
	else:
		_companions.erase(card)
	changed.emit()
	return true


## Resting heroes take the free places, in deck order.
func _fill_companions() -> void:
	for hero in heroes():
		if companions().size() >= companion_limit():
			return
		if not _companions.has(hero):
			_companions.append(hero)


## After loading a run: one from before a class stopped placing heroes takes them off the board,
## with their gear back in the bag. Also empties You of a class that no longer wears items.
func settle_class() -> void:
	_update_you_slots()
	if places_heroes():
		return
	var changed_class := false
	for hero in heroes():
		if hero.offstage:
			continue
		changed_class = true
		if is_on_board(hero):
			board.erase(hero_cell(hero))
		for item in hero.items:
			item.locked = false
		hero.items.clear()
		hero.wound = 0.0
		hero.offstage = true
	if changed_class:
		_fill_companions()
	if not tile_offer.is_empty():
		tile_offer.clear()
		_offer_totems()


# ---------------------------------------------------------------- board and gear


## Items and skills that nobody (hero or you) has equipped.
func bag() -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data.is_gear() and holder_of(c) == null)


func is_on_board(card: CardInstance) -> bool:
	return board.values().has(card)


## The hero (board or bench) or `you` that has this item or skill equipped, or null.
func holder_of(gear: CardInstance) -> CardInstance:
	for holder in _holders():
		if holder.items.has(gear):
			return holder
	return null


## Everyone who can carry gear: your heroes and you.
func _holders() -> Array[CardInstance]:
	var list := heroes()
	if you != null:
		list.append(you)
	return list


func hero_cell(card: CardInstance) -> Vector2i:
	for cell in board:
		if board[cell] == card:
			return cell
	return Vector2i(-1, -1)


func place_hero(card: CardInstance, cell: Vector2i) -> bool:
	if not _can_stand(card) or not BattleSim.is_player_cell(cell) or board.has(cell):
		return false
	if not card.data.is_totem() and board.values().filter(
			func(c: CardInstance) -> bool: return not c.data.is_totem()).size() >= board_limit():
		return false
	board[cell] = card
	changed.emit()
	return true


## The battlefield of the current fight.
func board_layout() -> BoardLayout:
	var encounter := current_encounter()
	var layout := BoardLayout.for_fight(act, floor_number(),
		encounter.main_element() if encounter != null else CardData.Element.NEUTRAL,
		encounter.arena() if encounter != null else &"")
	layout.add_tiles(buff_tiles)
	return layout


## True if _offer_tiles() of this tier would offer anything.
func _has_tile(tier: int) -> bool:
	return tier <= BuffTileData.MAX_TIER and BoardLayout.TILE_CELLS.keys().any(
			func(zone: UnitData.Zone) -> bool: return not CardDB.buff_tiles(tier, zone).is_empty())


## The n-th boss offers tier n: one random tile per zone.
func _offer_tiles() -> void:
	tile_offer.clear()
	var tier := buff_tiles.size() + 1
	if tier > BuffTileData.MAX_TIER:
		return
	for zone: UnitData.Zone in BoardLayout.TILE_CELLS:
		var pool := CardDB.buff_tiles(tier, zone)
		if not pool.is_empty():
			tile_offer.append(pool[rng.randi_range(0, pool.size() - 1)])


## Three totems you can get now, after the same bosses that give other classes a tile.
func _offer_totems() -> void:
	totem_offer.clear()
	if bosses_beaten <= BuffTileData.MAX_TIER:
		var pool := _offer_pool().filter(func(c: CardData) -> bool: return c.is_totem())
		totem_offer = _draw_offers(pool, TOTEM_OFFERS, Callable(), 0.0, false)


## Gives you totem `index` of the offer for free. False without such an offer.
func take_totem_offer(index: int) -> bool:
	if index < 0 or index >= totem_offer.size():
		return false
	var data := totem_offer[index]
	totem_offer.clear()
	acquire(data)
	return true


## The buff tile you choose after one of the first bosses.
func add_buff_tile(tile: BuffTileData) -> void:
	if tile in tile_offer:
		tile_offer.clear()
		buff_tiles.append(tile)
		changed.emit()


## Heroes keep their cells between fights; those whose cell does not exist on this
## battlefield move to the nearest free one.
func settle_board() -> void:
	var layout := board_layout()
	for cell: Vector2i in board.keys():
		if layout.has_cell(cell):
			continue
		var spot := layout.nearest_free(cell, board, BattleSim.PLAYER_FIRST_ROW, BattleSim.BOARD_HEIGHT - 1)
		if spot != Vector2i(-1, -1):
			board[spot] = board[cell]
			board.erase(cell)


## Moves (or swaps) heroes on the board during preparation.
func move_hero(from: Vector2i, to: Vector2i) -> void:
	if not board.has(from) or not BattleSim.is_player_cell(to) or from == to:
		return
	var other: CardInstance = board.get(to)
	board[to] = board[from]
	if other != null:
		board[from] = other
	else:
		board.erase(from)
	changed.emit()


## Takes a hero off the board; it waits on the bench with its gear.
func bench_hero(card: CardInstance) -> bool:
	if not is_on_board(card):
		return false
	board.erase(hero_cell(card))
	changed.emit()
	return true


## Why this hero (or You) can't wear this item at all, "" if it can. `slot`: the one it would go in.
func gear_refusal(gear: CardInstance, hero: CardInstance, slot: int = -1) -> String:
	var reason := ItemRules.legendary_refusal(gear, hero, slot, holder_of(gear))
	if reason != "":
		return reason
	var pieces: Array[CardData] = [gear.data]
	if gear.part != null:
		pieces.append(gear.part)
	if hero.is_you:
		if not you_wears_items():
			return "You can't wear items."
		return "Only a hero can use %s." % gear.get_display_name() if pieces.any(func(c: CardData) -> bool: return c.gear_rule != &"") else ""
	if not hero.uses_kit():
		return ""
	var brings := pieces.filter(func(c: CardData) -> bool: return c.gear_skill != &"").size()
	var has := hero.move_skills().size() + hero.item_moves().size()
	if slot >= 0 and slot < hero.items.size() and hero.items[slot].data.gear_skill != &"":
		has -= 1
	return "%s has %d SKILLs already." % [hero.base_name(), HeroMoveData.MAX_SKILLS] if brings > 0 and has + brings > HeroMoveData.MAX_SKILLS else ""


## Items with a SKILL go back to the bag while the hero has more than two.
func _make_skill_room(hero: CardInstance) -> void:
	for item: CardInstance in hero.items.duplicate():
		if hero.move_skills().size() + hero.item_moves().size() > HeroMoveData.MAX_SKILLS and item.data.gear_skill != &"":
			hero.items.erase(item)
			item.locked = false


## Equips an item or skill for free on a hero or on `you`, from the bag or another holder.
## Gear that was in `slot` (or the first unlocked one when full) swaps places with it.
## Locked gear can't be moved or replaced.
func equip(gear: CardInstance, hero: CardInstance, slot: int = -1) -> bool:
	if not gear.data.is_gear() or hero.item_slots() <= 0 or hero.items.has(gear) or gear_refusal(gear, hero, slot) != "":
		return false
	var from := holder_of(gear)
	if from != null and gear.locked:
		return false
	var index := -1
	if slot >= 0 and slot < hero.items.size():
		index = slot
		if hero.items[index].locked:
			return false
	elif not hero.has_free_item_slot():
		for i in hero.items.size():
			if not hero.items[i].locked:
				index = i
				break
		if index < 0:
			return false
	if index >= 0 and gear_refusal(gear, hero, index) != "": # The swapped item has to fit too.
		return false
	var from_index := from.items.find(gear) if from != null else -1
	if from != null:
		from.items.remove_at(from_index)
	if index < 0:
		hero.items.append(gear)
	else:
		if from != null:
			from.items.insert(from_index, hero.items[index])
		hero.items[index] = gear
	changed.emit()
	return true


## Puts equipped gear back in the bag (free), unless it is locked.
func unequip(gear: CardInstance) -> bool:
	var hero := holder_of(gear)
	if hero == null or gear.locked:
		return false
	hero.items.erase(gear)
	changed.emit()
	return true


## A fight starts: the gear of board heroes and you is stuck until it is freed.
func lock_gear() -> void:
	var holders: Array = board.values()
	if you != null:
		holders.append(you)
	for holder: CardInstance in holders:
		for item in holder.items:
			item.locked = true
	changed.emit()


## Frees all gear (campfire "free_gems" and every new world).
func unlock_gear() -> void:
	for holder in _holders():
		for item in holder.items:
			item.locked = false
	changed.emit()


func has_locked_gear() -> bool:
	return _holders().any(func(h: CardInstance) -> bool: return h.items.any(func(i: CardInstance) -> bool: return i.locked))


## False for a class whose Player has no item slots at all.
func you_wears_items() -> bool:
	return player_class == null or player_class.you_wears_items


## Slots of `you`: more per act (up to the maximum) plus relic slots, none for a class that
## doesn't wear items. Overflow goes to the bag.
func _update_you_slots() -> void:
	if you == null:
		return
	var count := mini(rules.you_slots + act - 1, rules.you_max_slots)
	for relic in bonuses():
		for effect in relic.effects:
			if effect != null and effect.has_method(&"you_slots"):
				count += int(effect.call(&"you_slots"))
	you.slots = maxi(count, 0) if you_wears_items() else 0
	while you.items.size() > you.slots:
		var dropped: CardInstance = you.items.pop_back()
		dropped.locked = false


## The hero as it would enter a fight now, with level, gear, perks, relics and wounds applied.
## A hero on the board fights next to the others; a bench hero or companion is shown alone.
## For `you` it is the commander, next to the heroes on the board.
func preview_unit(hero: CardInstance) -> BattleUnit:
	if hero.is_you:
		return _preview_sim(_board_entries(), total_floor()).commander
	if is_on_board(hero):
		for unit in _preview_sim(_board_entries(), 1).units:
			if unit.card == hero:
				return unit
	# On the bench, or fused away by Forced Fusion.
	var cell := hero_cell(hero)
	if not is_on_board(hero):
		# Any row outside the preferred zone, so there is no zone bonus.
		cell = Vector2i(0, BattleSim.BOARD_HEIGHT - 1 if hero.data.unit.preferred_zone == UnitData.Zone.FRONT else BattleSim.PLAYER_FIRST_ROW)
	return _preview_sim([{"card": hero, "cell": cell}], 1).units[0]


func _board_entries() -> Array:
	var entries: Array = []
	for cell: Vector2i in board:
		entries.append({"card": board[cell], "cell": cell})
	return entries


func _preview_sim(entries: Array, floor_no: int) -> BattleSim:
	return BattleSim.new(rules, PlayerHp.to_points(hp), PlayerHp.to_points(max_hp), entries, EncounterData.new(), floor_no, bonuses(), 1, act, you, relic_stacks)


## Adds a card. A hero with the same name levels up, a spell you already have upgrades all its
## copies instead of adding one more, and an item you own is not taken again.
## Returns a short text for the UI.
func acquire(data: CardData) -> String:
	if MergedHalves.is_gone(deck, data):
		return "%s is part of a merged hero." % data.display_name
	if ItemRules.owned(deck, data):
		return "You have %s already." % data.display_name
	if _roster_refuses(data):
		return "You have %d totems, the most you can own." % rules.max_totems if data.is_totem() \
				else "Your roster is full (%d heroes)." % roster_limit()
	# Cards you own or brought in your deck are no find (the Mage starts with a locked one).
	var is_find := find_instance(data) == null and not reserve.has(data) and is_locked_find(data)
	var text := upgrade_spell(data) if data.is_castable() and find_instance(data) != null else _add_or_merge(data)
	if is_find:
		_record_find(data)
	if data.kind == CardData.Kind.HERO:
		_acquired_heroes[data.id] = int(_acquired_heroes.get(data.id, 0)) + 1
	reserve.erase(data)
	changed.emit()
	return text


## Not unlocked in the save: taking it only counts once you survive this world. A merged spell is
## never one; its halves were recorded when they were taken.
func is_locked_find(card: CardData) -> bool:
	return not card.is_merged_spell() and not SaveManager.is_card_unlocked(card)


## After the world's last boss (its own reward) a find is unlocked at once.
func _record_find(data: CardData) -> void:
	if pending_next_act:
		if SaveManager.unlock_card(data):
			world_unlocks.append(data)
	elif not found_cards.has(data):
		found_cards.append(data)


## Every copy of a card you own.
func copies_of(data: CardData) -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data == data)


## Spells and player cards that can still level up, one per card.
func upgradable_spells() -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	for card in deck:
		if card.data.is_castable() and card.level < rules.max_level and find_instance(card.data) == card:
			list.append(card)
	return list


func has_card_raise() -> bool:
	return CardRaise.pending(self)


## What the world boss reward can raise: spells and heroes below their highest level.
func raisable() -> Array[CardInstance]:
	return CardRaise.raisable(self)


func raise_card(card: CardInstance) -> String:
	return CardRaise.take(self, card)


## Pays rules.card_raise_skip_gold instead of the level.
func skip_card_raise() -> void:
	CardRaise.skip(self)


## Shop price of the next level of a spell: that of its lowest copy.
func upgrade_price(data: CardData) -> int:
	var level: int = copies_of(data).map(func(c: CardInstance) -> int: return c.level).min()
	return rules.upgrade_spell_prices[clampi(level, 1, rules.upgrade_spell_prices.size()) - 1]


## 0 when there is nothing to upgrade.
func cheapest_upgrade() -> int:
	var prices := upgradable_spells().map(func(c: CardInstance) -> int: return upgrade_price(c.data))
	return 0 if prices.is_empty() else prices.min()


## Levels up every copy of a spell and lets the player pick a perk.
## Copies of a merged spell can differ in level; those at the maximum are left alone.
func upgrade_spell(data: CardData) -> String:
	var copies := copies_of(data).filter(func(c: CardInstance) -> bool: return c.level < rules.max_level)
	if copies.is_empty():
		return "%s is already max level." % data.display_name
	for card in copies:
		card.level += 1
	_queue_level_up(copies[0], copies)
	changed.emit()
	return "%s reached level %d%s" % [data.display_name, copies.map(func(c: CardInstance) -> int: return c.level).min(), " (all %d copies)!" % copies.size() if copies.size() > 1 else "!"]


func _add_or_merge(data: CardData, origin: CardInstance.Origin = CardInstance.Origin.NONE) -> String:
	if data.kind == CardData.Kind.HERO and origin == CardInstance.Origin.NONE:
		origin = offered_origin(data)
	if data.merges():
		var existing := _matching_hero(data, origin)
		if existing != null:
			return level_hero(existing)
	var card := CardInstance.new(data)
	card.origin = origin
	deck.append(card)
	if data.kind == CardData.Kind.HERO and not _can_stand(card):
		card.offstage = true
		if companions().size() >= companion_limit():
			return "%s waits for a free place." % data.display_name
		_companions.append(card)
		return "%s comes along." % data.display_name
	if card.uses_kit():
		_queue_level_up(card)
	match data.kind:
		CardData.Kind.HERO:
			return "%s joins your bench." % data.display_name
		CardData.Kind.ITEM, CardData.Kind.SKILL:
			return "%s is in your bag." % data.display_name
	return "%s added to your deck." % data.display_name


## One level for an owned hero, with its level-up choices. Returns a short text for the UI.
func level_hero(card: CardInstance) -> String:
	if card.level >= max_level_of(card.data):
		return "%s is already max level." % card.data.display_name
	card.level += 1
	if card.uses_kit():
		card.part_level = card.level
	_queue_level_up(card)
	return "%s reached level %d!" % [card.data.display_name, card.level]


# ---------------------------------------------------------------- origins and merging

## Nature or Mech: fixed per hero. Heroes without a type roll it, the same until you acquire them.
## Totems have none.
func offered_origin(data: CardData) -> CardInstance.Origin:
	if data.kind != CardData.Kind.HERO or data.is_totem():
		return CardInstance.Origin.NONE
	match data.unit.hero_type:
		UnitData.HeroType.NATURE:
			return CardInstance.Origin.NATURE
		UnitData.HeroType.MECH:
			return CardInstance.Origin.MECH
	var roll := RandomNumberGenerator.new()
	roll.seed = hash("%d:%s:%d" % [seed_value, data.id, int(_acquired_heroes.get(data.id, 0))])
	return CardInstance.Origin.NATURE if roll.randi_range(0, 1) == 0 else CardInstance.Origin.MECH


## The hero a copy of this origin levels up: the same origin first, then a hybrid with this
## hero as main. Prefers one below the maximum level. Null if the copy is a new hero.
func _matching_hero(data: CardData, origin: CardInstance.Origin) -> CardInstance:
	var same: Array[CardInstance] = []
	var hybrids: Array[CardInstance] = []
	for card in deck:
		if card.uses_kit() and (card.data == data or card.part == data):
			return card
		if card.data != data:
			continue
		if card.origin == origin or card.origin == CardInstance.Origin.NONE:
			same.append(card)
		elif card.origin == CardInstance.Origin.HYBRID:
			hybrids.append(card)
	var found := same + hybrids
	for card in found:
		if card.level < rules.max_level:
			return card
	return found[0] if not found.is_empty() else null


## Two different hero instances, one Nature and one Mech, while a merge is left.
func can_merge_heroes(keep: CardInstance, other: CardInstance) -> bool:
	return merges_left > 0 and are_mergeable_heroes(keep, other)


## Like can_merge_heroes(), whether or not a merge is left.
func are_mergeable_heroes(keep: CardInstance, other: CardInstance) -> bool:
	if keep == other or keep.is_you or other.is_you:
		return false
	for hero: CardInstance in [keep, other]:
		if hero.data.kind != CardData.Kind.HERO or hero.data.is_totem() or hero.offstage:
			return false
	var origins := [keep.origin, other.origin]
	return origins.has(CardInstance.Origin.NATURE) and origins.has(CardInstance.Origin.MECH)


## `keep` becomes the hybrid and keeps its gear and wound; `other` leaves the run.
## A kept hero from the bench takes over the other's place on the board.
## It gets every skill of `other` except `dropped` (HeroSkill indexes of the new level), and the
## Detonate `detonate` (-1 = the one it has or the default).
func merge_heroes(keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> String:
	if not can_merge_heroes(keep, other):
		return "These heroes can't be merged."
	var highest := maxi(keep.level, other.level)
	merges_left -= 1
	_blend(keep, other, dropped, detonate)
	# The merge chose the Detonate already.
	pending_level_ups = pending_level_ups.filter(func(e: Dictionary) -> bool:
		return not e.has("detonates") or (e["card"] != keep and e["card"] != other))
	_move_level_ups(other, keep)
	if keep.uses_kit():
		_refresh_kit_choices(keep)
		_queue_skill_drops(keep)
	# A fusion skill replaces the perk pick of the merge.
	if keep.level > highest and CardDB.fusion_of(keep.data.unit) == null:
		_queue_level_up(keep)
	var spot := hero_cell(other) if is_on_board(other) and not is_on_board(keep) else Vector2i(-1, -1)
	remove_card(other) # Its gear goes back to the bag, unlocked.
	if spot != Vector2i(-1, -1):
		place_hero(keep, spot)
	return "%s and %s merged into a %s hero!" % [keep.data.display_name, other.data.display_name, keep.origin_name()]


## Two different skills in the bag, neither fused yet.
func can_fuse_skills(a: CardInstance, b: CardInstance) -> bool:
	if not BattleSim.hero_pairs or a == b or a.is_you or b.is_you:
		return false
	for skill: CardInstance in [a, b]:
		if skill.data.kind != CardData.Kind.SKILL or skill.part != null or not deck.has(skill) or holder_of(skill) != null:
			return false
	return not (ItemRules.is_legendary(a) and ItemRules.is_legendary(b)) # One hero holds one Legendary.


## `a` does the work of both skills in one slot; `b` leaves the run.
func fuse_skills(a: CardInstance, b: CardInstance) -> String:
	if not can_fuse_skills(a, b):
		return "These skills can't be fused."
	var highest := maxi(a.level, b.level)
	_blend(a, b)
	_move_level_ups(b, a)
	if a.level > highest:
		_queue_level_up(a)
	remove_card(b)
	return "%s and %s fused into %s!" % [a.data.display_name, b.data.display_name, a.get_display_name()]


## A throwaway copy showing the result of a merge or fusion, or null. Changes nothing.
func merge_preview(keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> CardInstance:
	if not can_merge_heroes(keep, other) and not can_fuse_skills(keep, other):
		return null
	var copy := CardInstance.new(keep.data, keep.level)
	copy.origin = keep.origin
	copy.items = keep.items.duplicate()
	copy.perks = keep.perks.duplicate()
	copy.wound = keep.wound
	copy.scars = keep.scars
	copy.skill_picks = keep.skill_picks.duplicate()
	copy.bond = keep.bond
	copy.bond_unit = keep.bond_unit
	_blend(copy, other, dropped, detonate)
	return copy


func _blend(keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> void:
	if keep.uses_kit() and other.uses_kit():
		_blend_kits(keep, other)
		return
	keep.part = other.data
	keep.part_level = other.level
	keep.perks.append_array(other.perks)
	# One above the highest of the two, so the result is always at least level 2.
	keep.level = mini(maxi(keep.level, other.level) + 1, rules.max_level)
	if keep.data.kind == CardData.Kind.HERO:
		keep.origin = CardInstance.Origin.HYBRID
		keep.scars = maxi(keep.scars, other.scars)
		# The love of the other half comes along.
		if other.bond >= BondData.LOVE:
			keep.bond_unit = other.bond_unit if other.bond_unit != &"" else other.data.unit.id
		keep.bond = maxi(keep.bond, other.bond)
		for index in dropped:
			if keep.active_skills(true).has(index):
				keep.pick_skill(index, true)
		keep.pick_detonate(detonate) # Ignores -1.
	else:
		keep.part_level = keep.level # Both halves of a fused skill get the new level.


## One hero of two: the highest level, the CARDs and PASSIVEs of both, and the SKILLs of both until
## merge_heroes() asks which two stay.
func _blend_kits(keep: CardInstance, other: CardInstance) -> void:
	keep.part = other.data
	keep.level = maxi(keep.level, other.level)
	keep.part_level = keep.level
	for perk in other.perks:
		if not keep.perks.has(perk):
			keep.perks.append(perk)
	keep.origin = CardInstance.Origin.HYBRID
	keep.scars = maxi(keep.scars, other.scars)
	if other.bond >= BondData.LOVE:
		keep.bond_unit = other.bond_unit if other.bond_unit != &"" else other.data.unit.id
	keep.bond = maxi(keep.bond, other.bond)
	_make_skill_room(keep)


## Asks one SKILL to drop at a time until two are left.
func _queue_skill_drops(hero: CardInstance) -> void:
	var skills: Array[PerkData] = []
	skills.assign(hero.perks.filter(func(p: PerkData) -> bool: return p.skill != &""))
	if skills.size() > HeroMoveData.MAX_SKILLS:
		pending_level_ups.push_front({"card": hero, "options": skills, "drop": true})


## Two spells of the deck, neither merged yet, while a merge is left. The class's own
## cards (CardInstance.own_card) never merge.
func can_merge_spells(a: CardInstance, b: CardInstance) -> bool:
	return merges_left > 0 and has_spell_merge_room() and are_mergeable_spells(a, b)


## Merged spells you can have: rules.start_spell_merges, one more per beaten world boss.
func spell_merge_limit() -> int:
	return mini(rules.start_spell_merges + worlds_beaten(), rules.max_spell_merges)


func merged_spells() -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data.is_merged_spell())


func has_spell_merge_room() -> bool:
	return merged_spells().size() < spell_merge_limit()


## Like can_merge_spells(), whether or not a merge is left.
func are_mergeable_spells(a: CardInstance, b: CardInstance) -> bool:
	if player_class == null or not player_class.merges_spells or a == b:
		return false
	for card: CardInstance in [a, b]:
		if card == null or card.data == null or not card.data.is_castable() or card.data.is_merged_spell() \
				or card.own_card or not deck.has(card):
			return false
	return true


## `a` becomes the merged spell, one level above the highest; `b` leaves the run.
## `perk_pick`: which of spell_merge_perks() it gets.
## `detonate`: it becomes a Detonate, if it deals damage.
func merge_spells(a: CardInstance, b: CardInstance, perk_pick := 0, detonate := false) -> String:
	if are_mergeable_spells(a, b) and not has_spell_merge_room():
		return NO_SPELL_ROOM
	if not can_merge_spells(a, b):
		return "These spells can't be merged."
	var names := [a.data.display_name, b.data.display_name]
	var perk := _merge_perk(a, b, perk_pick)
	merges_left -= 1
	_blend_spells(a, a, b, perk, detonate)
	_move_level_ups(b, a)
	remove_card(b)
	return "%s and %s merged into one spell!" % names


## A throwaway copy showing the result of merge_spells(), or null. Changes nothing.
func spell_merge_preview(a: CardInstance, b: CardInstance, perk_pick := 0, detonate := false) -> CardInstance:
	if not can_merge_spells(a, b):
		return null
	var copy := CardInstance.new()
	_blend_spells(copy, a, b, _merge_perk(a, b, perk_pick), detonate)
	return copy


## The perks to choose from when these spells merge. The same pair keeps the same ones, whichever
## leads and however often you look, and looking doesn't touch the run's dice.
func spell_merge_perks(a: CardInstance, b: CardInstance) -> Array[PerkData]:
	if not can_merge_spells(a, b):
		return []
	var merged := CardInstance.new()
	_blend_spells(merged, a, b)
	var ids := ["%s%d" % [a.data.id, a.level], "%s%d" % [b.data.id, b.level]]
	ids.sort()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([rng.seed, ids])
	return _perk_options(merged, dice)


func _merge_perk(a: CardInstance, b: CardInstance, index: int) -> PerkData:
	var options := spell_merge_perks(a, b)
	return null if options.is_empty() else options[clampi(index, 0, options.size() - 1)]


## Makes `into` the merged spell of `a` (which may be the same card) and `b`.
func _blend_spells(into: CardInstance, a: CardInstance, b: CardInstance, extra: PerkData = null, detonate := false) -> void:
	var perks := a.perks.duplicate()
	for perk in b.perks:
		if perk.stackable or not perks.has(perk):
			perks.append(perk)
	if extra != null:
		perks.append(extra)
	into.level = mini(maxi(a.level, b.level) + 1, rules.max_level)
	into.data = CardData.merge_of(a.data, b.data, detonate)
	into.perks = perks


## Perks still to be picked for a merged-away card go to the card that stays.
func _move_level_ups(from: CardInstance, to: CardInstance) -> void:
	for entry in pending_level_ups:
		if entry["card"] == from:
			entry["card"] = to
		var copies: Array = entry.get("copies", [])
		if copies.has(from):
			copies.erase(from)
			if not copies.has(to):
				copies.append(to)


# ---------------------------------------------------------------- level-up perks

const PERK_CHOICES := 3


## `copies`: for spells, every card that gets the perk. Totems level without one.
func _queue_level_up(card: CardInstance, copies: Array[CardInstance] = []) -> void:
	if card.data.is_totem():
		return
	if card.uses_kit():
		var choices := _kit_options(card)
		if not choices.is_empty():
			pending_level_ups.append({"card": card, "options": choices})
		return
	if card.data.kind == CardData.Kind.HERO and card.has_detonate() and not card.skill_picks.has(CardInstance.DETONATE_KEY) \
			and not pending_level_ups.any(func(e: Dictionary) -> bool: return e["card"] == card and e.has("detonates")):
		pending_level_ups.append({"card": card, "detonates": HeroSkill.DETONATES.duplicate()})
	var options := _perk_options(card, rng)
	if not options.is_empty():
		var entry := {"card": card, "options": options}
		if not copies.is_empty():
			entry["copies"] = copies
		pending_level_ups.append(entry)


## The SKILLs of its class and the PASSIVEs a hero does not have yet.
func _kit_pool(hero: CardInstance) -> Array[PerkData]:
	var classes: Array = [hero.data.unit.unit_class]
	if hero.part != null and hero.part.unit != null:
		classes.append(hero.part.unit.unit_class)
	var pool: Array[PerkData] = []
	for perk in CardDB.kit_perks():
		var move := HeroMoveData.by_id(perk.skill) if perk.skill != &"" else null
		if not hero.perks.has(perk) and (move == null or classes.has(move.unit_class)):
			pool.append(perk)
	return pool


## What a hero can choose from: at least one SKILL and one PASSIVE while there are any left.
func _kit_options(hero: CardInstance, keep: Array[PerkData] = []) -> Array[PerkData]:
	var pool := _kit_pool(hero).filter(func(p: PerkData) -> bool: return not keep.has(p))
	var options := keep.duplicate()
	for skill: bool in [true, false]:
		var kind := pool.filter(func(p: PerkData) -> bool: return (p.skill != &"") == skill)
		if options.any(func(p: PerkData) -> bool: return (p.skill != &"") == skill) or kind.is_empty() or options.size() >= PERK_CHOICES:
			continue
		options.append(kind[rng.randi_range(0, kind.size() - 1)])
		pool.erase(options[-1])
	while options.size() < PERK_CHOICES and not pool.is_empty():
		options.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return options


## A hero takes a SKILL or PASSIVE. A third SKILL first asks which one it replaces. Its other waiting
## choices get something else for what it has now.
func _take_kit_perk(hero: CardInstance, perk: PerkData) -> void:
	var skills := hero.perks.filter(func(p: PerkData) -> bool: return p.skill != &"")
	if perk.skill != &"" and skills.size() >= HeroMoveData.MAX_SKILLS:
		var current: Array[PerkData] = []
		current.assign(skills)
		pending_level_ups.push_front({"card": hero, "options": current, "replace_with": perk})
		return
	hero.perks.append(perk)
	if perk.skill != &"":
		_make_skill_room(hero)
	_refresh_kit_choices(hero)


func _refresh_kit_choices(hero: CardInstance) -> void:
	for entry in pending_level_ups:
		if entry["card"] == hero and not entry.has("replace_with") and not entry.has("drop"):
			var still: Array[PerkData] = []
			still.assign(entry["options"].filter(func(p: PerkData) -> bool: return not hero.perks.has(p)))
			entry["options"] = _kit_options(hero, still)


## Up to PERK_CHOICES perks this card can still use.
func _perk_options(card: CardInstance, dice: RandomNumberGenerator) -> Array[PerkData]:
	var pool := CardDB.perks_for(card.data.kind).filter(func(p: PerkData) -> bool:
		if p.spell_cost < 0 and card.get_cost() == 0:
			return false
		return p.stackable or not card.perks.has(p))
	var options: Array[PerkData] = []
	while options.size() < PERK_CHOICES and not pool.is_empty():
		options.append(pool.pop_at(dice.randi_range(0, pool.size() - 1)))
	return options


func has_pending_level_up() -> bool:
	return not pending_level_ups.is_empty()


## Pick option `index` for the oldest pending level-up: a perk, or the Detonate of a hero that
## reached level 3 ("detonates": HeroSkill indexes; returns null).
func choose_perk(index: int) -> PerkData:
	if pending_level_ups.is_empty():
		return null
	var entry: Dictionary = pending_level_ups.pop_front()
	if entry.has("detonates"):
		var skills: Array = entry["detonates"]
		(entry["card"] as CardInstance).pick_detonate(int(skills[clampi(index, 0, skills.size() - 1)]))
		changed.emit()
		return null
	var options: Array[PerkData] = entry["options"]
	var perk := options[clampi(index, 0, options.size() - 1)]
	var leveled: CardInstance = entry["card"]
	if entry.has("drop"):
		leveled.perks.erase(perk)
		_queue_skill_drops(leveled)
		changed.emit()
		return null
	if entry.has("replace_with"):
		leveled.perks[leveled.perks.find(perk)] = entry["replace_with"]
		_refresh_kit_choices(leveled)
		changed.emit()
		return entry["replace_with"]
	if leveled.uses_kit():
		_take_kit_perk(leveled, perk)
		changed.emit()
		return perk
	var copies: Array[CardInstance] = [leveled]
	if entry.has("copies"):
		copies = entry["copies"]
	elif leveled.data.is_castable():
		copies = copies_of(leveled.data)
	for card in copies:
		card.perks.append(perk)
	changed.emit()
	return perk


## Every card instance in the run (deck plus items attached to heroes), once.
func all_instances() -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	for card in deck:
		if not list.has(card):
			list.append(card)
		for item in card.items:
			if not list.has(item):
				list.append(item)
	return list


func perk_bonus(field: StringName) -> int:
	var total := 0
	for card in all_instances():
		total += card.perk_bonus(field)
	return total


## The card a new copy would level up, or null. Heroes: by the offered origin. Otherwise
## the lowest copy you own, or a fused skill holding it.
func find_instance(data: CardData) -> CardInstance:
	if data.kind == CardData.Kind.HERO:
		return _matching_hero(data, offered_origin(data))
	var found: CardInstance = null
	for card in deck:
		if card.data == data and (found == null or card.level < found.level):
			found = card
	if found != null:
		return found
	for card in deck:
		if card.part == data and data.kind == CardData.Kind.SKILL:
			return card
	return null


## Level you would get by taking this card now (1 = new card).
func level_after_acquire(data: CardData) -> int:
	var existing := find_instance(data) if data.merges() or data.is_castable() else null
	if existing == null:
		return 1
	return existing.level + 1


## The highest level: a hero of David stops at 3 (HeroMoveData.LEVELS), all else at rules.max_level.
func max_level_of(data: CardData) -> int:
	return HeroMoveData.LEVELS if has_kit(data) else rules.max_level


## Whether this card is a hero with its own CARDs and SKILLs for this class.
func has_kit(data: CardData) -> bool:
	return places_heroes() and _is_hero(data) and HeroMoveData.has_kit(data.unit)


## New, or one of yours can still gain a level: a hero at its highest level is never taken again.
func _can_grow(data: CardData) -> bool:
	if MergedHalves.is_gone(deck, data) or ItemRules.owned(deck, data):
		return false
	return level_after_acquire(data) <= max_level_of(data)


func can_acquire(data: CardData) -> bool:
	return _can_grow(data) and not _roster_refuses(data) and not _is_fallen(data)


# ---------------------------------------------------------------- fallen heroes

## A fallen hero, or the half merged into it, is offered nowhere else: it can't come back twice.
func _is_fallen(data: CardData) -> bool:
	return fallen.any(func(hero: CardInstance) -> bool: return hero.data == data or hero.part == data)


func buy_back_price(hero: CardInstance) -> int:
	return hero.data.get_shop_price() + rules.buy_back_level_price * (hero.level - 1)


## Room in the roster for this fallen hero.
func can_buy_back(hero: CardInstance) -> bool:
	return places_heroes() and fallen.has(hero) and heroes().size() < roster_limit()


## Pays for a fallen hero, who returns to the bench as it was. "" if that can't be done.
func buy_back(hero: CardInstance) -> String:
	if not can_buy_back(hero) or gold < buy_back_price(hero):
		return ""
	fallen.erase(hero)
	# One love per run: not if you found another since.
	if rules.hearts_enabled and beloved() != null:
		hero.bond = mini(hero.bond, BondData.CLOSE)
	deck.append(hero)
	spend_gold(buy_back_price(hero)) # Emits `changed`.
	return "%s joins your bench." % hero.data.display_name


## The fallen heroes a shop shows, highest level first.
func _shop_fallen() -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	if places_heroes():
		list.assign(fallen)
		list.sort_custom(func(a: CardInstance, b: CardInstance) -> bool:
			return a.level > b.level or (a.level == b.level and a.uid < b.uid))
	return list.slice(0, SHOP_FALLEN)


# ---------------------------------------------------------------- curses

func curse_cards_in_deck() -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	list.assign(deck.filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.CURSE))
	return list


func cleanse_affliction(affliction: RelicData) -> void:
	afflictions.erase(affliction)
	_update_you_slots()
	changed.emit()


## Campfire purify: removes every affliction and every curse card.
func purify() -> int:
	var count := afflictions.size()
	afflictions.clear()
	_update_you_slots()
	for card in curse_cards_in_deck():
		deck.erase(card)
		count += 1
	changed.emit()
	return count


func has_curses() -> bool:
	return not afflictions.is_empty() or not curse_cards_in_deck().is_empty()


func remove_card(card: CardInstance) -> void:
	if is_on_board(card):
		board.erase(hero_cell(card))
	for item in card.items:
		item.locked = false
	card.items.clear()
	for holder in _holders():
		holder.items.erase(card)
	card.locked = false
	_companions.erase(card)
	deck.erase(card)
	changed.emit()


## Cards that you can get now, locked ones included. Heroes waiting in the reserve only come from their picks.
func _offer_pool() -> Array[CardData]:
	return CardDB.reward_pool().filter(func(c: CardData) -> bool:
		return _suits(c) and can_acquire(c) and not (_is_hero(c) and reserve.has(c)))


## A card for your class and this world. A class without heroes on the board has no use for
## spells that only make them hit harder.
func _suits(data: CardData) -> bool:
	return data.fits_class(_class_id()) and data.min_act <= rules.content_world(act, floor_number()) \
			and (places_heroes() or (not data.only_buffs_hero_attacks() and data.gear_rule == &""))


## Random cards. Heroes, combat cards (spells and player cards) and gear each get a
## fixed share of the offers, so a big group does not drown the others. Heroes and combat
## cards are often ones you already have, so levelling up stays possible. For a class that
## places no heroes a hero offer is a totem with chance rules.totem_offer_share.
## Without `with_heroes` only totems of that share are left; without `with_gear` no items or skills.
func random_cards(count: int, with_heroes := true, with_gear := true) -> Array[CardData]:
	var pool := _offer_pool()
	if not with_heroes:
		pool = pool.filter(func(c: CardData) -> bool: return not _is_hero(c))
	if not with_gear:
		pool = pool.filter(func(c: CardData) -> bool: return not c.is_gear())
	var known := func(c: CardData) -> bool: return deck.any(func(own: CardInstance) -> bool: return own.data == c)
	var known_spell := func(c: CardData) -> bool: return find_instance(c) != null
	var picked: Array[CardData] = []
	while picked.size() < count and not pool.is_empty():
		var hero := rng.randf() < rules.hero_offer_share \
				and pool.any(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)
		var group := pool.filter(func(c: CardData) -> bool: return (c.kind == CardData.Kind.HERO) == hero)
		if hero and not places_heroes():
			var totem := rng.randf() < rules.totem_offer_share
			var kind := group.filter(func(c: CardData) -> bool: return c.is_totem() == totem)
			group = group if kind.is_empty() else kind
		var merged: CardData = MergedHalves.roll(deck, group, rng) if hero else null
		if merged != null:
			group = [merged]
		elif hero:
			group.assign(MergedHalves.others(deck, group))
			if rng.randf() < rules.known_hero_share and group.any(known):
				group = group.filter(known)
		var combat := false
		if not hero:
			combat = rng.randf() < rules.spell_offer_share
			var part := group.filter(func(c: CardData) -> bool: return c.is_castable() == combat)
			if part.is_empty():
				combat = not combat
			else:
				group = part
		if group.is_empty():
			group = pool
			combat = group[0].is_castable() and group.all(func(c: CardData) -> bool: return c.is_castable())
		var card: CardData
		if not combat:
			card = group[rng.randi_range(0, group.size() - 1)]
		elif rng.randf() < rules.known_spell_share and group.any(known_spell):
			var owned := group.filter(known_spell)
			card = owned[rng.randi_range(0, owned.size() - 1)]
		else:
			card = _draw_by_rarity(group)
		pool.erase(card)
		picked.append(card)
	return picked


## The shop's fixed card sections: "fallen" (your dead heroes as CardInstance, buy_back(); they take
## places of "heroes" and stay after a reroll), "heroes", "gear" (items and skills, the first one of
## your own deck while the reserve has one) and "cards" (castable).
## Same pool and odds inside a kind as random_cards; a kind that runs out gives fewer.
## Cards in `shown` (the offers before a reroll) only come back to fill a section up.
## Relics are offered separately (random_relics, rules.shop_relics).
func shop_offers(shown: Array[CardData] = []) -> Dictionary:
	return _shop_offers(shown, {})


## `kept` (the same sections) holds locked offers: they come first and only the rest is drawn.
func _shop_offers(shown: Array[CardData], kept: Dictionary) -> Dictionary:
	var kept_heroes: Array[CardData] = []
	var kept_gear: Array[CardData] = []
	var kept_cards: Array[CardData] = []
	kept_heroes.assign(kept.get("heroes", []))
	kept_gear.assign(kept.get("gear", []))
	kept_cards.assign(kept.get("cards", []))
	var returning := _shop_fallen()
	var hero_places := maxi(rules.shop_heroes - returning.size(), 0)
	kept_heroes.assign(kept_heroes.slice(0, hero_places))
	var taken := kept_heroes + kept_gear + kept_cards
	var pool := _offer_pool().filter(func(c: CardData) -> bool: return not taken.has(c))
	var heroes_drawn := _hero_offers(pool.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO),
			hero_places - kept_heroes.size(), true, shown)
	var gear := kept_gear.duplicate()
	var own := reserve.filter(func(c: CardData) -> bool:
		return c.is_gear() and not c.shelved and _suits(c) and can_acquire(c) and not shown.has(c))
	if gear.size() < rules.shop_gear and not own.is_empty() and not gear.any(reserve.has):
		gear.append(own[rng.randi_range(0, own.size() - 1)])
	gear.append_array(_shop_section(pool.filter(func(c: CardData) -> bool: return c.is_gear() and not gear.has(c)),
			rules.shop_gear - gear.size(), Callable(), 0.0, false, shown))
	var cards_drawn := _build_cards(pool.filter(func(c: CardData) -> bool: return c.is_castable()), kept_cards, shown)
	return {
		"fallen": returning,
		"heroes": kept_heroes + heroes_drawn,
		"gear": gear,
		"cards": kept_cards + cards_drawn,
	}


## The new card offers beside the `kept` ones: at least half of the section fits your build
## while the pool allows, the rest is drawn from everything.
func _build_cards(group: Array, kept: Array[CardData], shown: Array[CardData]) -> Array[CardData]:
	var room := maxi(rules.shop_cards - kept.size(), 0)
	var need := clampi(ceili(rules.shop_cards / 2.0) - kept.filter(fits_build).size(), 0, room)
	var picked := _shop_section(group.filter(fits_build), need, _is_known_spell, rules.known_spell_share, true, shown)
	var rest := group.filter(func(c: CardData) -> bool: return not picked.has(c))
	var fitting := not picked.is_empty()
	picked.append_array(_shop_section(rest, room - picked.size(), _is_known_spell, rules.known_spell_share, true, shown))
	if fitting:
		_shuffle(picked) # The place must not give away which one was meant for you.
	return picked


## The relics for sale: `kept` (locked) first, then new ones, at least half of the section fitting
## your build while the pool allows. Also for a reroll: `shown` only come back if there are too
## few others. `left_out` are given away for free already.
func shop_relics(shown: Array[RelicData] = [], kept: Array[RelicData] = [], left_out: Array = []) -> Array[RelicData]:
	var room := maxi(rules.shop_relics - kept.size(), 0)
	var pool := _relic_pool().filter(func(r: RelicData) -> bool: return not kept.has(r) and not left_out.has(r))
	var need := clampi(ceili(rules.shop_relics / 2.0) - kept.filter(fits_build).size(), 0, room)
	# A relic that was just shown does not come back to make the build fit.
	var picked := _draw_fresh_relics(pool.filter(func(r: RelicData) -> bool: return fits_build(r) and not shown.has(r)), need, shown)
	var fitting := not picked.is_empty()
	var rest := pool.filter(func(r: RelicData) -> bool: return not picked.has(r))
	picked.append_array(_draw_fresh_relics(rest, room - picked.size(), shown))
	if fitting:
		_shuffle(picked)
	var offers: Array[RelicData] = []
	offers.assign(kept + picked)
	return offers


func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = list[i]
		list[i] = list[j]
		list[j] = tmp


# ---------------------------------------------------------------- build

## The elements you lean on, at most 2, strongest first: heroes count 3, combat cards in the deck 1,
## relics with an element 4.
func build_elements() -> Array[CardData.Element]:
	var score := {} ## element -> points
	var count := func(element: CardData.Element, points: int) -> void:
		if element != CardData.Element.NEUTRAL:
			score[element] = int(score.get(element, 0)) + points
	for card in deck:
		if card.data.kind == CardData.Kind.HERO and not card.data.is_totem():
			count.call(card.defense_element(), 3) # A merged hero is neutral: it counts for none.
		elif card.data.is_combat_card():
			count.call(card.data.element, 1)
	for relic in relics:
		count.call(relic.element, 4)
	var order: Array = score.keys()
	order.sort_custom(func(a: int, b: int) -> bool: return score[a] > score[b] or (score[a] == score[b] and a < b))
	var result: Array[CardData.Element] = []
	result.assign(order.slice(0, 2))
	return result


## A CardData or RelicData that goes with what you have. A relic without element fits when it is
## made for a hero you own.
func fits_build(thing: Resource) -> bool:
	if thing is CardData:
		return build_elements().has((thing as CardData).element)
	var relic := thing as RelicData
	if relic == null:
		return false
	if relic.element != CardData.Element.NEUTRAL:
		return build_elements().has(relic.element)
	if not places_heroes():
		return false
	for effect in relic.effects:
		var class_stat := effect as ClassStatRelicEffect
		if class_stat != null and not class_stat.all_classes \
				and heroes().any(func(hero: CardInstance) -> bool: return hero.data.unit.unit_class == class_stat.unit_class):
			return true
		var rule := effect as RuleRelicEffect
		if rule == null:
			continue
		for who in rule.needs.split("|", false):
			if not who.begins_with("cards:") and heroes().any(func(hero: CardInstance) -> bool: return RelicRules.fits(hero, who)):
				return true
	return false


func relic_price(relic: RelicData) -> int:
	return int(rules.relic_prices.get(relic.rarity, rules.relic_prices[CardData.Rarity.COMMON]))


## A shop always has a copy of one of your heroes, while that still does something.
func _with_known_hero(offers: Array[CardData], group: Array) -> Array[CardData]:
	var known := group.filter(_is_known_hero)
	if not offers.is_empty() and not known.is_empty() and not offers.any(_is_known_hero):
		for i in offers.size(): # The merged hero keeps the place it drew.
			if not MergedHalves.is_merged(deck, offers[i]):
				offers[i] = known[rng.randi_range(0, known.size() - 1)]
				break
	return offers


## Hero offers. For a class that places none each is a totem with chance rules.totem_offer_share;
## with `both` there is at least one of either kind.
func _hero_offers(group: Array, count: int, both: bool, shown: Array[CardData] = []) -> Array[CardData]:
	if places_heroes():
		return _with_known_hero(_shop_section(group, count, _is_known_hero, rules.known_hero_share, false, shown), group)
	var kinds: Array[Array] = [group.filter(func(c: CardData) -> bool: return not c.is_totem()),
			group.filter(func(c: CardData) -> bool: return c.is_totem())]
	var wanted: Array[int] = [0, 0]
	for i in count:
		wanted[int(rng.randf() < rules.totem_offer_share)] += 1
	for kind in 2:
		if both and count >= 2 and wanted[kind] == 0:
			wanted[kind] = 1
			wanted[1 - kind] -= 1
	# A kind that runs out leaves its places to the other.
	for kind in 2:
		var missing := maxi(wanted[kind] - kinds[kind].size(), 0)
		wanted[kind] -= missing
		wanted[1 - kind] += missing
	var picked: Array[CardData] = []
	for kind in 2:
		picked.append_array(_shop_section(kinds[kind], wanted[kind], _is_known_hero, rules.known_hero_share, false, shown))
	return picked


## One shop section: cards not in `shown` first, filled up from `shown` if that is too few.
func _shop_section(group: Array, count: int, known: Callable, share: float, by_rarity: bool,
		shown: Array[CardData]) -> Array[CardData]:
	var fresh := group.filter(func(c: CardData) -> bool: return not shown.has(c))
	var old := group.filter(func(c: CardData) -> bool: return shown.has(c))
	var picked := _draw_offers(fresh, count, known, share, by_rarity)
	picked.append_array(_draw_offers(old, count - picked.size(), known, share, by_rarity))
	return picked


func _is_known_hero(data: CardData) -> bool:
	return deck.any(func(own: CardInstance) -> bool: return own.data == data) and not MergedHalves.is_merged(deck, data)


func _is_known_spell(data: CardData) -> bool:
	return find_instance(data) != null


# ---------------------------------------------------------------- shop services

func reroll_price() -> int:
	return rules.reroll_price + rules.reroll_price_step * shop_rerolls


## Pays for new offers; the shop screen then draws them. False when short of gold.
func reroll_shop() -> bool:
	var price := reroll_price()
	if gold < price:
		return false
	shop_locked = false # New offers were asked for.
	shop_rerolls += 1 # Before paying, so `changed` already sees the new price.
	return spend_gold(price)


## The surprise packs this shop sells: rules.shop_packs different kinds, those of `kept` (locked)
## first. Fewer only when not enough kinds have enough cards.
func shop_packs(kept: Array = []) -> Array[StringName]:
	var kinds := PACK_KINDS.filter(func(kind: StringName) -> bool: return _pack_pool(kind).size() >= rules.pack_options)
	var packs: Array[StringName] = []
	for kind: StringName in kept:
		if packs.size() < rules.shop_packs and kinds.has(kind):
			packs.append(kind)
			kinds.erase(kind)
	while packs.size() < rules.shop_packs and not kinds.is_empty():
		packs.append(kinds.pop_at(rng.randi_range(0, kinds.size() - 1)))
	return packs


## The one service this shop offers, out of those of use now: &"remove", &"upgrade", &"heal" or &"".
func shop_service() -> StringName:
	var of_use: Array[StringName] = []
	if deck.size() > 1:
		of_use.append(&"remove")
	if not upgradable_spells().is_empty():
		of_use.append(&"upgrade")
	if needs_healing():
		of_use.append(&"heal")
	return &"" if of_use.is_empty() else of_use[rng.randi_range(0, of_use.size() - 1)]


## Pays for a pack and returns its cards; the player takes one with acquire() for free.
## Empty and nothing paid when short of gold or of cards. Charm and recipe packs:
## open_charm_pack(), open_recipe_pack().
func open_pack(kind: StringName) -> Array[CardData]:
	var cards: Array[CardData] = []
	if kind != &"charms" and kind != &"recipes" and _pay_pack(kind):
		cards.assign(_roll_pack(kind))
	return cards


## Pays for a charm pack and returns its charms; the player takes one with add_charm() for
## free. Empty and nothing paid when short of gold or of charms.
func open_charm_pack() -> Array[CharmData]:
	var found: Array[CharmData] = []
	if _pay_pack(&"charms"):
		found.assign(_roll_pack(&"charms"))
	return found


func _pay_pack(kind: StringName) -> bool:
	return _pack_pool(kind).size() >= rules.pack_options and spend_gold(rules.pack_price)


## The options of one pack of this kind, paid or free; empty when there is not enough for one.
func _roll_pack(kind: StringName) -> Array:
	var pool := _pack_pool(kind)
	if pool.size() < rules.pack_options:
		return []
	match kind:
		&"heroes":
			return _hero_offers(pool, rules.pack_options, false)
		&"cards":
			return _draw_offers(pool, rules.pack_options, _is_known_spell, rules.known_spell_share, true)
		&"charms":
			return random_charms(rules.pack_options)
		&"recipes":
			return random_recipes(rules.pack_options)
	return []


## The charms, or the acquirable cards of the reward pool, that a pack of this kind draws from.
func _pack_pool(kind: StringName) -> Array:
	# Deed cards are never in a pack, also once unlocked.
	var pool := _offer_pool().filter(func(c: CardData) -> bool: return not UnlockRules.is_deed(c, CardDB.unlock_goals))
	match kind:
		&"heroes":
			return pool.filter(func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO)
		&"cards":
			return pool.filter(func(c: CardData) -> bool: return c.is_castable())
		&"charms":
			return _charm_pool()
		&"recipes":
			return _recipe_pack_pool()
	return []


## Up to `count` different cards from `group` (which it empties): with chance `share` one that
## passes `known`, else any of them, by rarity tier if `by_rarity`.
func _draw_offers(group: Array, count: int, known: Callable, share: float, by_rarity: bool) -> Array[CardData]:
	var picked: Array[CardData] = []
	while picked.size() < count and not group.is_empty():
		var card := MergedHalves.roll(deck, group, rng)
		var rest := MergedHalves.others(deck, group)
		if card != null:
			pass
		elif known.is_valid() and rng.randf() < share and rest.any(known):
			var owned := rest.filter(known)
			card = owned[rng.randi_range(0, owned.size() - 1)]
		elif by_rarity:
			card = _draw_by_rarity(rest)
		else:
			card = rest[rng.randi_range(0, rest.size() - 1)]
		while group.has(card): # A deck may bring an item twice; it is offered once.
			group.erase(card)
		picked.append(card)
	return picked


## Order of the rarities from low to high; the enum has Legendary before Epic.
func _rarity_rank(rarity: CardData.Rarity) -> int:
	return [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE,
			CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY].find(rarity)


## Common and Uncommon are one rarity tier.
func _rarity_tier(rarity: CardData.Rarity) -> CardData.Rarity:
	return CardData.Rarity.COMMON if rarity == CardData.Rarity.UNCOMMON else rarity


## Draws one of the tiers present, by the given chance per tier.
func _draw_tier(tiers: Array, weights: Dictionary) -> int:
	var total := 0.0
	for tier: int in tiers:
		total += float(weights.get(tier, 0))
	var roll := rng.randf() * total
	for tier: int in tiers:
		roll -= float(weights.get(tier, 0))
		if roll < 0.0:
			return tier
	return tiers.back()


## A card from a non-empty list: its rarity tier first (by `weights`, card_rarity_weights when
## empty), then a card inside it.
func _draw_by_rarity(cards: Array, weights: Dictionary = {}) -> CardData:
	var tiers := {} ## tier rarity -> Array of CardData
	for card: CardData in cards:
		var tier := _rarity_tier(card.rarity)
		if not tiers.has(tier):
			tiers[tier] = []
		tiers[tier].append(card)
	var pool: Array = tiers[_draw_tier(tiers.keys(), rules.card_rarity_weights if weights.is_empty() else weights)]
	return pool[rng.randi_range(0, pool.size() - 1)]


## Rewards after a win, only deck cards (no items or skills: the shop sells those): up to two from
## your own deck (the reserve), one spell upgrade and the found
## cards (new to you, more and rarer with a better reward_grade(), locked ones included). The
## found places come last and are always kept free; what is left comes from every card.
## Never heroes: those come from the picks (the Mage can still find totems).
func reward_cards(count: int) -> Array[CardData]:
	var grade := reward_grade()
	var found_places := clampi(rules.rating_found_cards[grade], 0, count)
	var places := count - found_places
	var spells := upgradable_spells()
	var picked: Array[CardData] = []
	var own := reserve.duplicate()
	var own_places := mini(2, places - (0 if spells.is_empty() else 1))
	while picked.size() < own_places and not own.is_empty():
		var card: CardData = own.pop_at(rng.randi_range(0, own.size() - 1))
		if card.is_castable() and not picked.has(card) and not card.shelved and _suits(card) and can_acquire(card):
			picked.append(card)
	if not spells.is_empty() and picked.size() < places:
		picked.append(spells[rng.randi_range(0, spells.size() - 1)].data)
	_fill_reward(picked, places, count)
	picked.append_array(_found_offers(found_places, grade, picked))
	_fill_reward(picked, count, count)
	return picked


## Adds random cards until `picked` holds `size`.
func _fill_reward(picked: Array[CardData], size: int, count: int) -> void:
	if picked.size() >= size:
		return
	for card in random_cards(count * 2, false, false):
		if picked.size() < size and not picked.has(card):
			picked.append(card)


## Up to `count` cards you don't have yet, by the rarity weights of `grade`.
func _found_offers(count: int, grade: int, taken: Array[CardData]) -> Array[CardData]:
	var found: Array[CardData] = []
	if count <= 0:
		return found
	var fresh := func(c: CardData) -> bool:
		return c.is_castable() and find_instance(c) == null and not taken.has(c)
	var weights: Dictionary = rules.rating_rarity_weights[grade]
	var pool := _offer_pool().filter(fresh)
	while found.size() < count and not pool.is_empty():
		var card := _draw_by_rarity(pool, weights)
		pool.erase(card)
		found.append(card)
	return found


func is_elite_node() -> bool:
	return current_node >= 0 and map[current_node].type == MapNode.Type.ELITE


## Relics to offer: none you own, only ones your heroes can use (none if they stay off the
## board), drawn by rarity tier.
## Relics in `shown` (the offers before a reroll) only come back if there are too few others.
func random_relics(count: int, shown: Array[RelicData] = []) -> Array[RelicData]:
	return _draw_fresh_relics(_relic_pool(), count, shown)


## `count` relics of `from`; those in `shown` only when the others run out.
func _draw_fresh_relics(from: Array, count: int, shown: Array[RelicData]) -> Array[RelicData]:
	var fresh: Array[RelicData] = []
	var old: Array[RelicData] = []
	for relic: RelicData in from:
		if shown.has(relic):
			old.append(relic)
		else:
			fresh.append(relic)
	var picked := _draw_relics(fresh, count)
	picked.append_array(_draw_relics(old, count - picked.size()))
	return picked


## The relics to choose from after a boss (boss_chest, class C without one): Epics, one of them
## fitting your build when possible, in class S one Legendary. Other tiers only fill up.
func chest_relics() -> Array[RelicData]:
	var count := int(boss_chest.get("relic_options", rules.chest_relic_options[0]))
	var pool := _relic_pool()
	var is_epic := func(r: RelicData) -> bool: return r.rarity == CardData.Rarity.EPIC
	var is_legendary := func(r: RelicData) -> bool: return r.rarity == CardData.Rarity.LEGENDARY
	var picked: Array[RelicData] = []
	var left := func(r: RelicData) -> bool: return not picked.has(r)
	picked.append_array(_draw_fresh_relics(pool.filter(is_legendary), int(boss_chest.get("legendary_relics", 0)), []))
	picked.append_array(_draw_fresh_relics(pool.filter(is_epic).filter(fits_build), 1, []))
	picked.append_array(_draw_fresh_relics(pool.filter(is_epic).filter(left), count - picked.size(), []))
	picked.append_array(_draw_fresh_relics(
			pool.filter(func(r: RelicData) -> bool: return not is_legendary.call(r)).filter(left), count - picked.size(), []))
	picked.append_array(_draw_fresh_relics(pool.filter(left), count - picked.size(), []))
	_shuffle(picked)
	return picked


## Relics you don't own and can use.
func _relic_pool() -> Array[RelicData]:
	var owned_heroes: Array[CardInstance] = []
	if places_heroes():
		owned_heroes = heroes()
	var pool: Array[RelicData] = []
	for relic in CardDB.all_relics():
		if not relics.has(relic) and _relic_useful(relic, owned_heroes):
			pool.append(relic)
	return pool


func _draw_relics(from: Array[RelicData], count: int) -> Array[RelicData]:
	var tiers := {} ## tier rarity -> Array[RelicData]
	for relic in from:
		var tier := _rarity_tier(relic.rarity)
		if not tiers.has(tier):
			tiers[tier] = []
		tiers[tier].append(relic)
	var picked: Array[RelicData] = []
	while picked.size() < count and not tiers.is_empty():
		var chosen := _draw_tier(tiers.keys(), rules.relic_rarity_weights)
		var pool: Array = tiers[chosen]
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		if pool.is_empty():
			tiers.erase(chosen)
	return picked


## False if none of `owned_heroes` can use the relic.
func _relic_useful(relic: RelicData, owned_heroes: Array[CardInstance]) -> bool:
	if owned_heroes.is_empty() and relic.needs_heroes:
		return false
	if not you_wears_items() and relic.only_adds_you_slots():
		return false
	for effect in relic.effects:
		if effect is SwapCardRelicEffect and find_instance(effect.from) == null:
			return false
		var rule := effect as RuleRelicEffect
		if rule == null or rule.needs == "":
			continue
		var alternatives := rule.needs.split("|", false)
		if Array(alternatives).any(func(who: String) -> bool: return who.begins_with("cards:") and _has_cards_of(int(who.get_slice(":", 1)))):
			continue
		if not owned_heroes.any(func(hero: CardInstance) -> bool:
				return Array(alternatives).any(func(who: String) -> bool: return not who.begins_with("cards:") and RelicRules.fits(hero, who))):
			return false
	return true


## Enough cards of an element in the deck for a relic that is about them.
func _has_cards_of(element: int) -> bool:
	return deck.filter(func(c: CardInstance) -> bool: return c.data.is_combat_card() and int(c.data.element) == element).size() >= 3


# ---------------------------------------------------------------- charms

## What the charm rules read from the run, for BattleSim.use_charms().
func charm_context() -> Dictionary:
	return {"gold": gold, "bosses": bosses_beaten}


## Seats a charm, or puts it in seat `replace_index` in place of that one.
## False if you already have it, or all seats are full and no seat is given.
func add_charm(charm: CharmData, replace_index := -1) -> bool:
	if not rules.charms_enabled or charm == null or charms.has(charm):
		return false
	if replace_index >= 0 and replace_index < charms.size():
		charms[replace_index] = charm
	elif charms.size() < rules.charm_seats:
		charms.append(charm)
	else:
		return false
	changed.emit()
	return true


## Takes the charm out of seat `from` and inserts it at seat `to`; the others shift.
func move_charm(from: int, to: int) -> void:
	if from < 0 or from >= charms.size() or to < 0 or to >= charms.size() or from == to:
		return
	var charm: CharmData = charms.pop_at(from)
	charms.insert(to, charm)
	changed.emit()


## Charms to offer: none you own, only ones for your class (and with heroes, if they need
## them), no rarer than `max_rarity`, drawn by rarity tier like relics.
func random_charms(count: int, max_rarity: CardData.Rarity = CardData.Rarity.LEGENDARY) -> Array[CharmData]:
	var tiers := {} ## tier rarity -> Array[CharmData]
	for charm in _charm_pool():
		if _rarity_rank(charm.rarity) > _rarity_rank(max_rarity):
			continue
		var tier := _rarity_tier(charm.rarity)
		if not tiers.has(tier):
			tiers[tier] = []
		tiers[tier].append(charm)
	var picked: Array[CharmData] = []
	while picked.size() < count and not tiers.is_empty():
		var chosen := _draw_tier(tiers.keys(), rules.relic_rarity_weights)
		var pool: Array = tiers[chosen]
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		if pool.is_empty():
			tiers.erase(chosen)
	return picked


func _charm_pool() -> Array[CharmData]:
	if not rules.charms_enabled:
		return []
	var class_id := _class_id()
	var has_heroes := places_heroes() and not heroes().is_empty()
	var list: Array[CharmData] = []
	list.assign(CardDB.all_charms().filter(func(c: CharmData) -> bool:
		return not charms.has(c) and (c.for_class == &"" or c.for_class == class_id) and (has_heroes or not c.needs_heroes)))
	return list


## The run starts with a choice of Commons, rolled from its own seed so that the other rolls
## of a seeded run stay the same.
func _offer_start_charms() -> void:
	var seed_before := rng.seed
	var state_before := rng.state
	rng.seed = hash("%d:charms" % seed_value)
	charm_offer = random_charms(CHARM_OFFERS, CardData.Rarity.COMMON)
	rng.seed = seed_before
	rng.state = state_before


## Takes charm `index` of the offer. False (and the offer stays) if it can't be seated.
func take_charm_offer(index: int, replace_index := -1) -> bool:
	if index < 0 or index >= charm_offer.size() or not add_charm(charm_offer[index], replace_index):
		return false
	charm_offer.clear()
	changed.emit()
	return true


## Gold for taking none of the offered charms: only when every seat is full.
func charm_skip_gold() -> int:
	return rules.charm_skip_gold if charms.size() >= rules.charm_seats else 0


## Takes none, of the offer or of an opened charm pack. Returns the gold it paid.
func skip_charm_offer() -> int:
	var paid := charm_skip_gold()
	gold += paid
	charm_offer.clear()
	changed.emit()
	return paid


## The Mult a fight would start at with the board as it is: {"value": float,
## "active": Array[bool] per seat, whether that charm would work at the start}.
func start_mult() -> Dictionary:
	var sim := _preview_sim(_board_entries(), total_floor())
	sim.use_charms(charms, charm_context())
	var active_seats: Array[bool] = []
	for i in charms.size():
		active_seats.append(sim.charm_rules.would_work(i))
	return {"value": sim.mult.value(), "active": active_seats}


# ---------------------------------------------------------------- recipes

## Puts the charms of a saved run aside while they are switched off, and back when they are on.
func settle_charms() -> void:
	if not rules.charms_enabled:
		if not charms.is_empty():
			shelved_charms.assign(charms)
			charms.clear()
		charm_offer.clear()
	elif charms.is_empty():
		charms.assign(shelved_charms)
		shelved_charms.clear()


## What an elite or a boss leaves to choose from, besides its relic.
func _offer_after_fight() -> void:
	charm_offer = random_charms(CHARM_OFFERS)
	recipe_offer = recipe_upgrades(rules.pack_options)


## The secret recipes of this Player.
func recipes() -> Array[RecipeData]:
	return CardDB.recipes_of(_class_id())


## Up to `count` pages of the shop pack: at most 2 unknown recipes, then known ones to upgrade,
## then element pages.
func random_recipes(count: int) -> Array[RecipeData]:
	var picked: Array[RecipeData] = []
	if not rules.recipes_enabled:
		return picked
	_move_random(_unknown_recipes(), picked, mini(count, 2))
	_move_random(_upgradable_recipes(), picked, count - picked.size())
	_add_boosts(picked, count)
	return picked


## Up to `count` upgrades and no new recipes (elite, boss): at most one known recipe, first,
## then element pages.
func recipe_upgrades(count: int) -> Array[RecipeData]:
	var picked: Array[RecipeData] = []
	if not rules.recipes_enabled:
		return picked
	_move_random(_upgradable_recipes(), picked, mini(count, 1))
	_add_boosts(picked, count)
	return picked


func _unknown_recipes() -> Array[RecipeData]:
	var book := SaveManager.recipe_book(_class_id())
	return recipes().filter(func(r: RecipeData) -> bool: return not book.known(r.id))


## Known recipes that can still go up a level in this run.
func _upgradable_recipes() -> Array[RecipeData]:
	var book := SaveManager.recipe_book(_class_id())
	return recipes().filter(func(r: RecipeData) -> bool:
		return book.known(r.id) and int(recipe_levels.get(r.id, 1)) < rules.recipe_max_level)


## Fills up with element pages: elements of known recipes first, each group in random order.
func _add_boosts(picked: Array[RecipeData], count: int) -> void:
	var book := SaveManager.recipe_book(_class_id())
	var elements := {}
	for recipe in recipes():
		if book.known(recipe.id):
			for element in recipe.order:
				elements[element] = true
	var used: Array[RecipeData] = []
	var others: Array[RecipeData] = []
	for page in CardDB.recipe_boosts():
		(used if elements.has(int(page.boost)) else others).append(page)
	_move_random(used, picked, count - picked.size())
	_move_random(others, picked, count - picked.size())


## Every page random_recipes() can draw.
func _recipe_pack_pool() -> Array[RecipeData]:
	var pool: Array[RecipeData] = []
	if not rules.recipes_enabled:
		return pool
	pool.append_array(_unknown_recipes().slice(0, 2))
	pool.append_array(_upgradable_recipes())
	pool.append_array(CardDB.recipe_boosts())
	return pool


func _move_random(from: Array, to: Array[RecipeData], count: int) -> void:
	for i in mini(count, from.size()):
		to.append(from.pop_at(rng.randi_range(0, from.size() - 1)))


## A page is taken: an element page counts for its element, an unknown recipe is learned, a
## known one gets a level for this run (up to rules.recipe_max_level).
func apply_recipe_page(recipe: RecipeData) -> void:
	var book := SaveManager.recipe_book(_class_id())
	if recipe.is_boost():
		var element := int(recipe.boost)
		recipe_elements[element] = int(recipe_elements.get(element, 0)) + 1
	elif not book.known(recipe.id):
		book.learn(recipe.id)
	else:
		var level := int(recipe_levels.get(recipe.id, 1))
		if level < rules.recipe_max_level:
			recipe_levels[recipe.id] = level + 1
	changed.emit()


func take_recipe_offer(index: int) -> bool:
	if index < 0 or index >= recipe_offer.size():
		return false
	var recipe := recipe_offer[index]
	recipe_offer.clear()
	apply_recipe_page(recipe)
	return true


func skip_recipe_offer() -> void:
	recipe_offer.clear()
	changed.emit()


## Pays for a recipe pack and returns its pages; the player takes one with apply_recipe_page()
## for free. Empty and nothing paid when short of gold or recipes are off.
func open_recipe_pack() -> Array[RecipeData]:
	var pages: Array[RecipeData] = []
	if _pay_pack(&"recipes"):
		pages.assign(_roll_pack(&"recipes"))
	return pages


# ---------------------------------------------------------------- relics

## Gains a relic; there is no limit. Returns false if you already own it.
func add_relic(relic: RelicData) -> bool:
	if relics.has(relic):
		return false
	relics.append(relic)
	for effect in relic.effects:
		if effect is SwapCardRelicEffect:
			_swap_cards(effect.from, effect.to)
	_update_you_slots()
	changed.emit()
	return true


## Every copy of `from` becomes `to`. If you own both, all copies get the best level and its perks.
func _swap_cards(from: CardData, to: CardData) -> void:
	var copies := copies_of(from)
	copies.append_array(copies_of(to))
	if copies.is_empty():
		return
	var best := copies[0]
	for card in copies:
		if card.level > best.level:
			best = card
	for card in copies:
		card.data = to
		card.level = best.level
		if card != best:
			card.perks = best.perks.duplicate()


## The effect with this rule among the relics, or null.
func _rule_effect(list: Array[RelicData], rule: StringName) -> RuleRelicEffect:
	for relic in list:
		for effect in relic.effects:
			if effect is RuleRelicEffect and effect.rule == rule:
				return effect
	return null


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	changed.emit()
	return true


## What this campfire offers: &"rest", &"recruit" (when can_recruit()) and a few random options that are useful now
## (&"remove", &"study", &"purify", &"free_gems"). Fixed per node.
func rest_options() -> Array[StringName]:
	var key := Vector2i(act, current_node)
	if key == _rest_key:
		return _rest_options.duplicate()
	var eligible: Array[StringName] = []
	if not deck.is_empty():
		eligible.append(&"remove")
	if not upgradable_spells().is_empty():
		eligible.append(&"study")
	if has_curses():
		eligible.append(&"purify")
	if has_locked_gear():
		eligible.append(&"free_gems")
	var roll := RandomNumberGenerator.new()
	roll.seed = hash("%d:%d:%d" % [seed_value, act, current_node])
	_rest_key = key
	_rest_options = [&"rest"]
	if can_recruit():
		_rest_options.append(&"recruit")
	var wanted := _rest_options.size() + rules.rest_extra_options
	while _rest_options.size() < wanted and not eligible.is_empty():
		_rest_options.append(eligible.pop_at(roll.randi_range(0, eligible.size() - 1)))
	return _rest_options.duplicate()


## Campfire rest: heals you and fully heals every hero.
func rest_heal() -> void:
	hp = mini(hp + int(max_hp * rules.rest_heal_percent / 100.0), max_hp)
	heal_heroes(1.0)
	changed.emit()


## Heals every hero and totem by `fraction` of its max HP.
func heal_heroes(fraction: float) -> void:
	for card in deck:
		card.wound = maxf(card.wound - fraction, 0.0)


func wounded_heroes() -> int:
	return deck.filter(func(c: CardInstance) -> bool: return c.wound > 0.0).size()


## True while you or a hero is hurt.
func needs_healing() -> bool:
	return hp < max_hp or wounded_heroes() > 0


## Pay gold to heal yourself and all heroes, in any shop and as often as you like. False when
## short of gold or nobody is hurt.
func buy_heal() -> bool:
	if not needs_healing() or not spend_gold(rules.heal_price):
		return false
	hp = mini(hp + int(max_hp * rules.heal_percent / 100.0), max_hp)
	heal_heroes(rules.heal_percent / 100.0)
	changed.emit()
	return true


## Well: pay gold for a temporary buff that lasts a few fights.
func well_bless(relic: RelicData) -> bool:
	if not spend_gold(rules.well_blessing_price):
		return false
	blessings.append({"relic": relic, "fights": rules.well_blessing_fights})
	_update_you_slots()
	changed.emit()
	return true


func _tick_blessings() -> void:
	for blessing in blessings:
		blessing["fights"] -= 1
	blessings = blessings.filter(func(b: Dictionary) -> bool: return b["fights"] > 0)


## An enemy put a curse card in your deck (it stays after the fight).
func add_curse_card(curse: CardData) -> CardInstance:
	var card := CardInstance.new(curse)
	deck.append(card)
	changed.emit()
	return card


func next_battle_seed() -> int:
	return rng.randi()


## Short description of the run, used by the DevChat.
func summary() -> Dictionary:
	if not active:
		return {"active": false}
	var cards: PackedStringArray = []
	for card in deck:
		cards.append(_summary_name(card))
	var board_text: PackedStringArray = []
	for cell in board:
		var gear: PackedStringArray = []
		for item: CardInstance in board[cell].items:
			gear.append(_summary_name(item))
		board_text.append("%s@%d,%d%s" % [_summary_name(board[cell]), cell.x, cell.y, " [%s]" % ", ".join(gear) if not gear.is_empty() else ""])
	var relic_names: PackedStringArray = []
	for relic in relics:
		relic_names.append(relic.display_name)
	var you_gear: PackedStringArray = []
	if you != null:
		for item in you.items:
			you_gear.append(_summary_name(item))
	var encounter := current_encounter()
	return {
		"active": active,
		"class": String(player_class.id) if player_class else "",
		"hp": hp,
		"max_hp": max_hp,
		"gold": gold,
		"act": act,
		"floor": floor_number(),
		"total_floor": total_floor(),
		"node": map[current_node].label() if current_node >= 0 else "",
		"encounter": String(encounter.id) if encounter else "",
		"deck": cards,
		"board": board_text,
		"companions": companions().map(_summary_name),
		"you": you_gear,
		"relics": relic_names,
		"relic_stacks": relic_stacks.duplicate(),
		"afflictions": afflictions.map(func(a: RelicData) -> String: return a.display_name),
		"seed": seed_value,
	}


## Card name with its origin and merged-in part, for summary().
func _summary_name(card: CardInstance) -> String:
	var info: PackedStringArray = []
	if card.origin != CardInstance.Origin.NONE:
		info.append(card.origin_name())
	if card.part != null:
		info.append("with %s Lv%d" % [card.part.display_name, card.part_level])
	return card.get_display_name() + (" {%s}" % ", ".join(info) if not info.is_empty() else "")
