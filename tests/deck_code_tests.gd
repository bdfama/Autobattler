extends RefCounted
## Deck codes (DeckCode, DeckShare) and searching cards in the deck builder, the Player setup and a
## run. Part of tests/run_tests.gd.

var t: SceneTree
var _save: Node
var _db: Node


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_save = t.root.get_node("SaveManager")
	_db = t.root.get_node("CardDB")
	if _db.library.classes.is_empty():
		_db.reload()
	var path: String = _save.SAVE_PATH
	var backup := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var kept := {"saved_decks": _save.saved_decks.duplicate(), "named_decks": _save.named_decks.duplicate(true), "last_class": _save.last_class, "ignore_locks": _save.ignore_locks}
	_test_hashes()
	_test_round_trip()
	_test_bad_codes()
	_test_locked_cards()
	_test_copy_limits()
	_test_search()
	await _test_builder()
	await _test_setup()
	_test_free_mix()
	await _test_code_bar()
	await _test_shelf()
	if backup != "":
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
	else:
		DirAccess.remove_absolute(path)
	for key: String in kept:
		_save.set(key, kept[key])


func _ids(deck: Array) -> Array:
	var out := deck.map(func(c: CardData) -> String: return String(c.id))
	out.sort()
	return out


## A new card may never read as another one.
func _test_hashes() -> void:
	var seen := {}
	for id: StringName in _db.library.cards:
		var hash := DeckCode.card_hash(id)
		t.check(not seen.has(hash), "%s has its own number in deck codes, not that of %s" % [id, seen.get(hash, "")])
		seen[hash] = id


func _test_round_trip() -> void:
	for player: PlayerClassData in _db.all_classes():
		var deck: Array[CardData] = _save.starting_deck(player)
		var code := DeckCode.encode(deck, player)
		var made := DeckCode.decode("Look at this: %s !" % code, _db.library)
		t.check(made.get("player_class") == player and _ids(made["deck"]) == _ids(deck) and made["unknown"] == 0,
			"%s starter deck comes back from its code" % player.id)
		var turned: Array[CardData] = deck.duplicate()
		turned.reverse()
		t.check(DeckCode.encode(turned, player) == code, "the order of the cards does not change the code")
		var shared := DeckCode.share_text(deck, player)
		t.check(shared.ends_with(code) and _ids(DeckCode.decode(shared, _db.library)["deck"]) == _ids(deck), "the whole copied text can be pasted")


func _test_bad_codes() -> void:
	var player: PlayerClassData = _db.all_classes()[0]
	var code := DeckCode.encode(_save.starting_deck(player), player)
	for text: String in ["", "hello", "WISP-", "WISP-A", code.left(-3), code.left(8) + "x" + code.substr(9)]:
		t.check(DeckCode.decode(text, _db.library).is_empty(), "no deck from '%s'" % text)
	t.check(DeckShare.read("hello")["notice"] == DeckShare.NO_CODE and DeckShare.read(code.left(-3))["notice"].contains("damaged"), "it says what is wrong")


func _test_locked_cards() -> void:
	var player: PlayerClassData = _db.all_classes()[0]
	var locked: CardData = _db.get_card(&"leviathan_maw")
	var deck: Array[CardData] = _save.starting_deck(player)
	deck.append(locked)
	_save.ignore_locks = false
	var made := DeckShare.read(DeckCode.encode(deck, player))
	t.check(made["ok"] and not made["complete"] and not made["deck"].has(locked) and made["notice"].contains(locked.display_name),
		"a locked card stays out and is named")
	_save.ignore_locks = true
	t.check(DeckShare.read(DeckCode.encode(deck, player))["deck"].has(locked), "an open one comes along")


## One copy of the same Legendary and two of any other card in a built deck; older decks are trimmed.
func _test_copy_limits() -> void:
	_save.ignore_locks = true
	var rules: GameRules = _db.library.rules
	for player: PlayerClassData in _db.all_classes():
		var open: Array = _db.all_cards().filter(func(c: CardData) -> bool: return not c.shelved and c.is_castable() \
				and c.fits_class(player.id) and not player.own_cards.has(c))
		var legends := open.filter(func(c: CardData) -> bool: return c.rarity == CardData.Rarity.LEGENDARY)
		var detonate: CardData = open.filter(func(c: CardData) -> bool: return c.combo_type == CardData.ComboType.DETONATE \
				and c.rarity != CardData.Rarity.LEGENDARY)[0]
		var plain: CardData = open.filter(func(c: CardData) -> bool: return c.combo_type != CardData.ComboType.DETONATE \
				and c.rarity != CardData.Rarity.LEGENDARY)[0]
		for card: CardData in [plain, detonate]:
			t.check(_db.library.max_copies(card, player) == 2, "%s: two of %s" % [player.id, card.id])
			t.check(DeckGroups.refusal([card, card], player, card).contains("Max 2"), "%s: not a third" % player.id)
		t.check(DeckGroups.refusal([legends[0]], player, legends[1]) == "", "%s: different Legendaries go together" % player.id)
		var start: Array[CardData] = _save.starting_deck(player)
		t.check(_db.library.validate_deck(start, player) == "", "%s: the starting deck is within the limits" % player.id)
		for pair: Array in [[legends, "Legendary"]]:
			if pair[0].is_empty():
				continue
			var card: CardData = pair[0][0]
			var label := "%s %s" % [player.id, card.id]
			var deck := _only_cards(player)
			deck.erase(card)
			deck.resize(player.deck_size() - 2)
			deck.append_array([card, card])
			var why := "only 1 of the same %s card" % pair[1]
			t.check(_db.library.validate_deck(deck, player).contains(why), "%s: two are refused" % label)
			t.check(DeckGroups.limit(player, card) == 1 and DeckGroups.refusal([card], player, card).contains(why), "%s: and can't be added" % label)
			_save.set_deck(player, deck)
			var got: Array[CardData] = _save.get_deck(player)
			t.check(got.count(card) == 1 and got != start and _db.library.validate_deck(got, player) == "", "%s: an old deck is filled up" % label)
			_save.keep_deck(player, "Old", deck)
			var named: Array[CardData] = _save.kept_deck(player, "Old")
			t.check(named.count(card) == 1 and named.size() == deck.size() - 1 and _save.decks_of(player)[0]["cards"].size() == deck.size(),
					"%s: a kept deck loses the extra copy only when loaded" % label)
			var made := DeckCode.decode(DeckCode.encode(deck, player), _db.library)
			t.check(made["deck"].count(card) == 1 and made["extra"] == 1 and made["unknown"] == 0, "%s: a code leaves it out" % label)
	_save.saved_decks.clear()
	_save.named_decks.clear()


func _test_search() -> void:
	var fireball: CardData = _db.get_card(&"fireball")
	for text: String in ["", "fireb", "FIRE damage", "chain fire"]:
		t.check(DeckShare.matches(fireball, text), "Fireball is found with '%s'" % text)
	t.check(not DeckShare.matches(fireball, "fire heal"), "every word must fit")
	t.check(DeckShare.matches(_db.get_card(&"mosswarden"), "nature sentinel"), "heroes by type and class")


func _test_builder() -> void:
	var players: Array = _db.all_classes()
	_save.last_class = String(players[0].id)
	var builder: Control = load("res://scripts/screens/deck_builder_screen.gd").new()
	t.root.add_child(builder)
	builder._set_query("fireball")
	var shown: Array = builder._views.keys().filter(func(c: CardData) -> bool: return builder._views[c].visible)
	t.check(not shown.is_empty() and shown.all(func(c: CardData) -> bool: return DeckShare.matches(c, "fireball")), "the collection shows what you search")
	builder._set_query("")
	t.check(builder._views.keys().all(func(c: CardData) -> bool: return not builder._views[c].visible or c.fits_class(players[0].id)),
		"only cards this Player may use")
	builder.paste_code(DeckCode.encode(_save.starting_deck(players[1]), players[1]))
	t.check(builder.player_class == players[1] and _ids(builder.deck) == _ids(_save.starting_deck(players[1])), "a code of the other Player opens that deck")
	var before := _ids(builder.deck)
	builder.paste_code("nothing")
	t.check(_ids(builder.deck) == before, "a wrong code changes nothing")
	builder.free()
	await t.process_frame


func _test_setup() -> void:
	var players: Array = _db.all_classes()
	_save.last_class = String(players[0].id)
	var screen := PlayerSetupScreen.new()
	t.root.add_child(screen)
	screen.show_tab(PlayerSetupScreen.Tab.DECK)
	await t.process_frame
	screen._set_query("hero")
	screen._set_query("zzzz")
	t.check(screen._panel.find_child("Cards", true, false).get_child(0).get_child_count() == 0 and screen.shown_card == null, "nothing fits: an empty list")
	screen.paste_code(DeckCode.encode(_save.starting_deck(players[1]), players[1]))
	t.check(screen.notice.contains(players[1].display_name) and screen.player_class == players[0], "a deck of the other Player is refused here")
	screen.paste_code(DeckCode.encode(_save.starting_deck(players[0]), players[0]))
	t.check(screen.query == "" and _ids(_save.get_deck(players[0])) == _ids(_save.starting_deck(players[0])), "a whole deck is saved at once")
	screen.free()


## How many heroes, skills and cards is up to the player; only the size and the own cards are fixed.
func _test_free_mix() -> void:
	var run_state: Node = t.root.get_node("RunState")
	for player: PlayerClassData in _db.all_classes():
		var spells: Array[CardData] = _only_cards(player)
		t.check(_db.library.validate_deck(spells, player) == "", "%s: a deck of spells (with the heroes it needs) is fine" % player.id)
		var spare: CardData = _db.all_cards().filter(func(c: CardData) -> bool:
			return c.is_castable() and c.kind != CardData.Kind.CURSE and c.fits_class(player.id) and not spells.has(c))[0]
		t.check(DeckGroups.refusal(spells, player, spare).contains("full"), "but it is full")
		_save.set_deck(player, spells)
		t.check(_ids(_save.get_deck(player)) == _ids(spells), "it is kept")
		run_state.start_run(player, 3)
		t.check(run_state.draw_pile().size() == player.deck_size() - player.hero_limit - player.item_limit, "every card of it is drawn")
		while not run_state.next_pick().is_empty():
			t.check(not run_state.next_pick()["options"].is_empty(), "no empty choice at the start")
			run_state.take_pick(0)
		var many: Array[CardData] = player.own_cards.duplicate()
		for card: CardData in _db.all_cards():
			if not card.is_combat_card() and card.fits_class(player.id) and not card.is_totem() and many.size() < player.deck_size() \
					and not ContentLibrary.over_limit(many, card, player):
				many.append(card)
		t.check(many.size() < player.deck_size() or _db.library.validate_deck(many, player) == "", "only heroes and skills too")
	_save.saved_decks.clear()


func _only_cards(player: PlayerClassData) -> Array[CardData]:
	var deck: Array[CardData] = player.own_cards.duplicate()
	for card in player.starting_deck:
		if ContentLibrary.hero_count(deck) < player.hero_limit and ContentLibrary.is_hero(card) \
				or ContentLibrary.item_count(deck) < player.item_limit and card.is_gear():
			deck.append(card)
	for card: CardData in _db.all_cards():
		if card.is_castable() and card.min_act == 1 and card.kind != CardData.Kind.CURSE and card.fits_class(player.id) and not player.own_cards.has(card) \
				and deck.size() < player.deck_size():
			deck.append(card)
	return deck


func _test_code_bar() -> void:
	var player: PlayerClassData = _db.all_classes()[0]
	var deck: Array[CardData] = _save.starting_deck(player)
	var bar := DeckCodeBar.new().setup(deck, player, 432)
	t.root.add_child(bar)
	t.check(bar.field.text == DeckCode.encode(deck, player), "a full deck shows its code")
	var got: Array = []
	bar.pasted.connect(func(text: String) -> void: got.append(text))
	var code := DeckCode.encode(_only_cards(player), player)
	bar.field.text = code
	bar._on_text(code)
	await t.process_frame
	t.check(got == [code], "a pasted code is read at once")
	bar.free()
	bar = DeckCodeBar.new().setup(deck.slice(1), player, 432)
	t.check(bar.field.text == "" and (bar.find_child("CopyCode", true, false) as Button).disabled, "no code while the deck is not full")
	bar.free()


func _test_shelf() -> void:
	var player: PlayerClassData = _db.all_classes()[0]
	_save.named_decks.clear()
	var deck := _only_cards(player)
	var loaded: Array = []
	var box := Control.new()
	t.root.add_child(box)
	var shelf := DeckShelf.open(box, player, deck, func(cards: Array[CardData], _text: String) -> void: loaded.assign(cards))
	shelf._name.text = "Only spells"
	shelf._keep()
	shelf._keep()
	t.check(_save.decks_of(player).map(func(d: Dictionary) -> String: return d["name"]) == ["Deck 1", "Only spells"], "decks are kept, with or without a name")
	_save.named_decks = {}
	_save.load_game()
	t.check(_save.decks_of(player).size() == 2 and _ids(_save.kept_deck(player, "Only spells")) == _ids(deck), "and come back from the save file")
	shelf._fill()
	(shelf._list.get_child(1).find_child("Load", true, false) as Button).pressed.emit()
	t.check(_ids(loaded) == _ids(deck), "Load hands over the deck")
	_save.forget_deck(player, "Only spells")
	t.check(_save.decks_of(player).size() == 1, "a deck can be thrown away")
	box.free()
	await t.process_frame

