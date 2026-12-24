extends RefCounted
## The rotating final boss: rotation, saves, the map node and the menu.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var save: Node
var db: Node
var saver: GDScript = load("res://scripts/autoload/run_save.gd")


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	save = t.root.get_node("SaveManager")
	db = t.root.get_node("CardDB")


func run() -> void:
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	var real_path: String = saver.file_path
	var real_game_path: String = saver.game_path
	var last: StringName = save.last_boss
	var met: Array[StringName] = save.met_bosses.duplicate()
	saver.file_path = "user://test_boss_run.json"
	var stand_ins := _add_stand_ins()

	_test_headless_keeps_rotation()
	saver.game_path = saver.file_path
	_test_rotation()
	_test_menu_boss()
	_test_run_saves()
	_test_meta_save()
	_test_one_boss_per_world()
	_test_older_map()

	saver.clear()
	saver.file_path = real_path
	saver.game_path = real_game_path
	for id: StringName in stand_ins:
		db.library.encounters.erase(id)
	if had_save:
		_write(player_file, before.get_string_from_utf8())
	else:
		DirAccess.remove_absolute(player_file)
	save.last_boss = last
	save.met_bosses = met
	save.load_game()
	state.active = false


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close() # Read back right away.


## Stand-ins for final bosses without a content file.
func _add_stand_ins() -> Array[StringName]:
	var added: Array[StringName] = []
	for id: StringName in db.FINAL_BOSSES:
		if db.library.encounters.has(id):
			continue
		var slot := EncounterSlot.new()
		slot.unit = db.library.units.values()[added.size()]
		var encounter := EncounterData.new()
		encounter.id = id
		encounter.kind = EncounterData.Kind.BOSS
		encounter.final_boss = true
		encounter.enemies = [slot]
		encounter.take_over_path("res://tests/stand_in_%s.tres" % id) # RunSave stores the path.
		db.library.encounters[id] = encounter
		added.append(id)
	return added


func _reset_rotation() -> void:
	saver.clear()
	save.last_boss = &""
	save.met_bosses.clear()


## A new run as the game makes it: saved before the map opens.
func _new_run(p_seed: int = 7) -> StringName:
	state.start_run(db.all_classes()[0], p_seed)
	saver.checkpoint("map")
	return state.final_boss_id


func _final_node() -> int:
	for node: MapNode in state.map:
		if node.type == MapNode.Type.BOSS and node.floor_index == state.act_floors() - 1:
			return node.index
	return -1


func _to_last_act() -> void:
	while state.act < state.rules.worlds_per_run:
		state.start_next_act()


func _meet() -> void:
	_to_last_act()
	state.enter_node(_final_node())


func _test_headless_keeps_rotation() -> void:
	_reset_rotation()
	var first := _new_run()
	_meet()
	t.check(first == db.FINAL_BOSSES[0] and save.last_boss == &"" and save.met_bosses.is_empty(),
		"a run saved elsewhere leaves the rotation alone")


func _test_rotation() -> void:
	_reset_rotation()
	var seen: Array[StringName] = []
	for i in 4:
		seen.append(_new_run())
	t.check(seen == db.FINAL_BOSSES, "four runs lost early get four bosses: %s" % str(seen))
	_reset_rotation()
	_new_run()
	_meet()
	t.check(save.met_bosses == [db.FINAL_BOSSES[0]], "entering the fight meets the boss")
	var others: Array[StringName] = []
	for i in 4:
		others.append(_new_run())
	t.check(others == [db.FINAL_BOSSES[1], db.FINAL_BOSSES[2], db.FINAL_BOSSES[3], db.FINAL_BOSSES[1]],
		"a met boss is skipped: %s" % str(others))
	_reset_rotation()
	var met: Array[StringName] = []
	for i in 4:
		met.append(_new_run())
		_meet()
	t.check(met == db.FINAL_BOSSES and save.met_bosses.is_empty(), "all four met starts a new round")
	t.check(_new_run() == db.FINAL_BOSSES[0] and save.last_boss != met[3], "the new round does not repeat the last one")


func _test_menu_boss() -> void:
	_reset_rotation()
	var next: UnitData = db.final_boss_encounter(db.FINAL_BOSSES[0]).enemies[0].unit
	t.check(save.menu_boss() == next and save.last_boss == &"", "menu shows the next boss and changes nothing")
	_new_run()
	t.check(save.menu_boss() == next, "menu shows the boss of the saved run")
	t.check(save.next_boss() == db.FINAL_BOSSES[1], "while the next run gets another")


func _test_run_saves() -> void:
	_reset_rotation()
	save.last_boss = db.FINAL_BOSSES[1]
	var id := _new_run()
	_to_last_act()
	var encounter: EncounterData = db.final_boss_encounter(id)
	t.check(state.map[_final_node()].encounter == encounter, "the last node holds the run's boss")
	saver.checkpoint("map")
	t.check(saver.resume() == "map" and state.final_boss_id == id and state.map[_final_node()].encounter == encounter,
		"the boss survives a resume")
	# An old save: no boss id, an older boss on the last node.
	state.final_boss_id = &""
	state.map[_final_node()].encounter = db.library.encounters[&"void_lich"]
	saver.checkpoint("map")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(saver.file_path))
	data["state"].erase("final_boss_id")
	_write(saver.file_path, JSON.stringify(data))
	var next: StringName = save.next_boss()
	t.check(saver.resume() == "map" and state.final_boss_id == next
		and state.map[_final_node()].encounter == db.final_boss_encounter(next), "an old save gets a boss")


func _test_meta_save() -> void:
	save.last_boss = db.FINAL_BOSSES[2]
	save.met_bosses.assign([db.FINAL_BOSSES[0], db.FINAL_BOSSES[2]])
	save.save_game()
	save.last_boss = &""
	save.met_bosses.clear()
	save.load_game()
	t.check(save.last_boss == db.FINAL_BOSSES[2] and save.met_bosses == [db.FINAL_BOSSES[0], db.FINAL_BOSSES[2]],
		"rotation survives the save file")
	_write(save.SAVE_PATH, '{"last_boss": "gone", "met_bosses": ["gone"]}')
	save.load_game()
	t.check(save.last_boss == &"" and save.met_bosses.is_empty(), "unknown boss ids are dropped")
	_write(save.SAVE_PATH, "{}")
	save.load_game()
	t.check(save.next_boss() == db.FINAL_BOSSES[0], "a save without rotation starts at the first boss")


func _test_one_boss_per_world() -> void:
	_reset_rotation()
	var firsts := {}
	for p_seed in range(1, 13):
		state.start_run(db.all_classes()[0], p_seed)
		var met: Array[EncounterData] = []
		for act in state.rules.worlds_per_run:
			var nodes: Array = state.map.filter(func(n: MapNode) -> bool: return n.type == MapNode.Type.BOSS)
			t.check(nodes.size() == 1 and state.boss_encounter() == nodes[0].encounter, "world %d has one boss" % (act + 1))
			met.append(state.boss_encounter())
			state.start_next_act()
		firsts[met[0]] = true
		t.check(met.all(func(e: EncounterData) -> bool: return e.final_boss and met.count(e) == 1), "different bosses in a run")
		t.check(met.back().id == state.final_boss_id, "the final boss comes last")
		var eternal: Array = state.map.filter(func(n: MapNode) -> bool: return n.type == MapNode.Type.BOSS) \
			.map(func(n: MapNode) -> EncounterData: return n.encounter)
		t.check(eternal.size() == state.rules.eternal_bosses
			and eternal.all(func(e: EncounterData) -> bool: return e.final_boss and eternal.count(e) == 1), "different bosses in an Eternal act")
	t.check(firsts.size() >= 2, "world 1 does not always have the same boss")


## A run saved when its last world had more bosses: longer map, a former boss on a boss node.
func _test_older_map() -> void:
	_new_run()
	_to_last_act()
	var last: MapNode = state.map[_final_node()]
	var extra := MapNode.new()
	extra.index = state.map.size()
	extra.type = MapNode.Type.BOSS
	extra.floor_index = last.floor_index + 1
	extra.encounter = db.library.encounters[&"void_lich"]
	state.map.append(extra)
	state.boss_ids.clear()
	saver.checkpoint("map")
	t.check(saver.resume() == "map" and state.boss_ids.size() == state.rules.worlds_per_run - 1 and state.act_floors() == extra.floor_index + 1,
		"an older run keeps its longer map")
	t.check(state.map[extra.index].encounter.id == state.final_boss_id, "and still ends with its final boss")
