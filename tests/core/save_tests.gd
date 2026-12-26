extends RefCounted
## Saving a run, locked and missing content, DevChat notes. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


## DevChat notes: fixed notes are marked, and the sync pushes them to their own branch.
func test_notes() -> void:
	var inbox := '{"time":"a","status":"new","message":"x"}\n{"time":"b","status":"new","message":"y"}\n'
	var out := InboxChatBackend.apply_fixed(inbox, InboxChatBackend.read_lines("a\r\nc\r\n"))
	t.check(JSON.parse_string(out.split("\n")[0])["status"] == "fixed" and out.split("\n")[1] == inbox.split("\n")[1], "only listed notes are marked fixed")
	var base := OS.get_cache_dir().path_join("autobattler_notes_test")
	OS.execute("rm", ["-rf", base])
	var project := base.path_join("game")
	var notes := project.path_join("feedback")
	DirAccess.make_dir_recursive_absolute(notes.path_join("screenshots"))
	OS.execute("git", ["init", "--quiet", "--bare", base.path_join("remote.git")])
	OS.execute("git", ["init", "--quiet", project])
	OS.execute("git", ["-C", project, "remote", "add", "origin", base.path_join("remote.git")])
	for text in ["one", "two"]:
		var file := FileAccess.open(notes.path_join("inbox.jsonl"), FileAccess.WRITE)
		file.store_string(text)
		file.close()
		t.check(NotesSync.sync_now(project, notes), "notes sync: " + text)
		OS.execute("rm", ["-rf", notes.path_join(".notes_git")]) # A fresh copy continues the branch.
	var log: Array = []
	OS.execute("git", ["-C", base.path_join("remote.git"), "show", "feedback-notes:inbox.jsonl"], log)
	OS.execute("git", ["-C", base.path_join("remote.git"), "rev-list", "--count", "feedback-notes"], log)
	t.check(log.size() == 2 and log[0] == "two" and String(log[1]).strip_edges() == "2", "the notes branch has both versions: %s" % [log])
	OS.execute("rm", ["-rf", base])


## A run part way: merged heroes, fused skill, gear, perks, relics, blessing.
func _saved_run() -> Node:
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	t.starters(run)
	run.rng.seed = 9007199254740995 # Beyond 2^53.
	var heroes: Array = run.heroes()
	var keep: CardInstance = heroes[0]
	var other: CardInstance = heroes[1]
	keep.origin = CardInstance.Origin.NATURE
	other.origin = CardInstance.Origin.MECH
	run.place_hero(other, Vector2i(3, 6))
	run.merges_left = 9
	run.merge_heroes(keep, other)
	var skills: Array[CardInstance] = []
	for data: CardData in t.lib.cards.values():
		if data.kind == CardData.Kind.SKILL and data.resource_path.begins_with("res://data/") and skills.size() < 3:
			var skill := CardInstance.new(data)
			run.deck.append(skill)
			skills.append(skill)
	run.fuse_skills(skills[0], skills[1])
	run.equip(skills[0], keep)
	run.equip(skills[2], run.you)
	run.lock_gear()
	keep.wound = 0.25
	keep.scars = 2
	keep.skill_picks["2"] = [1, 0] as Array[int]
	for relic: RelicData in t.lib.relics.values().slice(0, 3):
		run.add_relic(relic)
	run.relic_stacks[run.relics[0].id] = 3
	run.blessings.append({"relic": t.lib.blessings.values()[0], "fights": 2})
	run.afflictions.append(t.lib.afflictions.values()[0])
	run.last_curse_text = "Cursed \u2014 \u00e9"
	run.gold = 500
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.enter_node(id)
			break
	return run


## Everything a run holds as text; objects are numbered so shared instances show.
func _snapshot(value: Variant, seen: Dictionary) -> String:
	if value is Array:
		return "[%s]%d" % [",".join(value.map(func(v: Variant) -> String: return _snapshot(v, seen))), value.get_typed_builtin()]
	if value is Dictionary:
		var parts: PackedStringArray = []
		for key: Variant in value:
			parts.append(_snapshot(key, seen) + ":" + _snapshot(value[key], seen))
		return "{%s}" % ",".join(parts)
	if value is RandomNumberGenerator:
		return "rng %d %d" % [value.seed, value.state]
	if value is Resource:
		return value.resource_path
	if value is Object:
		if seen.has(value):
			return "#%d" % seen[value]
		seen[value] = seen.size()
		var parts: PackedStringArray = []
		for property: Dictionary in value.get_script().get_script_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["name"] not in ["skills", "rules", "_next_uid", "_granted"]:
				parts.append("%s=%s" % [property["name"], _snapshot(value.get(property["name"]), seen)])
		return "#%d(%s)" % [seen[value], ";".join(parts)]
	return "%d %s" % [typeof(value), var_to_str(value)]


## The shop, reward, well and fight rolls from the current state.
func _rolls(run: Node) -> String:
	var seen := {}
	var out := _snapshot([run.shop_offers(), run.random_relics(3), run.reward_cards(3)], seen)
	var drawn: Array = run.fight_deck().hand.map(func(c: CardInstance) -> int: return c.uid)
	var board: Array = []
	for cell: Vector2i in run.board:
		board.append({"card": run.board[cell], "cell": cell})
	var sim := BattleSim.new(run.rules, run.hp, run.max_hp, board, run.current_encounter(), run.floor_number(),
		run.bonuses(), run.next_battle_seed(), run.act, run.you, run.relic_stacks, run.board_layout())
	var winner := sim.run_to_end()
	return "%s %s %s %d %d %d" % [out, drawn, winner, sim.tick, sim.commander.hp, run.roll_battle_gold()]


func test_run_save() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var save := t.root.get_node("SaveManager")
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var real_path: String = saver.file_path
	saver.file_path = "user://test_run.json"
	saver.clear()
	t.check(not saver.has_run() and saver.summary().is_empty() and saver.resume() == "", "no save, no run")

	var run := _saved_run()
	saver.checkpoint("battle")
	t.check(saver.has_run(), "a checkpoint saves the run")
	var info: Dictionary = saver.summary()
	t.check(info["class_name"] == run.player_class.display_name and info["place"] == run.act_name()
		and info["floor"] == run.floor_number(), "the summary names class, act and floor")
	var state := _snapshot(run, {})
	var rolls := _rolls(run)
	var highest := 0
	for c: CardInstance in run.all_instances():
		highest = maxi(highest, c.uid)
	CardInstance._next_uid = 1
	run.deck.clear()
	run.gold = 0
	t.check(saver.resume() == "battle", "resume opens the saved screen")
	var now := _snapshot(run, {})
	var at := range(mini(now.length(), state.length())).filter(func(i: int) -> bool: return now[i] != state[i])
	t.check(now == state, "the run comes back exactly: %s" % ("" if at.is_empty() else "%s | %s" % [state.substr(at[0] - 90, 160), now.substr(at[0] - 90, 160)]))
	t.check(CardInstance.new().uid > highest, "uids continue above the loaded ones")
	var hero: CardInstance = run.board.values()[0]
	t.check(run.deck.has(hero) and hero.items.size() == 1 and run.deck.has(hero.items[0]), "board, deck and gear share instances")
	t.check(_rolls(run) == rolls, "same offers and the same fight after resume")

	saver.resume()
	saver.checkpoint("map")
	run.pending_relic_choice = true
	run._queue_level_up(run.heroes()[0])
	saver.checkpoint("reward")
	var next: Array = [run.random_relics(3), run.reward_cards(3)]
	t.check(saver.resume() == "rewards" and run.has_pending_level_up(), "pending level-ups are saved")
	run.choose_perk(0) # A typed option list must survive.
	saver.resume()
	t.check([run.random_relics(3), run.reward_cards(3)] == next, "same reward offers after resume")

	var good := FileAccess.get_file_as_string(saver.file_path)
	var broken: Array = ["", "{\"version\": 1", "\u00ff\u00fe", good.replace("\"version\":3.0", "\"version\":99").replace("\"version\":3,", "\"version\":99,")]
	for text: String in broken:
		FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(text)
		t.check(not saver.has_run() and saver.summary().is_empty(), "unusable save counts as none")
		t.check(saver.resume() == "" and not run.active, "and is not loaded")
	FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(good)
	saver.resume()
	var full: int = run.max_hp
	FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(good.replace("\"version\":3.0", "\"version\":1.0").replace("\"version\":3,", "\"version\":1,"))
	t.check(saver.resume() == "rewards" and run.max_hp == ceili(full * 10 / 7.0), "a run from before the big numbers gets ten times the HP, then in HP")
	for text: String in [good.replace("res://data/classes/", "res://data/gone/"), good.replace("\"d\":", "\"x\":")]:
		FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(text)
		t.check(saver.resume() == "" and not run.active and run.deck.is_empty() and not saver.has_run(), "broken content: deleted and reset")

	run = _saved_run()
	var merged := CardInstance.new(t.card("bloom_engine"))
	merged.origin = CardInstance.Origin.HYBRID
	merged.part = t.card("cryo_frame")
	run.deck.append(merged)
	saver.checkpoint("map")
	run.deck.clear()
	saver.resume()
	t.check(UnitSprite.merged_look(run.deck.back()) == "hybrid/cryo_frame", "a saved run remembers which Mech she merged with")

	run = _saved_run()
	saver.checkpoint("battle")
	run.finish_battle("enemies", 0)
	t.check(not saver.has_run(), "defeat clears the save")
	run = _saved_run()
	saver.checkpoint("map")
	run = _saved_run() # A run that never saved leaves the file alone.
	run.end_run(false)
	t.check(saver.has_run(), "an unsaved run does not clear the save")

	saver.clear()
	saver.file_path = real_path
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	else:
		DirAccess.remove_absolute(player_file)
	save.load_game()


func test_card_locks() -> void:
	var save := t.root.get_node("SaveManager")
	var locked: CardData = t.card("fire_attack").duplicate()
	locked.id = &"test_locked"
	locked.unlocked_by_default = false
	locked.unlock_cost_gems = 1
	var gems: int = save.gems
	save.gems = 5
	save.ignore_locks = true
	t.check(save.is_card_unlocked(locked) and not save.try_unlock(locked) and save.gems == 5, "debug: open, and costs no gems")
	t.check(not save.unlocked_cards.has("test_locked"), "nothing is written as unlocked")
	save.ignore_locks = false
	t.check(not save.is_card_unlocked(locked), "with the flag off the lock holds")
	save.gems = gems
	save.ignore_locks = OS.is_debug_build()


## Shelved spells are off everywhere, also with the debug unlock, but still load by id.
func test_shelved_cards() -> void:
	var db := t.root.get_node("CardDB")
	var save := t.root.get_node("SaveManager")
	var real: ContentLibrary = db.library
	var is_hero := func(c: CardData) -> bool: return c.kind == CardData.Kind.HERO and not c.is_totem()
	var off: Array = real.cards.values().filter(func(c: CardData) -> bool: return c.shelved)
	var active: Array = real.active_cards().filter(is_hero)
	t.check(active.size() == 19 and not off.is_empty() and not off.any(is_hero), "19 heroes, none shelved")
	for hero_class: HeroClassData in real.hero_classes.values():
		t.check(active.any(func(c: CardData) -> bool: return c.unit.hero_class == hero_class), "an active %s" % hero_class.id)
	for element in CardData.ELEMENTS:
		t.check(active.any(func(c: CardData) -> bool: return c.element == element), "an active hero of element %d" % element)
	var ignored: bool = save.ignore_locks
	save.ignore_locks = true
	var clean := func(cards: Array) -> bool: return not cards.any(func(c: CardData) -> bool: return c.shelved)
	t.check(clean.call(db.all_cards()) and clean.call(db.unlocked_cards()) and clean.call(db.reward_pool()), "not listed, even in debug")
	var spike: CardData = db.get_card(&"stone_spike")
	t.check(spike != null and spike.shelved, "a shelved spell loads by id")
	var run := t._fresh_run()
	for player_class: PlayerClassData in real.classes.values():
		t.check(clean.call(player_class.starting_deck), "%s starting deck" % player_class.id)
		var saved: Variant = save.saved_decks.get(String(player_class.id))
		var ids := PackedStringArray()
		for data: CardData in player_class.starting_deck:
			ids.append(String(data.id))
		ids[0] = "stone_spike"
		save.saved_decks[String(player_class.id)] = ids
		t.check(clean.call(save.get_deck(player_class)), "a saved deck with a shelved card is not dealt")
		save.saved_decks.erase(String(player_class.id))
		for seed_value in 60:
			run.start_run(player_class, seed_value)
			var seen: Array = run.deck.map(func(c: CardInstance) -> CardData: return c.data)
			seen.append_array(run.reserve)
			seen.append_array(run.random_cards(8))
			seen.append_array(run.reward_cards(3))
			var shop: Dictionary = run.shop_offers()
			t.check(shop["heroes"].size() == run.rules.shop_heroes, "the shop still has its heroes")
			seen.append_array(shop["heroes"])
			t.check(clean.call(seen), "%s seed %d offers no shelved card" % [player_class.id, seed_value])
		if saved != null:
			save.saved_decks[String(player_class.id)] = saved
	save.ignore_locks = ignored
	run.end_run(false)


## A save that names data files which left the game still loads; what used them is dropped.
func test_missing_content() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var save := t.root.get_node("SaveManager")
	var real_path: String = saver.file_path
	saver.file_path = "user://test_missing.json"
	var run := t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 7)
	var kept: int = run.deck.size()
	var extra := CardInstance.new(t.card("fireball"))
	var hero := CardInstance.new(t.card("aegis_01"))
	run.deck.append_array([extra, hero])
	run.board = {Vector2i(3, 5): hero}
	run.found_cards.assign([t.card("fireball"), t.card("aegis_01")])
	saver.checkpoint("map")
	var text := FileAccess.get_file_as_string(saver.file_path)
	text = text.replace(hero.data.resource_path, "res://data/cards/heroes/gone.tres")
	text = text.replace('"state":{', '"state":{"charms":{"t":[24,"Resource","res://scripts/data/charm_data.gd"],"a":[{"r":"res://data/charms/gone.tres"}]},')
	FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(text)
	t.check(saver.resume() == "map", "a save with a missing card loads")
	t.check(run.deck.size() == kept + 1 and run.board.is_empty() and run.found_cards == [t.card("fireball")],
			"the missing hero is dropped everywhere")
	run.current_node = 0
	for screen: String in ["rest", "well"]:
		saver.checkpoint(screen)
		t.check(saver.resume() == "map", "an old %s screen opens the map" % screen)
	var unlocked: PackedStringArray = save.unlocked_cards.duplicate()
	save.unlocked_cards = PackedStringArray(["fireball", "gone_card"])
	save.drop_missing_cards()
	t.check(save.unlocked_cards == PackedStringArray(["fireball"]), "a missing unlock is dropped")
	save.unlocked_cards = unlocked
	saver.clear()
	saver.file_path = real_path
	run.end_run(false)
