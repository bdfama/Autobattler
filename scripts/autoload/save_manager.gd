extends Node
## Meta progression that survives between runs: gems, unlocked cards, saved deck, stats.

signal locks_changed
signal achievement_earned(id: StringName)

const SAVE_PATH := "user://save.json"
## Decks that come with the game, next to the player's own; never written into the save.
const READY_DECKS_PATH := "res://data/ready_decks.json"
## Removed cards in old saved decks -> the card that took their place.
const REPLACED_CARDS := {
	"iron_sword": "fire_attack",
	"keen_edge": "fire_attack",
	"oak_shield": "concussion",
	"iron_skin": "concussion",
	"swift_boots": "swift_strikes",
	"ember_ring": "flame_edge",
	"ember_knight": "wildspark",
	"tide_guardian": "cryo_frame",
	"grove_warden": "bloom_engine",
	"shadow_rogue": "nullwing",
	"thorn_archer": "briarwyn",
	"flame_mage": "emberroot",
	"lone_wolf_light": "eclipse_form",
	"lone_wolf_dark": "eclipse_form",
	"dampen": "chill_wave",
	"purifying_droplet": "dewdrop_mend",
	"rust_cloud": "emp_zap",
	"steam_jet": "tidal_surge",
	"warmth": "heat_sync",
	"mending_light": "nano_repair",
	"toxic_spores": "poison_cloud",
}

var gems: int = 0
var unlocked_cards: PackedStringArray = []
## Card id -> spare copies, traded for a new card (CardFinds.trade).
var spares: Dictionary = {}
## Class id -> card ids of the deck built in "Build deck". Missing = the class's starting deck.
var saved_decks: Dictionary = {}
## Class id -> the decks kept under a name, newest first: [{"name": String, "cards": Array of ids}].
var named_decks: Dictionary = {}
## Class id -> card look id picked for that class.
var card_looks: Dictionary = {}
## Card looks earned on top of the ones everyone has.
var unlocked_looks: PackedStringArray = []
## Target id -> how far its UnlockGoal is, at most `need`.
var goal_progress: Dictionary = {}
## Class id -> [Detonate id, Chain or Bridge id] picked in Player setup.
var skill_choices: Dictionary = {}
## Class picked last time, preselected in the menus.
var last_class: String = ""
## Class of the last run that was started, shown in the main menu.
var last_played: String = ""
## Name shown on the online leaderboard. Empty until the player picks one.
var player_name: String = ""
## All music, switched with MusicPlayer.set_enabled() (button or M).
var music_on: bool = true
## 0..1, set with MusicPlayer.set_volume().
var music_volume: float = 0.5
## All sound effects, switched with Sfx.set_enabled().
var sfx_on: bool = true
## 0..1, set with Sfx.set_volume().
var sfx_volume: float = 0.7
## Best results in one won fight: "damage", "mult" (hundredths), "gold" -> int.
var records: Dictionary = {}
## Fight speed picked last (1, 2 or 4).
var battle_speed: float = 1.0
## Sorting and filters of the hand in a fight ("sort|element|type", -1 = no filter).
var hand_sort: String = "element|-1|-1"
var sort_minimized: bool = false
## Panels of the fight that were moved or closed (PanelDock): id -> {"x", "y", "closed"}.
var panel_places: Dictionary = {}
## The guide of the tutorial reached its end or was skipped (TutorialRun.stop()).
var tutorial_done: bool = false
## Way through the adventure (AdventureProgress writes it).
var adventure: Dictionary = {}
var _adventure_progress: AdventureProgress
## Ids of the earned achievements (CardDB.all_achievements()).
var achievements := PackedStringArray()
var runs_played: int = 0
var runs_won: int = 0
var best_floor: int = 0
## Classes (ids) that cleared all acts at least once.
var won_classes: PackedStringArray = []
## Class id -> RecipeBook.to_json(), and the books made from it so far (recipe_book()).
var _recipe_data: Dictionary = {}
var _recipe_books: Dictionary = {}
## Final boss of the last run that was started, and the ones met in this round of the cycle.
var last_boss: StringName = &""
var met_bosses: Array[StringName] = []
## Relics offered at the start of the last run (RunState), not offered at the next one.
var last_start_relics: Array[StringName] = []
## Boss skills you saw in a fight; the enemy panel shows "?" for the others.
var seen_boss_skills: Array[StringName] = []
## Debug builds treat everything as unlocked. set_ignore_locks() saves the choice; tests of the
## locks just assign it.
var ignore_locks: bool = OS.is_debug_build()
## Headless runs (tests, balance) start unlocked, whatever the dev save says.
var reads_lock_choice: bool = DisplayServer.get_name() != "headless"
var _lock_choice: bool = true
## The loaded save is from before the locks of UnlockRules and still has to get its cards.
var _old_unlocks: bool = false


func _ready() -> void:
	load_game()


func set_ignore_locks(on: bool) -> void:
	if not OS.is_debug_build():
		return
	_lock_choice = on
	ignore_locks = on
	save_game()
	locks_changed.emit()


func is_card_unlocked(card: CardData) -> bool:
	if ignore_locks and OS.is_debug_build():
		return true
	return owns(card)


## Really unlocked in the save, whatever the debug unlock says.
func owns(card: CardData) -> bool:
	return UnlockRules.is_open(card, CardDB.rules) or unlocked_cards.has(String(card.id))


## Unlocked, or a card of the class's own starting deck: those may always go in its deck.
func can_use_in_deck(card: CardData, player_class: PlayerClassData) -> bool:
	return player_class.starting_deck.has(card) or is_card_unlocked(card)


## The cards of a deck that keep it from being saved as it is, each once.
func locked_cards_in(deck: Array[CardData], player_class: PlayerClassData) -> Array[CardData]:
	var locked: Array[CardData] = []
	for card in deck:
		if not can_use_in_deck(card, player_class) and not locked.has(card):
			locked.append(card)
	return locked


## Gives a save from before the locks every card it had. Needs the content, so CardDB calls it too.
func settle_unlocks() -> void:
	if not _old_unlocks or CardDB.library.cards.is_empty():
		return
	_old_unlocks = false
	for id in UnlockRules.lost_by_old_saves(CardDB.library.cards.values(), CardDB.rules):
		if not unlocked_cards.has(id):
			unlocked_cards.append(id)
	save_game()


func spare_count(card: CardData) -> int:
	return int(spares.get(String(card.id), 0))


## Adds (or with a negative amount uses up) spare copies. Saves nothing.
func change_spares(card: CardData, amount: int) -> void:
	var count := spare_count(card) + amount
	if count > 0:
		spares[String(card.id)] = count
	else:
		spares.erase(String(card.id))


## Whether gems can open this card at all: it has a price and is no deed card.
func can_buy(card: CardData) -> bool:
	return card.unlock_cost_gems > 0 and not UnlockRules.is_deed(card, CardDB.unlock_goals)


## Buys a card with a gem price; cards without one can only be found.
func try_unlock(card: CardData) -> bool:
	if not can_buy(card) or is_card_unlocked(card) or gems < card.unlock_cost_gems:
		return false
	gems -= card.unlock_cost_gems
	unlocked_cards.append(String(card.id))
	save_game()
	return true


## Opens a card for free (a locked find that survived its world). False if it was open already.
func unlock_card(card: CardData) -> bool:
	if owns(card):
		return false
	unlocked_cards.append(String(card.id))
	save_game()
	return true


func is_class_unlocked(player_class: PlayerClassData) -> bool:
	if ignore_locks and OS.is_debug_build():
		return true
	return player_class.unlocked_by == &"" or won_classes.has(String(player_class.unlocked_by))


## True the first time this class wins.
func record_class_win(class_id: StringName) -> bool:
	if won_classes.has(String(class_id)):
		return false
	won_classes.append(String(class_id))
	save_game()
	return true


## Unlocks, spares and decks of cards that left the game are dropped. Called once CardDB is loaded.
func drop_missing_cards() -> void:
	var exists := func(id: String) -> bool:
		var key := StringName(str(REPLACED_CARDS.get(id, id)))
		return CardDB.library.cards.has(key) or CardDB.library.player_skills.has(key)
	unlocked_cards = PackedStringArray(Array(unlocked_cards).filter(exists))
	for id: String in spares.keys():
		if not exists.call(id):
			spares.erase(id)
	for key: String in saved_decks:
		saved_decks[key] = PackedStringArray(Array(saved_decks[key]).filter(exists))
	for key: String in named_decks:
		for entry: Dictionary in named_decks[key]:
			entry["cards"] = Array(entry["cards"]).filter(exists)


## The class picked last, or the first unlocked one if that one is locked or gone.
func default_class() -> PlayerClassData:
	var last: PlayerClassData = CardDB.library.classes.get(StringName(last_class))
	if last != null and is_class_unlocked(last):
		return last
	for player_class in CardDB.all_classes():
		if is_class_unlocked(player_class):
			return player_class
	return null


## Menus never start on a locked class. Called once the classes are loaded.
func settle_last_class() -> void:
	var fallback := default_class()
	if fallback == null:
		return
	if last_class != "":
		last_class = String(fallback.id)
	var played: PlayerClassData = CardDB.library.classes.get(StringName(last_played))
	if played != null and not is_class_unlocked(played):
		last_played = String(fallback.id)


func owns_look(id: StringName) -> bool:
	var look: CardLook = CardDB.card_looks.get(id)
	if look == null:
		return false
	if ignore_locks and OS.is_debug_build():
		return true
	return look.unlocked_by_default or unlocked_looks.has(String(id))


## Null when the skill or look has no goal.
func goal_of(id: StringName) -> UnlockGoal:
	return CardDB.unlock_goals.get(id)


func progress_of(id: StringName) -> int:
	return int(goal_progress.get(String(id), 0))


## Player skills without a goal are open from the start.
func is_skill_unlocked(card: CardData) -> bool:
	if ignore_locks and OS.is_debug_build():
		return true
	var goal := goal_of(card.id)
	return goal == null or progress_of(card.id) >= goal.need


## Counts an event for every goal that waits for it. Returns the ids that just unlocked.
func add_goal_event(event: StringName, amount: int = 1) -> Array[StringName]:
	var unlocked: Array[StringName] = []
	var counted := false
	for id: StringName in CardDB.unlock_goals:
		var goal: UnlockGoal = CardDB.unlock_goals[id]
		if goal.event != event or amount <= 0 or progress_of(id) >= goal.need:
			continue
		counted = true
		goal_progress[String(id)] = mini(progress_of(id) + amount, goal.need)
		if progress_of(id) < goal.need:
			continue
		unlocked.append(id)
		if CardDB.card_looks.has(id) and not unlocked_looks.has(String(id)):
			unlocked_looks.append(String(id))
		if CardDB.library.cards.has(id) and not unlocked_cards.has(String(id)):
			unlocked_cards.append(String(id))
	if counted:
		save_game()
	return unlocked


## The two skills this class takes into a run: the Detonate first. A slot falls back to the class's
## default when nothing valid is picked for it.
func get_player_skills(player_class: PlayerClassData) -> Array[CardData]:
	var skills: Array[CardData] = []
	skills.assign(player_class.skills)
	for id: Variant in skill_choices.get(String(player_class.id), []):
		var card: CardData = CardDB.library.player_skills.get(StringName(REPLACED_CARDS.get(str(id), str(id))))
		if card != null and player_class.skill_pool.has(card) and is_skill_unlocked(card):
			skills[_skill_slot(card)] = card
	return skills


## Locked skills and skills of another class are ignored.
func set_player_skill(player_class: PlayerClassData, card: CardData) -> void:
	if not player_class.skill_pool.has(card) or not is_skill_unlocked(card):
		return
	var key := String(player_class.id)
	var picked: Array = skill_choices.get(key, ["", ""])
	picked[_skill_slot(card)] = String(card.id)
	skill_choices[key] = picked
	save_game()


func _skill_slot(card: CardData) -> int:
	return 0 if card.combo_type == CardData.ComboType.DETONATE else 1


## Stored even when not owned; CardLook.current() then keeps the class's own look.
func set_card_look(class_id: StringName, look_id: StringName) -> void:
	card_looks[String(class_id)] = String(look_id)
	save_game()


func add_gems(amount: int) -> void:
	gems += amount
	save_game()


## The deck to start a run with as this class. Extra copies of an older deck are replaced by cards
## of the starting deck; falls back to the whole starting deck if the saved one is missing or still
## not valid. A class with a hero or item limit keeps as much of the saved deck as it can. Saves nothing.
func get_deck(player_class: PlayerClassData) -> Array[CardData]:
	var deck := _cards_of(saved_decks.get(String(player_class.id), PackedStringArray()), player_class)
	if _is_limited(player_class) and not deck.is_empty() and CardDB.library.validate_deck(deck, player_class) != "":
		deck = _repaired(deck, player_class)
	if CardDB.library.validate_deck(deck, player_class) != "":
		var capped := _without_extra_copies(deck, player_class)
		var dropped := capped.size() < deck.size()
		deck = _with_own_cards(capped, player_class)
		if dropped:
			_fill_up(deck, player_class)
	if CardDB.library.validate_deck(deck, player_class) != "":
		deck = starting_deck(player_class)
	return deck


## A deck saved before the own cards of its class changed: extra copies go first, then cards of the
## starting deck, until the own cards fit in.
func _with_own_cards(deck: Array[CardData], player_class: PlayerClassData) -> Array[CardData]:
	var kept: Array[CardData] = []
	for card in _without_extra_copies(deck, player_class):
		if not player_class.own_cards.has(card):
			kept.append(card)
	var too_many := func() -> bool:
		return kept.size() + player_class.own_cards.size() > player_class.deck_size()
	for card in player_class.starting_deck:
		if too_many.call() and card.is_combat_card():
			kept.erase(card)
	return player_class.own_cards + kept


func _without_extra_copies(deck: Array[CardData], player_class: PlayerClassData) -> Array[CardData]:
	var kept: Array[CardData] = []
	for card in deck:
		if kept.count(card) < CardDB.library.max_copies(card, player_class):
			kept.append(card)
	return kept


func _is_limited(player_class: PlayerClassData) -> bool:
	return player_class.hero_limit > 0 or player_class.item_limit > 0


## A saved deck made valid for a class with a hero or item limit: its first heroes and items stay,
## then own cards, trimmed or filled up with the starting deck.
func _repaired(deck: Array[CardData], player_class: PlayerClassData) -> Array[CardData]:
	var fixed := _with_own_cards(_within_limits(deck, player_class), player_class)
	_trim(fixed, player_class)
	for card in player_class.starting_deck:
		var missing := ContentLibrary.is_hero(card) and ContentLibrary.hero_count(fixed) < player_class.hero_limit \
				or card.is_gear() and ContentLibrary.item_count(fixed) < player_class.item_limit
		if missing and not fixed.has(card):
			fixed.append(card)
			_trim(fixed, player_class)
	_fill_up(fixed, player_class)
	return fixed


func _within_limits(deck: Array[CardData], player_class: PlayerClassData) -> Array[CardData]:
	var kept: Array[CardData] = []
	for card in deck:
		if not ContentLibrary.over_limit(kept, card, player_class):
			kept.append(card)
	return kept


## Takes cards off the end, never own cards, heroes or limited items, until the deck is not too big.
func _trim(deck: Array[CardData], player_class: PlayerClassData) -> void:
	for i in range(deck.size() - 1, -1, -1):
		if deck.size() <= player_class.deck_size():
			return
		if not player_class.own_cards.has(deck[i]) and not ContentLibrary.is_hero(deck[i]) \
				and not (player_class.item_limit > 0 and deck[i].is_gear()):
			deck.remove_at(i)


## Fills the free places of a deck with cards of the starting deck, within the copy limits.
func _fill_up(deck: Array[CardData], player_class: PlayerClassData) -> void:
	for card in player_class.starting_deck:
		if deck.size() < player_class.deck_size() and deck.count(card) < CardDB.library.max_copies(card, player_class) \
				and not ContentLibrary.over_limit(deck, card, player_class):
			deck.append(card)


func starting_deck(player_class: PlayerClassData) -> Array[CardData]:
	var deck: Array[CardData] = []
	deck.assign(player_class.starting_deck)
	return deck


func set_deck(player_class: PlayerClassData, deck: Array[CardData]) -> void:
	var ids := PackedStringArray()
	for card in deck:
		if can_use_in_deck(card, player_class):
			ids.append(String(card.id))
	saved_decks[String(player_class.id)] = ids
	save_game()


## The cards of a list of ids that you may use now.
func _cards_of(ids: Variant, player_class: PlayerClassData) -> Array[CardData]:
	var deck: Array[CardData] = []
	for id: Variant in ids:
		var card := CardDB.get_card(StringName(REPLACED_CARDS.get(String(id), id)))
		if card != null and not card.shelved and card.fits_class(player_class.id) \
				and can_use_in_deck(card, player_class):
			deck.append(card)
	return deck


func decks_of(player_class: PlayerClassData) -> Array:
	return named_decks.get(String(player_class.id), [])


## Keeps a deck under a name, also an unfinished one; the same name is replaced.
func keep_deck(player_class: PlayerClassData, deck_name: String, deck: Array[CardData]) -> void:
	forget_deck(player_class, deck_name)
	var cards := deck.filter(can_use_in_deck.bind(player_class)) \
			.map(func(c: CardData) -> String: return String(c.id))
	named_decks[String(player_class.id)] = [{"name": deck_name, "cards": cards}] + decks_of(player_class)
	save_game()


func forget_deck(player_class: PlayerClassData, deck_name: String) -> void:
	named_decks[String(player_class.id)] = decks_of(player_class).filter(func(d: Dictionary) -> bool: return d["name"] != deck_name)
	save_game()


## The cards of a kept deck, with the own cards of the class as they are now and without extra
## copies or extra heroes and items (so it can be unfinished). The kept deck itself is not changed.
func kept_deck(player_class: PlayerClassData, deck_name: String) -> Array[CardData]:
	for entry: Dictionary in decks_of(player_class):
		if entry["name"] == deck_name:
			var deck := _within_limits(
					_without_extra_copies(_cards_of(entry["cards"], player_class), player_class), player_class)
			var own := deck.filter(func(c: CardData) -> bool: return player_class.own_cards.has(c)).size()
			if own != player_class.own_cards.size():
				deck = _with_own_cards(deck, player_class)
			if _is_limited(player_class):
				_trim(deck, player_class)
			return deck
	return []


## The ready-made decks of a class: {"name", "text" (how it plays), "cards": Array[CardData]
## without the own cards of the class}.
func ready_decks(player_class: PlayerClassData) -> Array:
	var list: Array = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(READY_DECKS_PATH))
	if not data is Array:
		push_warning("Ready decks are unreadable: %s" % READY_DECKS_PATH)
		return list
	for entry: Dictionary in data:
		if entry["class"] != String(player_class.id):
			continue
		var cards: Array[CardData] = []
		for id: String in entry["cards"]:
			var card := CardDB.get_card(StringName(id))
			if card != null:
				cards.append(card)
		list.append({"name": entry["name"], "text": entry["text"], "cards": cards})
	return list


## The whole ready-made deck, own cards included; empty without one of that name.
func ready_deck(player_class: PlayerClassData, deck_name: String) -> Array[CardData]:
	var deck: Array[CardData] = []
	for entry: Dictionary in ready_decks(player_class):
		if entry["name"] == deck_name:
			deck.assign(player_class.own_cards + entry["cards"])
	return deck


func set_last_class(player_class: PlayerClassData) -> void:
	last_class = String(player_class.id)
	save_game()


func set_battle_speed(speed: float) -> void:
	battle_speed = speed
	save_game()


func set_panel_place(id: String, place: Dictionary) -> void:
	panel_places[id] = place.duplicate()
	save_game()


func set_hand_sorting(choice: String, minimized: bool) -> void:
	hand_sort = choice
	sort_minimized = minimized
	save_game()


## Keeps the best result. Returns true when an older record was beaten; the first one ever
## is only stored.
func beat_record(key: String, value: int) -> bool:
	var old := int(records.get(key, 0))
	if value <= old:
		return false
	records[key] = value
	save_game()
	return old > 0


## True only the first time; saved at once.
func earn_achievement(id: StringName) -> bool:
	if achievements.has(String(id)):
		return false
	achievements.append(String(id))
	save_game()
	achievement_earned.emit(id)
	return true


## Nobody finished a run or the tutorial here yet: the first new game is the tutorial.
func is_first_game() -> bool:
	return runs_played == 0 and not tutorial_done


func record_run(victory: bool, floor_reached: int) -> void:
	runs_played += 1
	if victory:
		runs_won += 1
	best_floor = maxi(best_floor, floor_reached)
	save_game()


## The final boss a new run gets: the next one in the cycle after the last assigned, skipping
## the ones met in this round. Changes nothing. &"" without content.
func next_boss() -> StringName:
	var cycle: Array[StringName] = CardDB.FINAL_BOSSES
	var existing := CardDB.final_bosses()
	var start := cycle.find(last_boss)
	var fallback: StringName = &""
	for step in range(1, cycle.size() + 1):
		var id := cycle[(start + step) % cycle.size()]
		if id not in existing:
			continue
		if id not in met_bosses:
			return id
		if fallback == &"":
			fallback = id
	return fallback


## A run of the game has this final boss.
func assign_boss(id: StringName) -> void:
	if id == last_boss or CardDB.final_boss_encounter(id) == null:
		return
	last_boss = id
	save_game()


## The player entered the fight. Once all are met, a new round starts.
func meet_boss(id: StringName) -> void:
	if id in met_bosses or CardDB.final_boss_encounter(id) == null:
		return
	met_bosses.append(id)
	if CardDB.final_bosses().all(func(b: StringName) -> bool: return b in met_bosses):
		met_bosses.clear()
	save_game()


func note_start_relics(ids: Array[StringName]) -> void:
	last_start_relics.assign(ids)
	save_game()


## The boss unit for the main menu: of the saved run, otherwise of the next run. Changes
## nothing; null without content.
func menu_boss() -> UnitData:
	var encounter := CardDB.final_boss_encounter(RunSave.saved_boss())
	if encounter == null:
		encounter = CardDB.final_boss_encounter(next_boss())
	if encounter == null or encounter.enemies.is_empty() or encounter.enemies[0] == null:
		return null
	return encounter.enemies[0].unit


func has_seen_boss_skill(id: StringName) -> bool:
	return id in seen_boss_skills


func mark_boss_skill_seen(id: StringName) -> void:
	if has_seen_boss_skill(id):
		return
	seen_boss_skills.append(id)
	save_game()


## The secret recipes this class has found, across runs.
func recipe_book(class_id: StringName) -> RecipeBook:
	var key := String(class_id)
	if not _recipe_books.has(key):
		var data: Variant = _recipe_data.get(key, {})
		_recipe_books[key] = RecipeBook.new(CardDB.recipes_of(class_id), data if data is Dictionary else {}, save_game)
	# Headless runs keep the real book: the tests and the bot find recipes themselves.
	_recipe_books[key].all_open = reads_lock_choice and ignore_locks and OS.is_debug_build()
	return _recipe_books[key]


## The adventure of this save; its choices save themselves.
func adventure_progress() -> AdventureProgress:
	if _adventure_progress == null:
		_adventure_progress = AdventureProgress.new(AdventureStory.read(), adventure, save_game)
	return _adventure_progress


func save_game() -> void:
	for key: String in _recipe_books:
		_recipe_data[key] = (_recipe_books[key] as RecipeBook).to_json()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Could not write save file: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({
		"version": 5,
		"gems": gems,
		"unlocked_cards": Array(unlocked_cards),
		"spares": spares,
		"saved_decks": _decks_to_json(),
		"named_decks": named_decks,
		"card_looks": card_looks,
		"unlocked_looks": Array(unlocked_looks),
		"goal_progress": goal_progress,
		"skill_choices": skill_choices,
		"ignore_locks": _lock_choice,
		"last_class": last_class,
		"last_played": last_played,
		"player_name": player_name,
		"music_on": music_on,
		"music_volume": music_volume,
		"sfx_on": sfx_on,
		"sfx_volume": sfx_volume,
		"records": records,
		"battle_speed": battle_speed,
		"hand_sort": hand_sort,
		"sort_minimized": sort_minimized,
		"panel_places": panel_places,
		"tutorial_done": tutorial_done,
		"adventure": adventure,
		"achievements": Array(achievements),
		"runs_played": runs_played,
		"runs_won": runs_won,
		"best_floor": best_floor,
		"won_classes": Array(won_classes),
		"seen_boss_skills": seen_boss_skills.map(func(id: StringName) -> String: return String(id)),
		"recipe_books": _recipe_data,
		"last_boss": String(last_boss),
		"met_bosses": met_bosses.map(func(id: StringName) -> String: return String(id)),
		"last_start_relics": last_start_relics.map(func(id: StringName) -> String: return String(id)),
	}, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary:
		push_warning("Save file is unreadable, starting fresh.")
		return
	gems = int(data.get("gems", 0))
	unlocked_cards = PackedStringArray(data.get("unlocked_cards", []))
	_old_unlocks = int(data.get("version", 4)) < 5
	spares.clear()
	var saved_spares: Variant = data.get("spares", {})
	if saved_spares is Dictionary:
		for id: String in saved_spares:
			spares[id] = int(saved_spares[id])
	saved_decks.clear()
	var decks: Variant = data.get("saved_decks", {})
	if decks is Dictionary:
		for class_id: String in decks:
			saved_decks[class_id] = PackedStringArray(decks[class_id])
	named_decks.clear()
	var named: Variant = data.get("named_decks", {})
	if named is Dictionary:
		for class_id: String in named:
			named_decks[class_id] = named[class_id].filter(func(entry: Variant) -> bool:
				return entry is Dictionary and entry.get("name") is String and entry.get("cards") is Array)
	card_looks.clear()
	var looks: Variant = data.get("card_looks", {})
	if looks is Dictionary:
		for class_id: String in looks:
			card_looks[class_id] = String(looks[class_id])
	unlocked_looks = PackedStringArray(data.get("unlocked_looks", []))
	goal_progress.clear()
	var progress: Variant = data.get("goal_progress", {})
	if progress is Dictionary:
		for id: String in progress:
			goal_progress[id] = int(progress[id])
	skill_choices.clear()
	var choices: Variant = data.get("skill_choices", {})
	if choices is Dictionary:
		for class_id: String in choices:
			if choices[class_id] is Array:
				skill_choices[class_id] = choices[class_id]
	_lock_choice = bool(data.get("ignore_locks", true))
	ignore_locks = OS.is_debug_build() and (_lock_choice or not reads_lock_choice)
	last_class = String(data.get("last_class", ""))
	last_played = String(data.get("last_played", last_class))
	player_name = String(data.get("player_name", ""))
	music_on = bool(data.get("music_on", true))
	music_volume = clampf(float(data.get("music_volume", 0.5)), 0.0, 1.0)
	sfx_on = bool(data.get("sfx_on", true))
	sfx_volume = clampf(float(data.get("sfx_volume", 0.7)), 0.0, 1.0)
	records.clear()
	var saved_records: Variant = data.get("records", {})
	if saved_records is Dictionary:
		for key: String in saved_records:
			records[key] = int(saved_records[key])
	# Profiles before version 4 count damage five times as big.
	if int(data.get("version", 4)) < 4 and records.has("damage"):
		records["damage"] = roundi(records["damage"] / 5.0)
	battle_speed = float(data.get("battle_speed", 1.0))
	if battle_speed not in [1.0, 2.0, 4.0]:
		battle_speed = 1.0
	hand_sort = String(data.get("hand_sort", "element|-1|-1"))
	sort_minimized = bool(data.get("sort_minimized", false))
	var places: Variant = data.get("panel_places", {})
	panel_places = places if places is Dictionary else {}
	tutorial_done = bool(data.get("tutorial_done", false))
	var saved_adventure: Variant = data.get("adventure", {})
	adventure = saved_adventure if saved_adventure is Dictionary else {}
	_adventure_progress = null
	achievements = PackedStringArray(data.get("achievements", []))
	runs_played = int(data.get("runs_played", 0))
	runs_won = int(data.get("runs_won", 0))
	best_floor = int(data.get("best_floor", 0))
	won_classes = PackedStringArray(data.get("won_classes", []))
	# Ids that no longer exist are dropped; this loads before CardDB, so check the cycle list.
	var cycle: Array[StringName] = preload("res://scripts/autoload/card_db.gd").FINAL_BOSSES
	var saved_last := StringName(str(data.get("last_boss", "")))
	last_boss = saved_last if saved_last in cycle else &""
	met_bosses.clear()
	var saved_met: Variant = data.get("met_bosses", [])
	if saved_met is Array:
		for id: Variant in saved_met:
			var boss := StringName(str(id))
			if boss in cycle and boss not in met_bosses:
				met_bosses.append(boss)
	last_start_relics.clear()
	var saved_start: Variant = data.get("last_start_relics", [])
	if saved_start is Array:
		for id: Variant in saved_start:
			last_start_relics.append(StringName(str(id)))
	_recipe_books.clear()
	var books: Variant = data.get("recipe_books", {})
	_recipe_data = books if books is Dictionary else {}
	seen_boss_skills.clear()
	var saved_skills: Variant = data.get("seen_boss_skills", [])
	if saved_skills is Array:
		for id: Variant in saved_skills:
			if id is String:
				seen_boss_skills.append(StringName(id))
	settle_unlocks()


func _decks_to_json() -> Dictionary:
	var out := {}
	for class_id: String in saved_decks:
		out[class_id] = Array(saved_decks[class_id])
	return out
