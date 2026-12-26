extends Node
## Everything about the current run: deck, board, HP, gold, relics, map and position.

signal changed

const TOTEM_OFFERS := 3
## Bosses that give a class without heroes a totem.
const TOTEM_BOSSES := 3
const PICK_OPTIONS := 3 ## Heroes or skills to choose from in one pick.
const START_RELIC_CARDS := 2 ## Cards that come with a start relic of an element.
const HERO_PICKS: Array[StringName] = [&"deck_hero", &"recruit"]
const SHOP_FALLEN := 3 ## Fallen heroes a shop sells back at most.
const LOW_HP_WIN := 15 ## "Win with low HP" unlock goal: fewer HP than this.
const PERK_CHOICES := 3

var active: bool = false
## This run is the one in the autosave (RunSave), so ending it clears the file. Runs that
## are only driven headless never save and leave the file alone.
var owns_save: bool = false
var rules: GameRules
var hp: int = 0
var max_hp: int = 0
var gold: int = 0
var deck: Array[CardInstance] = []
## The recipe slot between fights, only through RunRecipes.
var recipe_slot: Array[Dictionary] = []
## Heroes and gear from your deck that you don't have yet. Hero and skill picks come from
## here; rewards keep offering the gear.
var reserve: Array[CardData] = []
## Heroes that died this run, as they were; shops sell them back once (buy_back).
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
## Eternal: relics and items switched off for good (EternalFade), and the names of the last ones.
var relics_off: Array[RelicData] = []
var items_off: Array[CardInstance] = []
var last_off: PackedStringArray = PackedStringArray()
## Relic id -> stacks of relics that grow during the run.
var relic_stacks: Dictionary = {}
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
## Card id -> the act it last gave a spare copy in (CardFinds).
var spare_finds: Dictionary = {}
## Encounter id of this run's final boss (&"" without content).
var final_boss_id: StringName = &""
## Encounter ids of the bosses of the worlds before the last one, in order.
var boss_ids: Array[StringName] = []
## Negative lasting effects from elites. Removed at the shop (gold).
var afflictions: Array[RelicData] = []
## Temporary buffs: [{"relic": RelicData, "fights": int}], counted down per fight.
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
## "skill uid:half" -> {"key": String, "cards": Array[CardInstance]}, see granted_cards().
var _granted: Dictionary = {}
## Cards that leveled up and still wait for the player to pick a perk.
## Each entry: {"card": CardInstance, "options": Array[PerkData]}, for spells also "copies":
## the Array[CardInstance] that gets the perk, for heroes with CARDs see LevelChoice.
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
## The Retrain service was used in this shop.
var retrained := false
## The player locked the current shop (free): leave_shop() keeps what is unsold for the next one.
var shop_locked: bool = false
## Offers locked in the last shop, for the next open_shop(): {"heroes", "gear", "cards", "relics", "packs"}
## (old saves: "pack", one name).
var shop_kept: Dictionary = {}
## The shop's surprise packs: what is on sale and whether the Legendary pack has been.
var pack_state := PackRules.new()
## The one shop level per world of David's hero.
var starter_levels := StarterLevels.new()
## Items stolen in the last fight that paid out.
var theft := RunSteal.new()
## Fair rarity: what the free draws have offered.
var quota := RarityQuota.new()
var _rolled_gold: int = -1
var pending_relic_choice: bool = false
## Totems to take one of after a boss (classes that place no heroes); empty = no choice.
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
## The rewards of the last won fight were left (leave_rewards()): the shop is next.
var rewards_done: bool = false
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


## False in saves from when CARDs came by themselves (LevelChoice.grant_old_cards).
var chooses_cards := false
## The guide on top of this run; off in a normal run.
var tutorial := TutorialRun.new()


## A warrior run with the guide on; saved decks are neither used nor changed.
func start_tutorial(p_seed: int = 0) -> void:
	TutorialRun.start(self, p_seed)


## `p_deck` replaces the saved deck of the class.
func start_run(p_class: PlayerClassData, p_seed: int = 0, p_deck: Array[CardData] = []) -> void:
	RunStart.start_run(self, p_class, p_seed, p_deck)


## You start with all combat cards. Heroes and gear wait in the reserve for the picks, and so
## do the cards of a later world.
func _deal_starting_cards(cards: Array[CardData]) -> void:
	RunStart._deal_starting_cards(self, cards)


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
	RunMap.start_next_act(self)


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


## Cards a new turn draws.
func hand_size() -> int:
	return RunHand.size(self)


## Most cards you can hold.
func hand_limit() -> int:
	return RunHand.limit(self)


## Energy that comes with every hand.
func energy_per_hand() -> int:
	var energy := rules.energy_per_round + perk_bonus(&"energy_bonus")
	for relic in bonuses():
		for effect in relic.effects:
			if effect != null:
				energy += effect.energy_bonus()
	return energy


# ---------------------------------------------------------------- map

## Gives this run another final boss (balance runs, old saves). False for an unknown id.
func set_final_boss(id: StringName) -> bool:
	return RunMap.set_final_boss(self, id)


## Picks bosses if the run lacks one that exists.
func ensure_final_boss() -> void:
	RunMap.ensure_final_boss(self)


## The boss at the end of this world, known from its start; in Eternal the next one ahead.
## Null without content.
func boss_encounter() -> EncounterData:
	return RunMap.boss_encounter(self)


func _generate_map() -> void:
	RunMap.generate_map(self)


## True for a run of the real game: headless runs don't touch the boss rotation.
func tracks_bosses() -> bool:
	return owns_save and RunSave.file_path == RunSave.game_path


# ---------------------------------------------------------------- bans

## Bans for a save from before they existed.
func ensure_bans() -> void:
	RunMap.ensure_bans(self)


func can_swap_boss() -> bool:
	return RunMap.can_swap_boss(self)


func boss_swap_price() -> int:
	return RunMap.boss_swap_price(self)


## Another boss and other bans for this world, never a boss you beat in this run (Eternal: any). The
## boss of a later world trades places with it.
func swap_boss() -> bool:
	return RunMap.swap_boss(self)


func _roll_bans() -> void:
	RunMap.roll_bans(self)


func _deck_elements() -> Array[int]:
	return RunMap.deck_elements(self)


static func _ban_set(list: Array[Dictionary]) -> Array:
	return RunMap.ban_set(list)


## Once per world, for its boss fight. False when short of gold, already bought or no boss is ahead.
func buy_ban_breaker() -> bool:
	return RunMap.buy_ban_breaker(self)


## Call on the sim of the current fight before start(): the bans (boss fights), the Ban Breaker and
## your purse. finish_battle() takes what that fight cost.
func prepare_sim(sim: BattleSim) -> void:
	RunMap.prepare_sim(self, sim)


func available_nodes() -> Array[int]:
	return RunMap.available_nodes(self)


## The choices the map still holds, so it can announce them: node index -> Array of
## {"id": StringName} for every node still reachable (from `from` if that is one of
## available_nodes()); nodes without choices are left out. Ids, in this order: &"slot" or &"spells",
## &"totem", &"relic", &"reward" (also "count": picks) or &"raise" (a boss, classes that place heroes).
## Changes nothing, no rng.
func choices_ahead(from: int = -1) -> Dictionary:
	return RunMap.choices_ahead(self, from)


## Bosses of worlds beaten so far; the one just beaten counts at once.
func worlds_beaten() -> int:
	return act - 1 + (1 if pending_next_act else 0)


## Fights to the next slot (or spell and merge room), this world's boss included; 0 = nothing comes.
func places_to_hero_pick() -> int:
	return RunMap.places_to_hero_pick(self)


## A save from older rules: heroes without a slot go to the bench, the lowest levels first.
func settle_slots() -> void:
	var placed: Array = board.values().filter(func(c: CardInstance) -> bool: return not c.data.is_totem())
	placed.sort_custom(func(a: CardInstance, b: CardInstance) -> bool: return a.level > b.level)
	for hero: CardInstance in placed.slice(board_limit()):
		bench_hero(hero)


## A saved map from older rules (branches, shops, more floors) is left: the world starts again on
## a new line, the next one if its boss was beaten already. Everything else stays. True if so.
func settle_route() -> bool:
	return RunMap.settle_route(self)


## Moves to a map node. Returns the screen to open.
func enter_node(index: int) -> String:
	return RunMap.enter_node(self, index)


## What the won fight gave away, for the screen before the shop; see RunShop.free_offers().
func open_rewards() -> Array[Dictionary]:
	return RunShop.free_offers(self)


## Free offers not taken are gone (pending picks stay); the shop is next.
func leave_rewards() -> void:
	_drop_free_offers()
	rewards_done = true
	changed.emit()


## The shop's offers, rolled after the rewards: what was locked in the last one and is still
## possible, filled up with new ones. {"fallen": Array[CardInstance], "heroes", "gear", "cards":
## Array[CardData], "relics": Array[RelicData], "packs": Array[StringName] (shop_packs),
## "service": StringName (shop_service, &"retrain": see Retrain)}
func open_shop() -> Dictionary:
	return ShopStock.open(self)


## Call after a buy, pack or upgrade: every unsold card offer that can't grow any more is replaced
## in place (ShopStock.refresh). `sold` has keys like "cards0". True if something changed.
func refresh_stock(offers: Dictionary, relics_shown: Array, sold: Dictionary) -> bool:
	return ShopStock.refresh(self, offers, relics_shown, sold)


## Leaves the shop. `unsold` (the keys of open_shop(), only what is still for sale) is kept if the
## shop is locked; a lock lasts one shop. Free offers still open are gone (pending picks stay).
## After a world's boss the next world starts now.
func leave_shop(unsold: Dictionary = {}) -> void:
	RunShop.leave_shop(self, unsold)


func _drop_free_offers() -> void:
	totem_offer.clear()
	pending_relic_choice = false


func current_encounter() -> EncounterData:
	return map[current_node].encounter if current_node >= 0 else null


## The encounter of round 1, what a fight sim is built with; current_encounter() without an opening.
func first_encounter() -> EncounterData:
	return RunMap.first_encounter(self)


## Gold for winning the current fight. The victory screen shows it before finish_battle() pays it out.
## `earned`: what heroes and cards earned during the fight (BattleSim.gold_earned), counted by the first call.
func roll_battle_gold(earned: int = 0) -> int:
	return RunRewards.roll_battle_gold(self, earned)


## Call for a won fight: the items it stole go to the bag, once per fight.
func steal_items(count: int) -> Array[CardData]:
	return theft.take(self, count)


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
	RunRewards.note_pace(self, turns, play_seconds)


## Gold for winning the current fight in this many turns; 0 without a turn count.
func fast_gold(turns: int) -> int:
	return RunRewards.fast_gold(self, turns)


## fast_gold() pays for every turn under this; 0 without a fight.
func fast_turns() -> int:
	return RunRewards.fast_turns(self)


## The class (ChestRating.Grade) the card reward follows: the boss chest's, else the last fight's.
func reward_grade() -> int:
	return RunRewards.reward_grade(self)


## The chest class so far (ChestRating.rate), {} when no fight was noted since the last chest.
func chest_progress() -> Dictionary:
	return RunRewards.chest_progress(self)


## Gold the gold you hold now earns when you win a fight.
func interest() -> int:
	return RunShop.interest(self)


## Called after a battle. Returns the next screen.
## `player_hp`: the Player's HP at the end of the fight, in fight points (PlayerHp).
## `wounds`: CardInstance -> fraction of HP missing for heroes that survived.
## `seconds`: length of the fight, -1 if unknown.
func finish_battle(winner: String, player_hp: int, downed: Array[CardInstance] = [], wounds: Dictionary = {},
		seconds: float = -1.0) -> String:
	return RunRewards.finish_battle(self, winner, player_hp, downed, wounds, seconds)


func _bury(dead: Array[CardInstance]) -> void:
	RunRewards.bury(self, dead)


## Level of the hero that replaces a fallen one: that of your weakest living hero, but below the
## fallen one. At least 1; `lowest_alive` is 0 when nobody lives.
static func replacement_level(lowest_alive: int, dead_level: int) -> int:
	return RunRewards.replacement_level(lowest_alive, dead_level)


## A save of a run with another number of worlds. A run that was won keeps its Eternal
## number and score. One with more worlds than a run has now keeps the boss it shows for the last
## world, and is won and goes on as Eternal if it is past that world. True if it is won by this. An
## unfinished shorter run goes on into the added world: its final boss is now that of its old last world.
func settle_worlds() -> bool:
	return RunMap.settle_worlds(self)


func end_run(victory: bool) -> void:
	RunRewards.end_run(self, victory)


# ---------------------------------------------------------------- deck and board

## Cards you can draw in a fight: spells, player cards and curses.
## Heroes and gear are not cards you draw; see bench() and bag().
func draw_pile() -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data.is_combat_card())


## The hands, pile and energy of the fight that starts now. Cards in the recipe slot stay out.
func fight_deck() -> FightDeck:
	var held := RunRecipes.held(self)
	var cards := draw_pile().filter(func(c: CardInstance) -> bool: return not held.has(c))
	var fight := FightDeck.new(rules, cards, hand_size(), energy_per_hand(), tutorial.deck_rng(self), _first_hand_less(),
			hand_limit())
	fight.set_granted(granted_cards())
	tutorial.order_deck(self, fight)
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
	return RunBoard.granted_cards(self, fighting)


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
	return rules.slots_after(worlds_beaten())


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


## `why` tells the screens where the pick comes from: &"start", &"boss" (spells, with "world"), &"fallen" (the pick also
## gets "fallen": the name of who died). Old saves: &"campfire", none, &"places", &"elite", a &"boss" hero.
## One place gives one new hero at most: a second hero pick joins the one that waits already, with
## the latest reason. Apart are the two picks a run
## starts with. Returns the pick.
func _queue_pick(kind: StringName, why: StringName = &"") -> Dictionary:
	return RunPicks._queue_pick(self, kind, why)


## The pick the player has to make now, {} without one. Its options are rolled the first time
## (a hero pick with too few is filled up); picks without any option disappear.
func next_pick() -> Dictionary:
	return RunPicks.next_pick(self)


## Takes option `index` of next_pick(). Returns the text of acquire(), "" without such an option.
func take_pick(index: int) -> String:
	return RunPicks.take_pick(self, index)


## The level `data` has after taking it in the pick of next_pick().
func pick_level(data: CardData) -> int:
	return RunPicks.pick_level(self, data)


## Only a recruit or a spell can be turned down.
func skip_pick() -> bool:
	return RunPicks.skip_pick(self)


# ---------------------------------------------------------------- start relic

## For balance runs and tests: these relics are the options of the waiting start relic pick.
func offer_start_relics(options: Array[RelicData]) -> bool:
	return RunPicks.offer_start_relics(self, options)


## Free rerolls left for the waiting start relic pick; 0 without one.
func start_relic_rerolls_left() -> int:
	return RunPicks.start_relic_rerolls_left(self)


## Three other relics for the waiting start relic pick. False without a reroll or another relic.
func reroll_start_relics() -> bool:
	return RunPicks.reroll_start_relics(self)


## The cards that come with `relic` in the waiting start relic pick; none without an element.
func start_relic_cards(relic: RelicData) -> Array[CardData]:
	return RunPicks.start_relic_cards(self, relic)


func _recruit_pool() -> Array:
	return _offer_pool().filter(_is_hero)


# ---------------------------------------------------------------- companions

## Heroes that can come along in this world; 0 for a class that places its heroes.
func companion_limit() -> int:
	return 0 if places_heroes() else rules.companions_in(act)


## The heroes that lend their skill cards in a fight, in deck order.
func companions() -> Array[CardInstance]:
	return RunBoard.companions(self)


## Takes a hero along or lets it rest. False if there is no room or it is not such a hero.
func set_companion(card: CardInstance, on: bool) -> bool:
	return RunBoard.set_companion(self, card, on)


## Resting heroes take the free places, in deck order.
func _fill_companions() -> void:
	RunBoard._fill_companions(self)


## After loading a run: one from before a class stopped placing heroes takes them off the board,
## with their gear back in the bag. Also empties You of a class that no longer wears items.
func settle_class() -> void:
	RunBoard.settle_class(self)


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
	return RunBoard.place_hero(self, card, cell)


## The battlefield of the current fight.
func board_layout() -> BoardLayout:
	var encounter := current_encounter()
	var layout := BoardLayout.for_fight(act, floor_number(),
		encounter.main_element() if encounter != null else CardData.Element.NEUTRAL,
		encounter.arena() if encounter != null else &"")
	return layout


## Three totems you can get now, after each of the first TOTEM_BOSSES bosses.
func _offer_totems() -> void:
	totem_offer.clear()
	if bosses_beaten <= TOTEM_BOSSES:
		var pool := _offer_pool().filter(func(c: CardData) -> bool: return c.is_totem())
		totem_offer = RunOffers.draw_offers(self, pool, TOTEM_OFFERS, Callable(), 0.0, false)


## Gives you totem `index` of the offer for free. False without such an offer.
func take_totem_offer(index: int) -> bool:
	if index < 0 or index >= totem_offer.size():
		return false
	var data := totem_offer[index]
	totem_offer.clear()
	acquire(data)
	return true


## Heroes keep their cells between fights; those whose cell does not exist on this
## battlefield move to the nearest free one.
func settle_board() -> void:
	RunBoard.settle_board(self)


## Moves (or swaps) heroes on the board during preparation.
func move_hero(from: Vector2i, to: Vector2i) -> void:
	RunBoard.move_hero(self, from, to)


## Takes a hero off the board; it waits on the bench with its gear.
func bench_hero(card: CardInstance) -> bool:
	if not is_on_board(card):
		return false
	board.erase(hero_cell(card))
	changed.emit()
	return true


## Why this hero (or You) can't wear this item at all, "" if it can. `slot`: the one it would go in.
func gear_refusal(gear: CardInstance, hero: CardInstance) -> String:
	return RunBoard.gear_refusal(self, gear, hero)


## Equips an item or skill for free on a hero or on `you`, from the bag or another holder.
## Gear that was in `slot` (or the first unlocked one when full) swaps places with it.
## Locked gear can't be moved or replaced.
func equip(gear: CardInstance, hero: CardInstance, slot: int = -1) -> bool:
	return RunBoard.equip(self, gear, hero, slot)


## Puts equipped gear back in the bag (free), unless it is locked.
func unequip(gear: CardInstance) -> bool:
	return RunBoard.unequip(self, gear)


## A fight starts: the gear of board heroes and you is stuck until it is freed.
func lock_gear() -> void:
	RunBoard.lock_gear(self)


## Frees all gear (every new world).
func unlock_gear() -> void:
	RunBoard.unlock_gear(self)


## False for a class whose Player has no item slots at all.
func you_wears_items() -> bool:
	return player_class == null or player_class.you_wears_items


## Slots of `you`: more per act (up to the maximum) plus relic slots, none for a class that
## doesn't wear items. Overflow goes to the bag.
func _update_you_slots() -> void:
	RunBoard._update_you_slots(self)


## The hero as it would enter a fight now, with level, gear, perks, relics and wounds applied.
## A hero on the board fights next to the others; a bench hero or companion is shown alone.
## For `you` it is the commander, next to the heroes on the board.
func preview_unit(hero: CardInstance) -> BattleUnit:
	return RunBoard.preview_unit(self, hero)


func _preview_sim(entries: Array, floor_no: int) -> BattleSim:
	return RunBoard._preview_sim(self, entries, floor_no)


## Adds a card. A hero with the same name levels up, a spell you already have upgrades all its
## copies instead of adding one more, and an item you own is not taken again.
## Returns a short text for the UI.
## `chooses`: a new hero keeps its level-up menu (the hero of your deck).
func acquire(data: CardData, chooses := false) -> String:
	if MergedHalves.is_gone(deck, data):
		return "%s is part of a merged hero." % data.display_name
	if ItemRules.owned(deck, data):
		return "You have %s already." % data.display_name
	if _roster_refuses(data):
		return "You have %d totems, the most you can own." % rules.max_totems if data.is_totem() \
				else "Your roster is full (%d heroes)." % roster_limit()
	CardFinds.taken(self, data) # Before it is added.
	var starter := starter_levels.owns(deck, data) # Before it is added too.
	var owned := deck.size()
	var text := upgrade_spell(data) if data.is_castable() and find_instance(data) != null else _add_or_merge(data)
	if data.kind == CardData.Kind.HERO:
		if not chooses and deck.size() > owned and deck.back().uses_kit(): # A new hero asks nothing.
			LevelChoice.arrive(deck.back(), deck.back().level, CardDB.library, pending_level_ups, rng)
			tutorial.fix_arrival(self, deck.back())
		_acquired_heroes[data.id] = int(_acquired_heroes.get(data.id, 0)) + 1
	reserve.erase(data)
	if starter:
		starter_levels.bought_act = act
	changed.emit()
	return text


## Not unlocked in the save: taking it only counts once you survive this world. A merged spell is
## never one; its halves were recorded when they were taken.
func is_locked_find(card: CardData) -> bool:
	return not card.is_merged_spell() and not SaveManager.is_card_unlocked(card)


## Every copy of a card you own.
func copies_of(data: CardData) -> Array[CardInstance]:
	return deck.filter(func(c: CardInstance) -> bool: return c.data == data)


## Spells and player cards that can still level up, one per card.
func upgradable_spells() -> Array[CardInstance]:
	return RunLevels.upgradable_spells(self)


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
	return RunShop.upgrade_price(self, data)


## 0 when there is nothing to upgrade.
func cheapest_upgrade() -> int:
	return RunShop.cheapest_upgrade(self)


## Levels up every copy of a spell and lets the player pick a perk.
## Copies of a merged spell can differ in level; those at the maximum are left alone.
func upgrade_spell(data: CardData) -> String:
	return RunLevels.upgrade_spell(self, data)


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
	return RunLevels.level_hero(self, card)


# ---------------------------------------------------------------- origins and merging

## Nature or Mech: fixed per hero. Heroes without a type roll it, the same until you acquire them.
## Totems have none.
func offered_origin(data: CardData) -> CardInstance.Origin:
	return RunMerges.offered_origin(self, data)


## The hero a copy of this origin levels up: the same origin first, then a hybrid with this
## hero as main. Prefers one below the maximum level. Null if the copy is a new hero.
func _matching_hero(data: CardData, origin: CardInstance.Origin) -> CardInstance:
	return RunMerges._matching_hero(self, data, origin)


## Two different hero instances, one Nature and one Mech, while a merge is left.
func can_merge_heroes(keep: CardInstance, other: CardInstance) -> bool:
	return RunMerges.can_merge_heroes(self, keep, other)


## Like can_merge_heroes(), whether or not a merge is left.
func are_mergeable_heroes(keep: CardInstance, other: CardInstance) -> bool:
	return RunMerges.are_mergeable_heroes(self, keep, other)


## `keep` becomes the hybrid and keeps its gear and wound; `other` leaves the run.
## A kept hero from the bench takes over the other's place on the board.
## It gets every skill of `other` except `dropped` (HeroSkill indexes of the new level), and the
## Detonate `detonate` (-1 = the one it has or the default).
func merge_heroes(keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> String:
	return RunMerges.merge_heroes(self, keep, other, dropped, detonate)


## Two different skills in the bag, neither fused yet.
func can_fuse_skills(a: CardInstance, b: CardInstance) -> bool:
	return RunMerges.can_fuse_skills(self, a, b)


## `a` does the work of both skills in one slot; `b` leaves the run.
func fuse_skills(a: CardInstance, b: CardInstance) -> String:
	return RunMerges.fuse_skills(self, a, b)


## A throwaway copy showing the result of a merge or fusion, or null. Changes nothing.
func merge_preview(keep: CardInstance, other: CardInstance, dropped: Array[int] = [], detonate := -1) -> CardInstance:
	return RunMerges.merge_preview(self, keep, other, dropped, detonate)


## Asks one SKILL to drop at a time until two are left.
func _queue_skill_drops(hero: CardInstance) -> void:
	RunMerges._queue_skill_drops(self, hero)


## Two spells of the deck, neither merged yet, while a merge is left. The class's own
## cards (CardInstance.own_card) never merge.
func can_merge_spells(a: CardInstance, b: CardInstance) -> bool:
	return RunMerges.can_merge_spells(self, a, b)


## Merged spells you can have: rules.start_spell_merges, one more per beaten world boss.
func spell_merge_limit() -> int:
	return RunMerges.spell_merge_limit(self)


func merged_spells() -> Array[CardInstance]:
	return RunMerges.merged_spells(self)


func has_spell_merge_room() -> bool:
	return RunMerges.has_spell_merge_room(self)


## Like can_merge_spells(), whether or not a merge is left.
func are_mergeable_spells(a: CardInstance, b: CardInstance) -> bool:
	return RunMerges.are_mergeable_spells(self, a, b)


## `a` becomes the merged spell, one level above the highest; `b` leaves the run.
## `perk_pick`: which of spell_merge_perks() it gets.
## `detonate`: it becomes a Detonate, if it deals damage.
func merge_spells(a: CardInstance, b: CardInstance, perk_pick := 0, detonate := false) -> String:
	return RunMerges.merge_spells(self, a, b, perk_pick, detonate)


## A throwaway copy showing the result of merge_spells(), or null. Changes nothing.
func spell_merge_preview(a: CardInstance, b: CardInstance, perk_pick := 0, detonate := false) -> CardInstance:
	return RunMerges.spell_merge_preview(self, a, b, perk_pick, detonate)


## The perks to choose from when these spells merge. The same pair keeps the same ones, whichever
## leads and however often you look, and looking doesn't touch the run's dice.
func spell_merge_perks(a: CardInstance, b: CardInstance) -> Array[PerkData]:
	return RunMerges.spell_merge_perks(self, a, b)


# ---------------------------------------------------------------- level-up perks

## `copies`: for spells, every card that gets the perk. Totems level without one, and so do the
## spells of a class without PlayerClassData.spell_perks.
func _queue_level_up(card: CardInstance, copies: Array[CardInstance] = []) -> void:
	RunLevels._queue_level_up(self, card, copies)


func _levels_without_perk(card: CardInstance) -> bool:
	return RunLevels._levels_without_perk(self, card)


## Up to PERK_CHOICES perks this card can still use.
func _perk_options(card: CardInstance, dice: RandomNumberGenerator) -> Array[PerkData]:
	return RunLevels._perk_options(self, card, dice)


func has_pending_level_up() -> bool:
	return not pending_level_ups.is_empty()


## Pick option `index` for the oldest pending level-up: a perk, or the Detonate of a hero that
## reached level 3 ("detonates": HeroSkill indexes; returns null).
func choose_perk(index: int) -> PerkData:
	return RunLevels.choose_perk(self, index)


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


## The highest level of this card (RunLevels.max_level).
func max_level_of(data: CardData) -> int:
	return RunLevels.max_level(self, data, find_instance(data) if data.kind == CardData.Kind.HERO else null)


## Whether this card is a hero with its own CARDs and SKILLs for this class.
func has_kit(data: CardData) -> bool:
	return places_heroes() and _is_hero(data) and HeroMoveData.has_kit(data.unit)


## New, or one of yours can still gain a level: a hero at its highest level is never taken again.
func _can_grow(data: CardData) -> bool:
	if MergedHalves.is_gone(deck, data) or ItemRules.owned(deck, data) or starter_levels.is_spent(self, data) \
			or EternalFade.blocks_item(self, data):
		return false
	return level_after_acquire(data) <= max_level_of(data)


func can_acquire(data: CardData) -> bool:
	return _can_grow(data) and not _roster_refuses(data) and not _is_fallen(data)


# ---------------------------------------------------------------- fallen heroes

## A fallen hero, or the half merged into it, is offered nowhere else: it can't come back twice.
func _is_fallen(data: CardData) -> bool:
	return fallen.any(func(hero: CardInstance) -> bool: return hero.data == data or hero.part == data)


func buy_back_price(hero: CardInstance) -> int:
	return RunShop.buy_back_price(self, hero)


## Room in the roster for this fallen hero.
func can_buy_back(hero: CardInstance) -> bool:
	return RunShop.can_buy_back(self, hero)


## A throwaway copy of a fallen hero as it would come back.
func returning_hero(hero: CardInstance) -> CardInstance:
	return RunShop.returning_hero(hero)


## Pays for a fallen hero, who returns to the bench one level lower. "" if that can't be done.
func buy_back(hero: CardInstance) -> String:
	return RunShop.buy_back(self, hero)


# ---------------------------------------------------------------- curses

func curse_cards_in_deck() -> Array[CardInstance]:
	var list: Array[CardInstance] = []
	list.assign(deck.filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.CURSE))
	return list


func cleanse_affliction(affliction: RelicData) -> void:
	afflictions.erase(affliction)
	_update_you_slots()
	changed.emit()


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
		return _suits(c) and can_acquire(c) and not (_is_hero(c) and reserve.has(c)) \
				and not starter_levels.is_starter(deck, c))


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
func random_cards(count: int, with_heroes := true, with_gear := true, left_out: Array = []) -> Array[CardData]:
	return RunOffers.random_cards(self, count, with_heroes, with_gear, left_out)


## The shop's fixed card sections: "fallen" (your dead heroes as CardInstance, buy_back(); they take
## places of "heroes" and stay after a reroll), "heroes", "gear" (items and skills, the first one of
## your own deck while the reserve has one) and "cards" (castable).
## Same pool and odds inside a kind as random_cards; a kind that runs out gives fewer.
## Cards in `shown` (the offers before a reroll) only come back to fill a section up.
## Relics are offered separately (random_relics, rules.shop_relics).
func shop_offers(shown: Array[CardData] = []) -> Dictionary:
	return ShopStock.sections(self, shown, {})


## The relics for sale: `kept` (locked) first, then new ones, at least half of the section fitting
## your build while the pool allows. Also for a reroll: `shown` only come back if there are too
## few others. `left_out` are given away for free already.
func shop_relics(shown: Array[RelicData] = [], kept: Array[RelicData] = [], left_out: Array = []) -> Array[RelicData]:
	return RunOffers.shop_relics(self, shown, kept, left_out)


# ---------------------------------------------------------------- build

## The elements you lean on, at most 2, strongest first: heroes count 3, combat cards in the deck 1,
## relics with an element 4.
func build_elements() -> Array[CardData.Element]:
	return RunOffers.build_elements(self)


## A CardData or RelicData that goes with what you have. A relic without element fits when it is
## made for a hero you own.
func fits_build(thing: Resource) -> bool:
	return RunOffers.fits_build(thing, self)


func relic_price(relic: RelicData) -> int:
	return RunOffers.relic_price(self, relic)


# ---------------------------------------------------------------- shop services

func reroll_price() -> int:
	return RunShop.reroll_price(self)


## Pays for new offers; the shop screen then draws them. False when short of gold.
func reroll_shop() -> bool:
	return RunShop.reroll_shop(self)


## The surprise packs this shop sells (PackRules), those of `kept` (locked) first.
func shop_packs(kept: Array = []) -> Array[StringName]:
	return pack_state.shop_packs(self, kept)


## The one service this shop offers, out of those of use now: &"remove", &"upgrade", &"heal", &"retrain" or &"".
## Always the healing while you have less than half your HP.
func shop_service() -> StringName:
	return RunShop.shop_service(self)


## Pays for a pack and returns its cards; the player takes one with acquire() for free.
## Empty and nothing paid when short of gold or of cards. Recipe packs: open_recipe_pack().
func open_pack(kind: StringName) -> Array[CardData]:
	return RunShop.open_pack(self, kind)


## Rewards after a win, only deck cards (no items or skills: the shop sells those): up to two from
## your own deck (the reserve), one spell upgrade and the found
## cards (new to you, more and rarer with a better reward_grade(), locked ones included). The
## found places come last and are always kept free; what is left comes from every card.
## Never heroes: those come from the picks (the Mage can still find totems).
func reward_cards(count: int) -> Array[CardData]:
	return RunRewards.reward_cards(self, count)


func is_elite_node() -> bool:
	return current_node >= 0 and map[current_node].type == MapNode.Type.ELITE


## Relics to offer: none you own, only ones your heroes can use (none if they stay off the
## board), drawn by rarity tier.
## Relics in `shown` (the offers before a reroll) only come back if there are too few others.
func random_relics(count: int, shown: Array[RelicData] = []) -> Array[RelicData]:
	return RunOffers.random_relics(self, count, shown)


## The relics to choose from after a boss (boss_chest, class C without one): Epics, one of them
## fitting your build when possible, in class S one Legendary. Other tiers only fill up.
func chest_relics() -> Array[RelicData]:
	return RunRewards.chest_relics(self)


## Relics you don't own and can use.
func _relic_pool() -> Array[RelicData]:
	var owned_heroes: Array[CardInstance] = []
	if places_heroes():
		owned_heroes = heroes()
	var pool: Array[RelicData] = []
	for relic in CardDB.all_relics():
		if not relics.has(relic) and not EternalFade.blocks_relic(self, relic) and RunOffers.relic_useful(self, relic, owned_heroes):
			pool.append(relic)
	return pool


# ---------------------------------------------------------------- recipes

## The secret recipes of this Player.
func recipes() -> Array[RecipeData]:
	return CardDB.recipes_of(_class_id())


## Up to `count` pages of the shop pack: unknown recipes only.
func random_recipes(count: int) -> Array[RecipeData]:
	return RunShop.random_recipes(self, count)


## A page is taken: its recipe is learned.
func apply_recipe_page(recipe: RecipeData) -> void:
	SaveManager.recipe_book(_class_id()).learn(recipe.id)
	changed.emit()


## Pays for a recipe pack and returns its pages; the player takes one with apply_recipe_page()
## for free. Empty and nothing paid when short of gold or recipes are off.
func open_recipe_pack() -> Array[RecipeData]:
	return RunShop.open_recipe_pack(self)


## Every page random_recipes() can draw: the recipes this Player doesn't know yet.
func _recipe_pack_pool() -> Array[RecipeData]:
	if not rules.recipes_enabled:
		return []
	var book := SaveManager.recipe_book(_class_id())
	return recipes().filter(func(r: RecipeData) -> bool: return not book.known(r.id))


# ---------------------------------------------------------------- relics

## Gains a relic; there is no limit. Returns false if you already own it.
func add_relic(relic: RelicData) -> bool:
	return RunRewards.add_relic(self, relic)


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
	return RunShop.buy_heal(self)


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
