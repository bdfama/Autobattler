extends RefCounted
## What is locked from the start, decks without locked cards, gem unlocks, finds that are bought
## and old saves that keep their cards.

var t: Object
var _save: Node
var _db: Node
var _run: Node
## Loaded late: CardFinds names the autoloads.
var _finds: GDScript


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	_save = t.root.get_node("SaveManager")
	_db = t.root.get_node("CardDB")
	_run = t.root.get_node("RunState")
	_finds = load("res://scripts/data/card_finds.gd")
	var path: String = _save.SAVE_PATH
	var had_save := FileAccess.file_exists(path)
	var before := FileAccess.get_file_as_bytes(path) if had_save else PackedByteArray()
	var locks: bool = _save.ignore_locks
	var kept := [_save.unlocked_cards.duplicate(), _save.saved_decks.duplicate(true), _save.named_decks.duplicate(true), _save.gems,
			_save.spares.duplicate()]
	_save.ignore_locks = false
	_save.unlocked_cards = PackedStringArray()
	_save.saved_decks = {}
	_save.named_decks = {}
	_test_rules()
	_test_decks()
	_test_gems()
	_test_hero_find()
	_test_spares()
	_test_trade()
	_test_old_save()
	_save.ignore_locks = locks
	_save.unlocked_cards = kept[0]
	_save.saved_decks = kept[1]
	_save.named_decks = kept[2]
	_save.gems = kept[3]
	_save.spares = kept[4]
	if had_save:
		FileAccess.open(path, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _card(id: StringName) -> CardData:
	return _db.get_card(id)


func _test_rules() -> void:
	var sound := true
	var heroes: Array = []
	for card: CardData in _db.all_cards():
		var open: bool = _save.is_card_unlocked(card)
		if not card.unlocked_by_default:
			sound = sound and not open
		elif card.is_totem() or card.is_gear() or card.kind == CardData.Kind.CURSE:
			sound = sound and open
		elif card.kind == CardData.Kind.HERO:
			if open:
				heroes.append(card.display_name)
		elif card.in_reward_pool:
			sound = sound and open == (card.rarity <= CardData.Rarity.UNCOMMON)
	heroes.sort()
	t.check(sound, "unlock: common and uncommon spells, items, skills and totems are open, rarer spells locked")
	t.check(heroes == ["Cryo-Frame", "Warbanner"], "unlock: the start heroes: %s" % [heroes])
	var david: PlayerClassData = _db.get_class_data(&"warrior")
	t.check(david.starting_deck.all(_save.is_card_unlocked), "unlock: David's starting deck is open")
	var mage: PlayerClassData = _db.get_class_data(&"mage")
	t.check(mage.starting_deck.all(_save.can_use_in_deck.bind(mage)), "unlock: a class may use its starting deck")


func _test_decks() -> void:
	var david: PlayerClassData = _db.get_class_data(&"warrior")
	var deck: Array[CardData] = _save.starting_deck(david)
	deck[deck.find(_card(&"wildspark"))] = _card(&"bloom_engine")
	t.check(_save.locked_cards_in(deck, david) == ([_card(&"bloom_engine")] as Array[CardData]), "unlock: the locked card is named")
	_save.set_deck(david, deck)
	t.check(not _save.saved_decks["warrior"].has("bloom_engine") and not _save.get_deck(david).has(_card(&"bloom_engine")),
			"unlock: a locked card is not saved in a deck")
	_save.keep_deck(david, "Locked", deck)
	t.check(not _save.decks_of(david)[0]["cards"].has("bloom_engine"), "unlock: nor in a named deck")
	_save.saved_decks = {}
	_save.named_decks = {}


func _test_gems() -> void:
	_save.gems = 100
	t.check(not _save.try_unlock(_card(&"bloom_engine")) and _save.gems == 100 and not _save.is_card_unlocked(_card(&"bloom_engine")),
			"unlock: a card without a gem price is not sold")
	t.check(_save.try_unlock(_card(&"inferno")) and _save.gems == 60, "unlock: a card with a price is")


## A locked hero bought in the shop is kept only if the world is survived.
func _test_hero_find() -> void:
	var hero := _card(&"bloom_engine")
	for survive: bool in [false, true]:
		_run.start_run(_db.get_class_data(&"warrior"), 7)
		_run.acquire(hero)
		t.check(_run.found_cards == ([hero] as Array[CardData]), "unlock: a bought hero is a find")
		if not survive:
			_run.finish_battle("enemy", 0)
		else:
			for node: MapNode in _run.map:
				if node.type == MapNode.Type.BOSS and node.floor_index == _run.act_floors() - 1:
					_run.current_node = node.index
			_run.finish_battle("player", PlayerHp.to_points(_run.hp))
		t.check(_save.is_card_unlocked(hero) == survive, "unlock: hero open after surviving: %s" % survive)


func _beat_world() -> void:
	for node: MapNode in _run.map:
		if node.type == MapNode.Type.BOSS and node.floor_index == _run.act_floors() - 1:
			_run.current_node = node.index
	_run.finish_battle("player", PlayerHp.to_points(_run.hp))


func _test_spares() -> void:
	var david: PlayerClassData = _db.get_class_data(&"warrior")
	var spell: CardData = _db.reward_pool().filter(func(c: CardData) -> bool:
		return c.is_castable() and c.fits_class(&"warrior") and _save.owns(c) and not david.starting_deck.has(c))[0]
	_save.spares = {}
	for survive: bool in [false, true]:
		_run.start_run(david, 7)
		_run.acquire(spell)
		_run.acquire(spell)
		_run.acquire(david.own_cards[0])
		t.check(_save.spares.is_empty(), "spares: none before the world is survived")
		if survive:
			_beat_world()
		else:
			_run.finish_battle("enemy", 0)
		t.check(_save.spares == ({String(spell.id): 1} if survive else {}), "spares: one per card per world: %s" % [_save.spares])
	_run.acquire(spell)
	t.check(_save.spare_count(spell) == 1, "spares: the boss's own reward belongs to that world")
	_run.start_next_act()
	_run.acquire(spell)
	_beat_world()
	_save.load_game()
	_save.ignore_locks = false
	t.check(_save.spare_count(spell) == 2, "spares: another one in the next world, kept in the save")


func _test_trade() -> void:
	var common := _card(&"fire_attack")
	var legend: CardData = _db.all_cards().filter(func(c: CardData) -> bool:
		return c.is_castable() and c.rarity == CardData.Rarity.LEGENDARY and c.fits_class(&"warrior"))[0]
	var epic := _card(&"inferno")
	_save.unlocked_cards = PackedStringArray()
	_save.spares = {String(common.id): 2, String(epic.id): 1}
	var three: Array[CardData] = [common, common, common]
	t.check(_finds.trade(three) == null and _save.spare_count(common) == 2, "trade: not more copies than you have")
	three = [common, epic, common]
	var pool: Array = _finds.trade_pool(three)
	t.check(not pool.is_empty() and pool.all(func(c: CardData) -> bool:
		return c.rarity == epic.rarity and not _save.owns(c) and c.fits_class(&"warrior") and not c.is_gear() \
				and not UnlockRules.is_deed(c, _db.unlock_goals)), "trade: the highest rarity counts")
	var got: CardData = _finds.trade(three)
	t.check(got in pool and _save.owns(got) and _save.spares.is_empty(), "trade: a new card for three spares")
	_save.spares = {String(legend.id): 3}
	three = [legend, legend, legend]
	for card: CardData in _db.all_cards():
		if card.rarity == CardData.Rarity.LEGENDARY:
			_save.unlock_card(card)
	pool = _finds.trade_pool(three)
	t.check(not pool.is_empty() and pool[0].rarity == CardData.Rarity.EPIC, "trade: a rarity you have all of goes one lower")
	for card: CardData in _db.all_cards():
		_save.unlock_card(card)
	t.check(_finds.trade(three) == null and _save.spare_count(legend) == 3, "trade: refused with nothing new, nothing used")


func _test_old_save() -> void:
	var file := FileAccess.open(_save.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 4, "unlocked_cards": ["inferno"], "ignore_locks": false}))
	file.close()
	_save.load_game()
	_save.ignore_locks = false
	var had: Array = _db.all_cards().filter(func(c: CardData) -> bool: return c.unlocked_by_default)
	t.check(had.all(_save.is_card_unlocked) and _save.is_card_unlocked(_card(&"inferno")), "unlock: an old save keeps what it had")
	t.check(_save.spares.is_empty(), "spares: an old save has none")
	t.check(not _save.is_card_unlocked(_card(&"void_avatar")), "unlock: and gets nothing it did not have")
	var count: int = _save.unlocked_cards.size()
	_save.load_game()
	_save.ignore_locks = false
	t.check(_save.unlocked_cards.size() == count, "unlock: granted once")
	_save.unlocked_cards = PackedStringArray()
	_save.save_game()
	_save.load_game()
	_save.ignore_locks = false
	t.check(not _save.is_card_unlocked(_card(&"bloom_engine")), "unlock: a new save grants nothing")
