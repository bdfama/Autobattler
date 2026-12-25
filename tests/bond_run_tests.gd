extends RefCounted
## Hearts in the run: campfire talk, the bond card, merging, saves and the bond texts.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var state: Node
var save: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	save = t.root.get_node("SaveManager")


func run() -> void:
	var rules: GameRules = t.root.get_node("CardDB").rules
	var hearts := rules.hearts_enabled
	var lib_hearts: bool = t.lib.rules.hearts_enabled
	rules.hearts_enabled = true
	t.lib.rules.hearts_enabled = true
	_test_content()
	_test_friendship()
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	save.seen_chats.clear()
	_test_chats()
	_test_love()
	_test_fights()
	_test_bond_card()
	_test_merge()
	_test_saves()
	_test_switched_off()
	rules.hearts_enabled = hearts
	t.lib.rules.hearts_enabled = lib_hearts
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	else:
		DirAccess.remove_absolute(player_file)
	save.load_game()


## The flag off: nothing of the hearts works, the saved values stay.
func _test_switched_off() -> void:
	var heroes := _camp()
	heroes[0].bond = BondData.CLOSE
	heroes[1].bond = BondData.LOVE
	state.place_hero(heroes[1], Vector2i(3, 8))
	state.rules.hearts_enabled = false
	t.lib.rules.hearts_enabled = false
	t.check(not state.can_talk(heroes[0]) and state.start_talk(heroes[0]).is_empty() and state.answer_talk(heroes[0], 0).is_empty(), "off: no talk")
	t.check(state.beloved() == null and state.bond_card() == null, "off: no love, no card")
	state._grow_bonds()
	t.check(state.last_bond_gains.is_empty() and heroes[0].bond == BondData.CLOSE and heroes[1].bond == BondData.LOVE, "off: hearts stay as they are")
	var sim: BattleSim = t._sim([{"card": heroes[1], "cell": Vector2i(3, 7)}], "imp_legion")
	var plain: BattleSim = t._sim([{"card": CardInstance.new(heroes[1].data), "cell": Vector2i(3, 7)}], "imp_legion")
	t.check(sim.bond_rules == null and not sim.bond_ready() and sim.units[0].mana == plain.units[0].mana, "off: nothing in a fight")
	state.rules.hearts_enabled = true
	t.lib.rules.hearts_enabled = true
	t.check(state.beloved() == heroes[1], "on again: the love is back")


func _test_content() -> void:
	var files := DirAccess.get_files_at(BondData.FOLDER)
	t.check(files.size() >= 9, "bond files exist")
	for file in files:
		var bond := load(BondData.FOLDER.path_join(file.trim_suffix(".remap"))) as BondData
		var name := file.get_basename()
		t.check(bond != null and String(bond.id) == name and t.lib.units.has(bond.id), "%s: id matches a unit" % name)
		t.check(bond.chats.size() == 3, "%s: 3 chats" % name)
		for chat: Dictionary in bond.chats:
			var answers: Array = chat.get("answers", [])
			var replies: Array = chat.get("replies", [])
			t.check(answers.size() == 3 and replies.size() == 3, "%s: 3 answers and replies" % name)
			t.check(_fits(chat.get("line", ""), 14), "%s: line length: %s" % [name, chat.get("line")])
			for answer: String in answers:
				t.check(_fits(answer, 8), "%s: answer length: %s" % [name, answer])
			for reply: String in replies:
				t.check(reply.strip_edges() != "", "%s: empty reply" % name)
		t.check(_fits(bond.love_line, 14) and _fits(bond.love_answer, 8), "%s: love scene length" % name)
		t.check(bond.love_reply != "" and bond.skill_name != "" and bond.description != "", "%s: no empty text" % name)
		var text := bond.describe(20.0)
		t.check(not text.contains("{") and not text.contains("}"), "%s: placeholders filled: %s" % [name, text])


## Bloom Engine becomes a best friend: no love scene, the same skill.
func _test_friendship() -> void:
	var bond := BondData.by_id(&"bloom_engine")
	t.check(not bond.romance and not (bond.love_line + bond.love_answer + bond.love_reply).to_lower().contains("love"), "only friends")


func _fits(text: String, words: int) -> bool:
	return text.strip_edges() != "" and text.split(" ", false).size() <= words


## A new run at a campfire with these heroes in the deck.
func _camp(ids: Array = ["aegis_01", "pyroclast"], seed_value: int = 7) -> Array[CardInstance]:
	state.start_run(t.lib.classes[&"warrior"], seed_value)
	state.board.clear()
	state.deck.clear()
	var heroes: Array[CardInstance] = []
	for id: String in ids:
		var hero := CardInstance.new(t.card(id))
		hero.origin = state.offered_origin(hero.data)
		state.deck.append(hero)
		heroes.append(hero)
	_next_camp()
	return heroes


## Turns the next map node into a campfire and goes there.
func _next_camp() -> void:
	var index: int = state.current_node + 1
	if index >= state.map.size():
		var node := MapNode.new()
		node.index = index
		node.floor_index = index
		state.map.append(node)
	state.map[index].type = MapNode.Type.REST
	state.current_node = index


## The shown position of the answer with this data index.
func _shown(talk: Dictionary, bond: BondData, answer: int) -> int:
	for chat: Dictionary in bond.chats:
		if chat["line"] == talk["line"]:
			return talk["answers"].find(chat["answers"][answer])
	return -1


func _test_chats() -> void:
	var heroes := _camp()
	var hero := heroes[0]
	var bond := BondData.of(hero.data.unit)
	t.check(state.can_talk(hero) and state.can_talk(heroes[1]), "can talk at a campfire")
	var talk: Dictionary = state.start_talk(hero)
	t.check(state.start_talk(hero) == talk and state.can_talk(hero), "asking twice gives the same talk and is not done yet")
	t.check(not talk["love"] and talk["line"] == bond.chats[0]["line"] and talk["answers"].size() == 3, "the first chat")
	var right := _shown(talk, bond, 0)
	var result: Dictionary = state.answer_talk(hero, right)
	t.check(result == {"reply": bond.chats[0]["replies"][0], "gain": 2, "love": false} and hero.bond == 2, "fitting answer: one heart")
	t.check(not state.can_talk(hero) and not state.can_talk(heroes[1]) and state.start_talk(heroes[1]).is_empty()
		and state.answer_talk(heroes[1], 0).is_empty(), "one talk per campfire")
	t.check(save.has_seen_chat(bond.id, 0), "the chat is seen")

	_next_camp()
	talk = state.start_talk(hero)
	t.check(talk["line"] == bond.chats[1]["line"], "the next chat")
	result = state.answer_talk(hero, _shown(talk, bond, 1))
	t.check(result["gain"] == 0 and hero.bond == 2 and result["reply"] == bond.chats[1]["replies"][1], "another answer: nothing")
	_next_camp()
	state.answer_talk(hero, 0)
	_next_camp()
	hero.bond = 0 # At Close the love scene would come instead.
	t.check(state.start_talk(hero)["line"] == bond.chats[0]["line"], "all had: the one longest ago")

	heroes = _camp()
	t.check(state.can_talk(heroes[0]) and state.start_talk(heroes[0])["line"] == bond.chats[0]["line"], "all seen ever: the first, new runs reset")
	save.seen_chats = {String(bond.id): [0]}
	t.check(state.start_talk(heroes[0])["line"] == bond.chats[1]["line"], "never seen chats come first")
	save.load_game()
	t.check(save.has_seen_chat(bond.id, 2), "seen chats are saved")
	FileAccess.open(save.SAVE_PATH, FileAccess.WRITE).store_string("{\"gems\": 3}")
	save.load_game()
	t.check(save.seen_chats.is_empty() and save.gems == 3, "old saves still load")

	var orders := {}
	for seed_value in range(1, 30):
		heroes = _camp(["aegis_01"], seed_value)
		orders[str(state.start_talk(heroes[0])["answers"])] = true
	t.check(orders.size() > 2, "answers are shuffled")
	heroes[0].bond = BondData.CLOSE - 1
	var shown := _shown(state.start_talk(heroes[0]), bond, 0)
	# Somebody else is loved, so this stays a chat.
	var other := CardInstance.new(t.card("pyroclast"))
	other.bond = BondData.LOVE
	state.deck.append(other)
	t.check(state.answer_talk(heroes[0], shown)["gain"] == 1 and heroes[0].bond == BondData.CLOSE, "talk stops at Close")
	_next_camp()
	t.check(not state.start_talk(heroes[0])["love"], "one love per run")
	_next_camp()
	state.answer_talk(other, _shown(state.start_talk(other), BondData.of(other.data.unit), 1))
	t.check(other.bond == BondData.LOVE, "a loved hero never loses hearts")

	state.map[state.current_node].type = MapNode.Type.SHOP
	t.check(not state.can_talk(heroes[0]), "only at a campfire")
	heroes = _camp()
	state.deck.erase(heroes[0])
	t.check(not state.can_talk(heroes[0]), "only your own heroes")


func _test_love() -> void:
	for choice in 3:
		var heroes := _camp()
		var hero := heroes[0]
		var bond := BondData.of(hero.data.unit)
		hero.bond = BondData.CLOSE
		var talk: Dictionary = state.start_talk(hero)
		t.check(talk == {"love": true, "line": bond.love_line, "answers": [bond.love_answer, "Friends for life.", "Not yet."]}, "love scene")
		var result: Dictionary = state.answer_talk(hero, choice)
		var yes := choice < 2
		var reply: String = [bond.love_reply, "For life, then. That is worth more than gold.", "Then I wait. The fire is not going anywhere."][choice]
		t.check(result == {"reply": reply, "gain": 2 if yes else 0, "love": yes}, "love answer %d" % choice)
		t.check(state.beloved() == (hero if yes else null) and (hero.bond_skill() == bond) == yes, "beloved after answer %d" % choice)
		t.check(not state.can_talk(heroes[1]), "the love scene uses the campfire")


func _test_fights() -> void:
	for type: MapNode.Type in [MapNode.Type.ELITE, MapNode.Type.BOSS, MapNode.Type.FIGHT]:
		var heroes := _camp(["aegis_01", "pyroclast", "briarwyn", "emberroot"])
		heroes[2].bond = BondData.CLOSE
		state.place_hero(heroes[0], Vector2i(3, 8))
		state.place_hero(heroes[1], Vector2i(2, 8))
		state.place_hero(heroes[2], Vector2i(4, 8))
		var node: MapNode = state.map[state.current_node]
		node.type = type
		node.encounter = t.lib.encounters[&"slimes"]
		node.floor_index = 0
		var fallen: Array[CardInstance] = [heroes[1]]
		state.finish_battle("player", 30, fallen)
		var hard := type != MapNode.Type.FIGHT
		t.check(heroes[0].bond == int(hard) and heroes[1].bond == 0 and heroes[3].bond == 0 and heroes[2].bond == BondData.CLOSE,
			"hearts after fight type %d" % type)
		var gained: Array[CardInstance] = []
		if hard:
			gained.append(heroes[0])
		t.check(state.last_bond_gains == gained, "who gained is kept")
		node.type = MapNode.Type.FIGHT
		state.finish_battle("player", 30)
		t.check(state.last_bond_gains.is_empty(), "cleared every fight")


func _test_bond_card() -> void:
	var heroes := _camp()
	var hero := heroes[1]
	t.check(state.beloved() == null and state.bond_card() == null, "no love, no card")
	hero.bond = BondData.LOVE
	t.check(state.beloved() == hero and state.bond_card() == null, "not on the board, no card")
	state.place_hero(hero, Vector2i(3, 8))
	var bond := BondData.of(hero.data.unit)
	var card: CardInstance = state.bond_card()
	t.check(card != null and state.bond_card() == card, "one card per fight")
	t.check(card.data.id == &"bond_pyroclast" and card.data.kind == CardData.Kind.PLAYER
		and card.get_cost() == state.rules.bond_card_cost and card.get_display_name() == bond.skill_name, "card basics")
	t.check(card.data.element == hero.data.unit.element and card.data.art == UnitSprite.portrait_of(hero.data.unit.art), "element and portrait")
	t.check(card.get_description() == bond.describe(hero.data.unit.skill_power_at(1)), "card text")
	t.check(card.data.effects.size() == 1 and card.data.effects[0] is BondEffect and card.data.effects[0].bond_id == &"pyroclast", "bond effect")
	t.check(not state.deck.has(card) and not t.lib.cards.has(card.data.id), "never in the deck or pool")
	hero.bond_unit = &"aegis_01"
	t.check(state.bond_card().data.id == &"bond_aegis_01" and state.bond_card().data.element == t.lib.units[&"aegis_01"].element,
		"a merged-in love gives its own card")


func _test_merge() -> void:
	for keep_loved: bool in [false, true]:
		var heroes := _camp(["aegis_01", "briarwyn"])
		var keep := heroes[0]
		var other := heroes[1]
		keep.bond = BondData.LOVE if keep_loved else 1
		other.bond = 3 if keep_loved else BondData.LOVE
		state.merges_left = 9
		var preview: CardInstance = state.merge_preview(keep, other)
		var expected := &"" if keep_loved else &"briarwyn"
		t.check(preview != null and preview.bond == BondData.LOVE and preview.bond_unit == expected, "merge preview keeps the love")
		t.check(keep.bond_unit == &"", "preview changes nothing")
		state.merge_heroes(keep, other)
		t.check(keep.bond == BondData.LOVE and keep.bond_unit == expected and state.beloved() == keep, "merge keeps the love")
		t.check(keep.bond_skill() == BondData.by_id(&"aegis_01" if keep_loved else &"briarwyn"), "and its skill")


## Saves and resumes at the campfire. Campfires are off the map now, and a saved map with one
## would be replaced, so the save is made with the fight that stands there.
func _resume(saver: GDScript) -> bool:
	var node: MapNode = state.map[state.current_node]
	node.type = MapNode.Type.FIGHT
	saver.checkpoint("battle")
	var resumed: bool = saver.resume() == "battle"
	if resumed:
		state.map[state.current_node].type = MapNode.Type.REST
	return resumed


func _test_saves() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var real_path: String = saver.file_path
	saver.file_path = "user://test_bond_run.json"
	var heroes := _camp()
	heroes[1].bond = BondData.LOVE
	heroes[1].bond_unit = &"briarwyn"
	state.place_hero(heroes[1], Vector2i(3, 8))
	state.bond_card()
	t.check(_resume(saver) and state.can_talk(state.deck[0]), "not talked yet after resume")
	state.answer_talk(state.deck[0], 0)
	state.last_bond_gains.append(state.deck[0])
	var hearts: int = state.deck[0].bond
	var had: Dictionary = state._chats_had.duplicate(true)
	t.check(_resume(saver) and not state.can_talk(state.deck[0]), "no second talk after resume")
	t.check(state.deck[0].bond == hearts and state._chats_had == had and state.last_bond_gains == [state.deck[0]]
		and state.beloved() == state.deck[1] and state.deck[1].bond_unit == &"briarwyn", "hearts survive a resume")
	t.check(state.bond_card() != null and state.board.values()[0] == state.deck[1], "the card is built again")
	saver.clear()
	saver.file_path = real_path
