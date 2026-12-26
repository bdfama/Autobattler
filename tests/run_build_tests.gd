extends RefCounted
## The start relic and its rerolls, relic prices, the Epics after a boss and the shop that fits your build.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var state: Node
var save: Node
var db: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	save = t.root.get_node("SaveManager")
	db = t.root.get_node("CardDB")


func run() -> void:
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var last: Array = save.last_start_relics.duplicate()
	save.last_start_relics.clear()
	db.rules.start_relic_enabled = true
	_test_start_options()
	_test_take()
	_test_save()
	_test_rerolls()
	_test_strong_relics()
	_test_prices()
	_test_build()
	_test_shop_fits()
	_test_boss_epic_fits()
	_test_merged_hero()
	db.rules.start_relic_enabled = false
	save.last_start_relics.assign(last)
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)


func _start(class_id: StringName = &"warrior", p_seed: int = 5) -> void:
	state.start_run(db.get_class_data(class_id), p_seed)


func _neutral(r: RelicData) -> bool:
	return r.element == CardData.Element.NEUTRAL


func _modest(r: RelicData) -> bool:
	return r.rarity == CardData.Rarity.COMMON or r.rarity == CardData.Rarity.UNCOMMON


func _test_rerolls() -> void:
	var saves: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saves.file_path
	saves.file_path = "user://run_build_test.json"
	for class_id: StringName in [&"warrior", &"mage"]:
		_start(class_id)
		var seen: Array = state.next_pick()["options"].duplicate()
		var left: Array = [state.start_relic_rerolls_left()]
		var bad := 0
		for i in 2:
			bad += int(not state.reroll_start_relics())
			var options: Array = state.next_pick()["options"]
			bad += int(options.size() != 3 or not options.all(_modest) or options.any(seen.has))
			bad += int(not options.all(func(r: RelicData) -> bool:
					return state.start_relic_cards(r).size() == (0 if _neutral(r) else 2)))
			seen.append_array(options)
			left.append(state.start_relic_rerolls_left())
		saves.checkpoint("map")
		var kept: Array = state.next_pick()["options"].duplicate()
		state.pending_picks.clear()
		t.check(saves.resume() == "map" and state.next_pick()["options"] == kept and state.start_relic_rerolls_left() == 3,
				"%s: rerolls are saved" % class_id)
		for i in 3:
			var before: Array = state.next_pick()["options"].duplicate()
			bad += int(not state.reroll_start_relics())
			var options: Array = state.next_pick()["options"]
			bad += int(not options.all(_modest) or options.any(before.has))
			left.append(state.start_relic_rerolls_left())
		var last: Array = state.next_pick()["options"].duplicate()
		t.check(bad == 0 and left == [5, 4, 3, 2, 1, 0], "%s: five rerolls with other relics: %d bad, %s" % [class_id, bad, left])
		t.check(not state.reroll_start_relics() and state.next_pick()["options"] == last, "%s: then no more" % class_id)
		state.take_pick(0)
		t.check(state.start_relic_rerolls_left() == 0 and not state.reroll_start_relics(), "%s: none without the pick" % class_id)
	saves.clear()
	saves.file_path = file
	state.owns_save = false


## The strong relics come from shops and bosses: in the normal pool once your run can use them.
func _test_strong_relics() -> void:
	var missing: Array = []
	for id: String in preload("res://tests/start_relic_tests.gd").STRONG:
		var relic: RelicData = db.library.relics[StringName(id)]
		_start()
		for card: CardData in db.library.cards.values():
			if card.kind == CardData.Kind.HERO and not card.is_totem() and card.id in [&"wildspark", &"cryo_frame"]:
				state.acquire(card)
			elif card.is_castable() and card.element == relic.element and state.deck.size() < 40:
				state.acquire(card)
		if not state._relic_pool().has(relic):
			missing.append(id)
	t.check(missing.is_empty(), "strong relics in shop and chest: missing %s" % [missing])


func _test_start_options() -> void:
	var bad := {}
	for class_id: StringName in [&"warrior", &"mage"]:
		for p_seed in range(1, 31):
			_start(class_id, p_seed)
			var pick: Dictionary = state.next_pick()
			var options: Array = pick.get("options", [])
			if pick.get("kind") != &"relic" or pick.get("why") != &"start" or options.size() != 3:
				bad["pick"] = p_seed
				continue
			if not options.all(func(r: RelicData) -> bool: return _modest(r) and state._relic_pool().has(r)):
				bad["flags"] = p_seed
			if not options.any(_neutral) or options.all(_neutral):
				bad["mix"] = p_seed
			for relic: RelicData in options:
				var cards: Array[CardData] = state.start_relic_cards(relic)
				if cards.size() != (0 if _neutral(relic) else 2) or not cards.all(func(c: CardData) -> bool:
						return c.is_castable() and c.element == relic.element and c.rarity == CardData.Rarity.COMMON):
					bad["cards"] = "%s %s" % [relic.id, p_seed]
	t.check(bad.is_empty(), "start relic: three modest ones, with and without element: %s" % [bad])
	_start()
	var first: Array = state.next_pick()["options"].duplicate()
	_start()
	t.check(state.next_pick()["options"] == first and save.last_start_relics.is_empty(),
			"start relic: from the seed, and a headless run remembers nothing")
	save.last_start_relics.assign(first.map(func(r: RelicData) -> StringName: return r.id))
	_start()
	t.check(state.next_pick()["options"].all(func(r: RelicData) -> bool: return not first.has(r)),
			"start relic: not those of the previous run")
	save.last_start_relics.clear()


func _test_take() -> void:
	var missed := 0
	var tried := 0
	for p_seed in range(1, 41):
		_start(&"mage", p_seed)
		var options: Array = state.next_pick()["options"]
		var index: int = range(3).filter(func(i: int) -> bool: return not _neutral(options[i]))[0]
		var relic: RelicData = options[index]
		var cards: Array[CardData] = state.start_relic_cards(relic)
		var owned: int = state.deck.size()
		var skipped: bool = state.skip_pick()
		var said: String = state.take_pick(index)
		var has_hero: bool = state.reserve.any(func(c: CardData) -> bool:
				return c.kind == CardData.Kind.HERO and c.element == relic.element)
		var heroes: Array = state.next_pick()["options"]
		if has_hero:
			tried += 1
			missed += int(not heroes.any(func(c: CardData) -> bool: return c.element == relic.element))
		if p_seed == 1:
			t.check(not skipped and said != "" and state.relics.size() == 1 and state.relics[0] == relic
					and state.deck.size() == owned + 2
					and cards.all(func(c: CardData) -> bool: return state.find_instance(c) != null),
					"start relic: you get it and its two cards, no skipping")
			t.check(state.next_pick()["kind"] == &"deck_hero" and heroes.size() == 3, "start relic: then the hero")
	t.check(tried > 0 and missed == 0, "start relic: a hero of its element is offered (%d of %d missed)" % [missed, tried])


func _test_save() -> void:
	var saves: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saves.file_path
	saves.file_path = "user://run_build_test.json"
	_start()
	saves.checkpoint("map") # Before the options are rolled.
	var options: Array = state.next_pick()["options"].duplicate()
	var cards: Array = options.map(func(r: RelicData) -> Array: return state.start_relic_cards(r))
	saves.checkpoint("map")
	state.pending_picks.clear()
	t.check(saves.resume() == "map" and state.next_pick()["options"] == options
			and options.map(func(r: RelicData) -> Array: return state.start_relic_cards(r)) == cards,
			"start relic: a waiting pick is saved with its cards")
	saves.clear()
	saves.file_path = file
	state.owns_save = false


func _test_prices() -> void:
	_start()
	var prices := {CardData.Rarity.COMMON: 50, CardData.Rarity.UNCOMMON: 50, CardData.Rarity.RARE: 80,
			CardData.Rarity.EPIC: 120, CardData.Rarity.LEGENDARY: 150}
	for rarity: CardData.Rarity in prices:
		var relic := RelicData.new()
		relic.rarity = rarity
		t.check(state.relic_price(relic) == prices[rarity], "relic price of rarity %d" % rarity)


## A run that leans on Fire and Water.
func _lean() -> void:
	_start()
	state.deck.clear()
	state.reserve.clear()
	for element: CardData.Element in [CardData.Element.FIRE, CardData.Element.WATER]:
		var relic := RelicData.new()
		relic.id = StringName("lean_%d" % element)
		relic.element = element
		state.relics.append(relic)


func _test_build() -> void:
	_start()
	state.deck.clear()
	t.check(state.build_elements().is_empty(), "build: nothing to lean on")
	_lean()
	var earth := RelicData.new()
	earth.element = CardData.Element.EARTH
	var spell := CardData.new()
	spell.element = CardData.Element.FIRE
	t.check(state.build_elements().size() == 2 and state.fits_build(spell) and not state.fits_build(earth)
			and not state.fits_build(RelicData.new()), "build: two elements, and what goes with them")
	spell.element = CardData.Element.NEUTRAL
	t.check(not state.fits_build(spell), "build: a neutral card fits nothing")
	var hero: CardData = db.all_cards().filter(func(c: CardData) -> bool:
			return c.kind == CardData.Kind.HERO and not c.is_totem() and c.element == CardData.Element.EARTH)[0]
	state.deck.append(CardInstance.new(hero))
	var for_class := ClassStatRelicEffect.new()
	for_class.unit_class = hero.unit.unit_class
	var relic := RelicData.new()
	relic.effects.append(for_class)
	t.check(state.fits_build(relic), "build: a neutral relic for your hero's class fits")


func _test_shop_fits() -> void:
	var short_cards := 0
	var short_relics := 0
	var first := 0
	for p_seed in range(1, 41):
		_lean()
		state.rng.seed = p_seed
		var offers: Dictionary = state.shop_offers()
		var relics: Array[RelicData] = state.shop_relics()
		for attempt in 2: # The second time as after a reroll.
			short_cards += int(offers["cards"].filter(state.fits_build).size() < ceili(state.rules.shop_cards / 2.0))
			if attempt == 0: # A reroll never brings back what was shown, also when nothing else fits.
				short_relics += int(relics.filter(state.fits_build).size() < ceili(state.rules.shop_relics / 2.0))
			first += int(state.fits_build(offers["cards"][0]) and not state.fits_build(offers["cards"][1]))
			var shown: Array[CardData] = []
			shown.assign(offers["cards"])
			offers = state.shop_offers(shown)
			relics = state.shop_relics(relics)
	t.check(short_cards == 0 and short_relics == 0, "shop: half fits your build (%d, %d short)" % [short_cards, short_relics])
	t.check(first > 0 and first < 70, "shop: the fitting one is not always first (%d)" % first)


func _test_boss_epic_fits() -> void:
	var missed := 0
	for p_seed in range(1, 21):
		_lean()
		state.rng.seed = p_seed
		var fitting: bool = state._relic_pool().any(func(r: RelicData) -> bool:
				return r.rarity == CardData.Rarity.EPIC and state.fits_build(r))
		var offered: Array[RelicData] = state.chest_relics()
		missed += int(fitting and not offered.any(state.fits_build))
	t.check(missed == 0, "boss: one of the Epics fits your build (%d missed)" % missed)


## A merged hero counts for no element; relics that need one show from then on.
func _test_merged_hero() -> void:
	_start()
	state.deck.clear()
	state.relics.clear()
	var pool: Array = db.all_cards().filter(func(c: CardData) -> bool:
			return c.kind == CardData.Kind.HERO and not c.is_totem() and c.element == CardData.Element.EARTH)
	var hero := CardInstance.new(pool[0])
	state.deck.append(hero)
	var others: Array = db.all_relics().filter(func(r: RelicData) -> bool: return not _needs_merged(r))
	var none: Array[RelicData] = []
	var before: Array[RelicData] = state.shop_relics(none, none, others)
	t.check(before.is_empty() and state.build_elements() == [CardData.Element.EARTH], "merged: none offered before a merge")
	hero.part = pool[0]
	var after: Array[RelicData] = state.shop_relics(none, none, others)
	t.check(not after.is_empty() and after.all(state.fits_build), "merged: its relics show in the shop and fit")
	t.check(state.build_elements().is_empty(), "merged: the hero counts for no element")


func _needs_merged(relic: RelicData) -> bool:
	return relic.effects.any(func(e: RelicEffect) -> bool: return e is RuleRelicEffect and e.needs == "merged")
