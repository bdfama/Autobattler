extends RefCounted
## Card rewards after a fight: the rating of the fight, found cards and locked finds.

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
	var player_file: String = _save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var locks: bool = _save.ignore_locks
	var unlocked: PackedStringArray = _save.unlocked_cards.duplicate()
	var chance: Array[float] = _db.rules.rating_locked_chance.duplicate()
	_save.ignore_locks = false
	_test_rating()
	for class_id: StringName in [&"warrior", &"mage"]:
		_save.unlocked_cards = PackedStringArray()
		_test_reward(class_id)
		_test_locked(class_id)
		_test_world(class_id)
	_test_own_locked()
	_test_resume()
	_db.rules.rating_locked_chance = chance
	_save.ignore_locks = locks
	_save.unlocked_cards = unlocked
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(player_file):
		DirAccess.remove_absolute(player_file)


func _start(class_id: StringName = &"warrior", seed_value: int = 11) -> void:
	_run.start_run(_db.get_class_data(class_id), seed_value)


## Wins the fight of the first node of `type` (or the last boss), with no pace when `turns` is 0.
func _win(type: MapNode.Type, turns: int = 0, seconds: float = 0.0) -> void:
	for node: MapNode in _run.map:
		if node.type == type and (type != MapNode.Type.BOSS or node.floor_index == _run.act_floors() - 1):
			_run.current_node = node.index
			break
	if turns > 0:
		_run.note_pace(turns, seconds)
	_run.finish_battle("player", PlayerHp.to_points(_run.hp))


func _rate(grade: ChestRating.Grade) -> void:
	_run.fight_rating = {"grade": grade}


## The cards in a reward that are new to you and not from your reserve.
func _found(cards: Array[CardData]) -> Array:
	return cards.filter(func(c: CardData) -> bool:
		return c.is_castable() and _run.find_instance(c) == null and not _run.reserve.has(c))


## Without upgrades of cards you own: the Mage starts with a locked Inferno.
func _locked(cards: Array[CardData]) -> Array:
	return cards.filter(func(c: CardData) -> bool: return _run.is_locked_find(c) and _run.find_instance(c) == null)


func _test_rating() -> void:
	_start()
	t.check(_run.fight_rating.is_empty() and _run.reward_grade() == ChestRating.Grade.C, "find: a new run has no rating")
	_win(MapNode.Type.FIGHT, 1, 10.0)
	t.check(_run.reward_grade() == ChestRating.Grade.S and _run.fight_rating["turns"] == 1, "find: a quick fight is rated")
	_win(MapNode.Type.FIGHT, 9, 900.0)
	t.check(_run.reward_grade() == ChestRating.Grade.C and _run.fight_rating["turns"] == 9, "find: each fight on its own")
	_win(MapNode.Type.FIGHT, 1, 10.0)
	_win(MapNode.Type.FIGHT)
	t.check(_run.fight_rating.is_empty() and _run.reward_grade() == ChestRating.Grade.C, "find: no stale rating")
	_win(MapNode.Type.BOSS, 1, 10.0)
	_rate(ChestRating.Grade.C)
	t.check(_run.reward_grade() == int(_run.boss_chest["grade"]), "find: a boss chest sets the class")


func _test_reward(class_id: StringName) -> void:
	_start(class_id)
	_db.rules.rating_locked_chance = [0.0, 0.0, 0.0, 0.0] as Array[float]
	var high := {ChestRating.Grade.C: 0, ChestRating.Grade.S: 0}
	_save.ignore_locks = true # A fresh save has no unlocked Epic or Legendary.
	for grade: ChestRating.Grade in [ChestRating.Grade.C, ChestRating.Grade.S]:
		var places: int = _db.rules.rating_found_cards[grade]
		var sound := true
		_rate(grade)
		for i in 300:
			var cards: Array[CardData] = _run.reward_cards(4)
			var unique := {}
			for card in cards:
				unique[card] = true
			var last := cards.slice(4 - places)
			sound = sound and cards.size() == 4 and unique.size() == 4 and _found(last).size() == places \
					and _locked(cards).is_empty()
			for card: CardData in last:
				if card.rarity in [CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY]:
					high[grade] += 1
		t.check(sound, "find: %s class %s: 4 different, found cards last, none locked at 0" % [class_id, ChestRating.letter(grade)])
	_save.ignore_locks = false
	# Per found place, so the second place of class S doesn't count double.
	t.check(high[ChestRating.Grade.S] / 2 > high[ChestRating.Grade.C] + 30,
			"find: %s S draws clearly more Epic and Legendary (%s)" % [class_id, high])


func _test_locked(class_id: StringName) -> void:
	_start(class_id)
	_db.rules.rating_locked_chance = [1.0, 1.0, 1.0, 1.0] as Array[float]
	_rate(ChestRating.Grade.S)
	var sound := true
	for i in 50:
		var locked := _locked(_run.reward_cards(4))
		sound = sound and locked.size() == 1 and locked[0].is_castable() and locked[0].fits_class(class_id) \
				and not locked[0].shelved and locked[0].in_reward_pool
	t.check(sound, "find: %s gets one locked card at chance 1" % class_id)
	var offered: Array = []
	for i in 40:
		var sections: Dictionary = _run.shop_offers()
		offered.append_array(sections["cards"] + sections["gear"] + _run.random_cards(6))
	_run.gold = 100000
	for i in 20:
		offered.append_array(_run.open_pack(&"cards"))
	t.check(not offered.is_empty() and not offered.any(_run.is_locked_find), "find: %s shops and packs stay unlocked" % class_id)


func _test_world(class_id: StringName) -> void:
	_start(class_id)
	_db.rules.rating_locked_chance = [1.0, 1.0, 1.0, 1.0] as Array[float]
	_win(MapNode.Type.FIGHT)
	var first: CardData = _locked(_run.reward_cards(4))[0]
	_run.acquire(first)
	_run.acquire(first)
	t.check(_run.found_cards == ([first] as Array[CardData]) and _run.is_locked_find(first), "find: %s recorded once" % class_id)
	_run.remove_card(_run.find_instance(first))
	_win(MapNode.Type.FIGHT)
	_win(MapNode.Type.ELITE)
	t.check(_run.found_cards.has(first) and _run.is_locked_find(first), "find: %s still locked inside the world" % class_id)
	_win(MapNode.Type.BOSS)
	t.check(not _run.is_locked_find(first) and _run.found_cards.is_empty() and _run.world_unlocks == ([first] as Array[CardData]),
			"find: %s the world's last boss unlocks it" % class_id)
	var second: CardData = _locked(_run.reward_cards(4))[0]
	_run.acquire(second)
	t.check(not _run.is_locked_find(second) and _run.found_cards.is_empty() and _run.world_unlocks.has(second),
			"find: %s from that boss's own reward at once" % class_id)
	_run.start_next_act()
	_win(MapNode.Type.FIGHT)
	t.check(_run.world_unlocks.is_empty(), "find: the list is gone after the next fight")
	var lost: CardData = _locked(_run.reward_cards(4))[0]
	_run.acquire(lost)
	_run.finish_battle("enemy", 0)
	t.check(_run.is_locked_find(lost), "find: %s nothing unlocked by a lost run" % class_id)
	_start(class_id)
	t.check(_run.found_cards.is_empty() and _run.world_unlocks.is_empty(), "find: a new run has no finds")
	t.check(not _save.unlock_card(first), "find: unlocking twice does nothing")


func _test_resume() -> void:
	var saves: GDScript = load("res://scripts/autoload/run_save.gd")
	var old_path: String = saves.file_path
	saves.file_path = "user://card_find_test_run.json"
	_save.unlocked_cards = PackedStringArray()
	_start()
	_db.rules.rating_locked_chance = [1.0, 1.0, 1.0, 1.0] as Array[float]
	_win(MapNode.Type.FIGHT, 2, 40.0)
	var card: CardData = _locked(_run.reward_cards(4))[0]
	_run.acquire(card)
	var rating: Dictionary = _run.fight_rating.duplicate()
	saves.checkpoint("map")
	_run.fight_rating = {}
	_run.found_cards.clear()
	t.check(saves.resume() == "map" and _run.fight_rating == rating and _run.found_cards == ([card] as Array[CardData]),
			"find: rating and finds survive the autosave")
	saves.clear()
	saves.file_path = old_path
	_run.owns_save = false


## The Mage's deck holds the locked Inferno: levelling it up is no find.
func _test_own_locked() -> void:
	_save.unlocked_cards = PackedStringArray()
	_start(&"mage")
	var inferno: CardData = _db.get_card(&"inferno")
	t.check(_run.is_locked_find(inferno) and (_run.find_instance(inferno) != null or _run.reserve.has(inferno)),
			"card find: the Mage brings a locked card")
	_run.acquire(inferno)
	_run.acquire(inferno)
	t.check(_run.found_cards.is_empty(), "card find: a card of your own deck is no find")
