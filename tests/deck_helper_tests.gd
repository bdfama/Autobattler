extends RefCounted
## DeckHelper: the heroes, items and cards it offers. Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var save: Node
var db: Node
var warrior: PlayerClassData


func _init(p_tests) -> void:
	t = p_tests
	save = t.root.get_node("SaveManager")
	db = t.root.get_node("CardDB")
	warrior = db.library.classes[&"warrior"]


func run() -> void:
	# A fresh save in memory; nothing is written.
	var unlocked: Variant = save.unlocked_cards.duplicate()
	var ignored: bool = save.ignore_locks
	save.unlocked_cards.clear()
	save.ignore_locks = false
	_test_opposites()
	_test_choices()
	_test_cards()
	save.unlocked_cards = unlocked
	save.ignore_locks = ignored


func _test_opposites() -> void:
	for element: CardData.Element in CardData.ELEMENTS:
		var other := DeckHelper.opposite(element)
		t.check(other != element and DeckHelper.opposite(other) == element, "opposite of %d" % element)


func _test_choices() -> void:
	var heroes := DeckHelper.heroes(warrior)
	t.check(not heroes.is_empty() and heroes.all(ContentLibrary.is_hero), "heroes are hero cards")
	var every: Array = db.library.active_cards().filter(func(c: CardData) -> bool:
		return c.is_gear() and c.fits_class(warrior.id) and save.can_use_in_deck(c, warrior))
	for hero in heroes:
		var own := DeckHelper.items(warrior, hero, true)
		var rest := DeckHelper.items(warrior, hero, false)
		var both := own + rest
		t.check(both.size() == every.size() and every.all(func(c: CardData) -> bool: return both.count(c) == 1),
				"%s: every open item once" % hero.id)
		t.check(not own.is_empty() and own[0].element == hero.element, "%s: its element first" % hero.id)


## Per element every open card the deck builder shows, and enough of them to fill a deck.
func _test_cards() -> void:
	var slots := DeckHelper.slots(warrior)
	t.check(slots > 0 and slots + warrior.own_cards.size() + 2 == warrior.deck_size(), "%d starter cards" % slots)
	for element: CardData.Element in CardData.ELEMENTS:
		var offered := DeckHelper.cards(warrior, [element])
		var expected: Array = db.unlocked_cards().filter(func(c: CardData) -> bool:
			return c.is_castable() and c.element == element and c.fits_class(warrior.id) \
					and c.kind != CardData.Kind.CURSE and not c.is_totem() and not warrior.own_cards.has(c))
		for card: CardData in expected:
			t.check(card in offered, "%s is offered" % card.id)
		var room := 0
		for card in offered:
			t.check(card.element == element and save.can_use_in_deck(card, warrior), "%s: open and of the element" % card.id)
			room += db.library.max_copies(card, warrior)
		t.check(room >= slots, "element %d fills a deck (%d of %d)" % [element, room, slots])
	var every: Array[CardData.Element] = []
	every.assign(CardData.ELEMENTS)
	var all := DeckHelper.cards(warrior, every)
	t.check(all.all(func(c: CardData) -> bool: return all.count(c) == 1), "every card once")
