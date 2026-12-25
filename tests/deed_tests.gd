extends RefCounted
## Deed cards: locked until the totals over all runs are reached, never sold for gems, never in a pack.

var t: Object
var _save: Node
var _db: Node
var _run: Node


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	_save = t.root.get_node("SaveManager")
	_db = t.root.get_node("CardDB")
	_run = t.root.get_node("RunState")
	var path: String = _save.SAVE_PATH
	var had_save := FileAccess.file_exists(path)
	var before := FileAccess.get_file_as_bytes(path) if had_save else PackedByteArray()
	var locks: bool = _save.ignore_locks
	var kept := [_save.unlocked_cards.duplicate(), _save.goal_progress.duplicate(), _save.gems]
	_save.ignore_locks = false
	_save.unlocked_cards = PackedStringArray()
	_save.goal_progress = {}
	_test_goals()
	_test_locked()
	_test_earned()
	_save.ignore_locks = locks
	_save.unlocked_cards = kept[0]
	_save.goal_progress = kept[1]
	_save.gems = kept[2]
	_run.new_unlocks.clear()
	if had_save:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _deeds() -> Array:
	return _db.all_cards().filter(func(c: CardData) -> bool: return UnlockRules.is_deed(c, _db.unlock_goals))


func _test_goals() -> void:
	var events := {}
	for card: CardData in _deeds():
		var goal: UnlockGoal = _save.goal_of(card.id)
		events[goal.event] = true
		t.check(not card.unlocked_by_default and goal.need > 0 and goal.text != "", "deed: %s starts locked, with a goal and a text" % card.id)
	t.check(_deeds().size() == 11 and events.size() == 11, "deed: eleven cards, each on its own total")


func _packed() -> Array:
	var found: Array = []
	_run.gold = 1000000
	for i in 300:
		found.append_array(_run.open_pack(&"cards"))
	return found


func _test_locked() -> void:
	_save.gems = 1000
	_run.start_run(_db.get_class_data(&"warrior"), 7)
	var pool: Array = _db.reward_pool()
	var packed := _packed()
	var david: PlayerClassData = _db.get_class_data(&"warrior")
	for card: CardData in _deeds():
		t.check(not pool.has(card) and not packed.has(card), "deed: %s is not offered while locked" % card.id)
		t.check(not _save.can_buy(card) and not _save.try_unlock(card) and not _save.can_use_in_deck(card, david),
				"deed: %s is not sold and not for a deck" % card.id)
	t.check(_save.gems == 1000, "deed: no gems taken")


func _test_earned() -> void:
	var card: CardData = _db.get_card(&"supernova_core")
	var need: int = _save.goal_of(card.id).need
	_run.start_run(_db.get_class_data(&"warrior"), 7)
	_run.new_unlocks.clear()
	t.check(_run.note_fight({"won": false, "damage": need - 1}).is_empty() and _save.progress_of(card.id) == need - 1,
			"deed: a lost fight counts too")
	_run.start_run(_db.get_class_data(&"warrior"), 8)
	t.check(_run.note_fight({"won": false, "damage": 5}) == [card.id] and _save.progress_of(card.id) == need,
			"deed: the total over two runs opens it")
	_save.load_game()
	_save.ignore_locks = false
	t.check(_save.unlocked_cards.has("supernova_core") and _db.reward_pool().has(card)
			and _save.can_use_in_deck(card, _run.player_class), "deed: once earned it is offered and fits a deck")
	_run.start_run(_db.get_class_data(&"warrior"), 9)
	t.check(not _packed().has(card), "deed: still in no pack")
	_save.goal_progress = {}
	t.check(_save.is_card_unlocked(card) and _db.reward_pool().has(card), "deed: a save that has the card keeps it")
