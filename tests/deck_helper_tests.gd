extends RefCounted
## DeckHelper: hero, item and element choices give a valid deck. Part of tests/run_tests.gd.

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
	_test_decks()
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


func _test_decks() -> void:
	var choices: Array = [CardData.ELEMENTS.duplicate()]
	for i in CardData.ELEMENTS.size():
		choices.append([CardData.ELEMENTS[i]])
		for j in range(i + 1, CardData.ELEMENTS.size()):
			choices.append([CardData.ELEMENTS[i], CardData.ELEMENTS[j]])
	for hero in DeckHelper.heroes(warrior):
		var item: CardData = DeckHelper.items(warrior, hero, true)[0]
		for choice: Array in choices:
			var elements: Array[CardData.Element] = []
			elements.assign(choice)
			_check_deck(hero, item, elements)


func _check_deck(hero: CardData, item: CardData, elements: Array[CardData.Element]) -> void:
	var what := "%s %s" % [hero.id, elements]
	var deck := DeckHelper.build(warrior, hero, item, elements)
	var problem: String = db.library.validate_deck(deck, warrior)
	t.check(problem == "", "%s: %s" % [what, problem])
	t.check(deck == DeckHelper.build(warrior, hero, item, elements), "%s: same input, same deck" % what)
	t.check(deck.filter(func(c: CardData) -> bool: return c.is_gear()) == [item] and deck.has(hero),
			"%s: the hero and exactly its item" % what)
	t.check(deck.all(func(c: CardData) -> bool: return save.can_use_in_deck(c, warrior) and not c.shelved \
			and c.kind != CardData.Kind.CURSE and not c.is_totem()), "%s: only open cards" % what)
	var filled := deck.slice(warrior.own_cards.size() + 2)
	var shares: Array = elements.map(func(e: CardData.Element) -> int:
		return filled.filter(func(c: CardData) -> bool: return c.element == e).size())
	t.check(filled.all(func(c: CardData) -> bool: return c.element in elements)
			and shares.max() - shares.min() <= 1, "%s: equal shares of the chosen elements %s" % [what, shares])
	var count := func(test: Callable) -> int: return filled.filter(test).size()
	var open: Array = db.library.active_cards().filter(func(c: CardData) -> bool:
		return c.is_castable() and c.in_reward_pool and c.element in elements and c.fits_class(warrior.id) \
				and save.can_use_in_deck(c, warrior))
	# Mostly damage, unless an element has given all its plain damage cards.
	if count.call(_damages) * 2 <= filled.size():
		var short := elements.any(func(element: CardData.Element) -> bool:
			return open.filter(func(c: CardData) -> bool:
				return c.element == element and _damages(c) and not _heals(c) \
						and c.combo_type == CardData.ComboType.CHAIN) \
					.all(func(c: CardData) -> bool: return deck.count(c) == db.library.max_copies(c, warrior)))
		t.check(short, "%s: mostly damage (%d of %d)" % [what, count.call(_damages), filled.size()])
	var bridges: int = count.call(func(c: CardData) -> bool: return c.combo_type == CardData.ComboType.BRIDGE)
	var open_bridge := open.any(func(c: CardData) -> bool: return c.combo_type == CardData.ComboType.BRIDGE)
	var quota := roundi(filled.size() / 4.0)
	t.check(bridges <= quota + 1 and (bridges >= 1 or not open_bridge),
			"%s: about 1 in 4 a Bridge (%d)" % [what, bridges])
	var detonates: int = count.call(func(c: CardData) -> bool: return c.combo_type == CardData.ComboType.DETONATE)
	var heals: int = count.call(_heals)
	var expensive: int = count.call(func(c: CardData) -> bool: return c.cost >= 3)
	t.check(detonates <= 1 and expensive <= 1 and heals <= filled.size() / 5,
			"%s: %d Detonate, %d of cost 3, %d healing" % [what, detonates, expensive, heals])


func _damages(card: CardData) -> bool:
	return card.effects.any(func(e: Effect) -> bool:
		if not e.targets_enemies():
			return false
		if e is ApplyStatusEffect:
			return e.status in [BattleUnit.Status.BURN, BattleUnit.Status.POISON]
		return e is DamageEffect or e is CountDamageEffect)


func _heals(card: CardData) -> bool:
	return card.spell_group == CardData.SpellGroup.HEALING \
			or card.effects.any(func(e: Effect) -> bool: return e is HealEffect or e is ReviveEffect)
