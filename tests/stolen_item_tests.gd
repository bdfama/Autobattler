extends RefCounted
## Stolen items, and saves that still hold a relic that left the game. Part of tests/run_tests.gd.

const GONE := "res://data/relics/gone_relic.tres"

var t ## The test run: check(), card() and lib.
var run_state: Node
var save: Node
var db: Node


func _init(p_tests) -> void:
	t = p_tests
	run_state = t.root.get_node("RunState")
	save = t.root.get_node("SaveManager")
	db = t.root.get_node("CardDB")


func run() -> void:
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var run_file: String = RunSave.file_path
	RunSave.file_path = "user://test_stolen_run.json"
	_test_steal()
	_test_gone_run()
	_test_gone_profile()
	RunSave.clear()
	RunSave.file_path = run_file
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
		save.load_game()


func _start() -> void:
	run_state.start_run(db.library.classes[&"warrior"], 3)
	run_state.pending_picks.clear()
	run_state.current_node = 0


func _items() -> Array:
	return run_state.bag().map(func(c: CardInstance) -> CardData: return c.data)


func _test_steal() -> void:
	_start()
	var had := _items().size()
	t.check(run_state.steal_items(0).is_empty() and _items().size() == had, "nothing stolen, nothing gained")
	run_state.current_node = 1
	var got: Array[CardData] = run_state.steal_items(2)
	t.check(got.size() == 2 and got[0] != got[1] and _items().size() == had + 2, "two different items: %s" % [got])
	t.check(got.all(func(c: CardData) -> bool: return c.is_gear() and not c.shelved and _items().has(c)), "items, in the bag")
	t.check(run_state.steal_items(2) == got and _items().size() == had + 2, "once per fight")
	RunSave.checkpoint("map")
	t.check(RunSave.resume() == "map", "the run loads")
	run_state.steal_items(2)
	t.check(_items().size() == had + 2, "once per fight after a reload too")
	run_state.current_node = 2
	var rest: int = run_state.steal_items(1000).size()
	t.check(rest > 0 and rest < 1000, "only the items there are: %d" % rest)
	run_state.current_node = 3
	var full := _items().size()
	t.check(run_state.steal_items(1).is_empty() and _items().size() == full, "none left, nothing happens")
	_start()
	run_state.current_node = 1
	t.check(run_state.steal_items(1).size() == 1, "a new run starts counting anew")


## The save as text, with the path of `relic` pointing at a file that is gone.
func _lose(relic: RelicData) -> void:
	RunSave.checkpoint("map")
	var text := FileAccess.get_file_as_string(RunSave.file_path)
	t.check(text.contains(relic.resource_path), "%s is in the save" % relic.id)
	FileAccess.open(RunSave.file_path, FileAccess.WRITE).store_string(text.replace(relic.resource_path, GONE))


func _test_gone_run() -> void:
	_start()
	var relics: Array = db.all_relics()
	var gone: RelicData = relics[0]
	var kept: RelicData = relics[1]
	run_state.add_relic(gone)
	run_state.add_relic(kept)
	run_state.relic_stacks[gone.id] = 3
	run_state.shop_kept = {"relics": [gone, kept] as Array[RelicData]}
	run_state.pending_picks.append({"kind": &"relic", "options": [gone] as Array[RelicData], "why": &"start"})
	_lose(gone)
	# Saves from when runs had blessings and afflictions still hold those fields.
	var old := FileAccess.get_file_as_string(RunSave.file_path).replace('"state":{',
			'"state":{"afflictions":{"a":[{"r":"res://data/afflictions/frailty.tres"}]},"blessings":{"a":[]},')
	FileAccess.open(RunSave.file_path, FileAccess.WRITE).store_string(old)
	t.check(RunSave.resume() == "map", "a run with a gone relic loads")
	t.check(run_state.relics == ([kept] as Array[RelicData])
			and run_state.shop_kept["relics"] == ([kept] as Array[RelicData]), "it is dropped")
	var options: Array = run_state.next_pick().get("options", [])
	t.check(not options.is_empty() and not options.has(null), "an emptied start pick is rolled again")
	run_state.take_pick(0)
	t.check(not run_state.open_shop().get("relics", []).has(null), "the shop opens")


func _test_gone_profile() -> void:
	save.save_game()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save.SAVE_PATH))
	data["last_start_relics"] = ["gone_relic"]
	data["goal_progress"] = {"gone_relic": 1}
	data["achievements"] = ["gone_relic"]
	FileAccess.open(save.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(data))
	save.load_game()
	var enabled: bool = db.rules.start_relic_enabled
	db.rules.start_relic_enabled = true
	run_state.start_run(db.library.classes[&"warrior"], 3)
	var pick: Dictionary = run_state.next_pick()
	t.check(pick.get("kind") == &"relic" and pick["options"].size() == 3, "a profile with a gone relic starts a run")
	db.rules.start_relic_enabled = enabled
