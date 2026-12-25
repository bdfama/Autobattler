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
	var kept := {"saved_decks": _save.saved_decks.duplicate(), "last_class": _save.last_class, "ignore_locks": _save.ignore_locks}
	_test_hashes()
	_test_round_trip()
	_test_bad_codes()
	_test_locked_cards()
	_test_search()
	await _test_builder()
	await _test_setup()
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
