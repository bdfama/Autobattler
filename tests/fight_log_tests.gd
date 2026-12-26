extends RefCounted
## The log of the last fights on disk (FightLog). Part of tests/run_tests.gd.

const PATH := "user://test_fights.json"

var t ## The test run: check(), card() and lib.
## Loaded at run time: it names autoloads, which don't exist while the tests compile.
var logger: GDScript = load("res://scripts/autoload/fight_log.gd")


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var real_path: String = logger.file_path
	_test_headless()
	logger.file_path = PATH
	DirAccess.remove_absolute(PATH)
	_test_killer()
	_test_keeps_ten()
	_test_broken_files()
	DirAccess.remove_absolute(PATH)
	logger.file_path = real_path


func _sim(seed_value: int) -> BattleSim:
	var heroes := [{"card": CardInstance.new(t.card("ember_knight"), 1), "cell": Vector2i(3, 5)}]
	return BattleSim.new(t.lib.rules, 50, 50, heroes, t.lib.encounters[&"goblins"], 1, [] as Array[RelicData], seed_value)


## Runs the fight until your hero falls or it ends.
func _play(sim: BattleSim) -> void:
	sim.units[0].hp = 1
	sim.start()
	var turns := 0
	while not sim.finished and sim.units[0].is_alive() and turns < 30:
		sim.run_turn()
		turns += 1


func _test_headless() -> void:
	var sim := _sim(1)
	logger.watch(sim)
	t.check(not sim.recorder.is_valid(), "fight log: a headless run does not write the real file")


func _test_killer() -> void:
	var sim := _sim(1)
	logger.watch(sim)
	_play(sim)
	var all: Array = logger.fights()
	t.check(all.size() == 1 and not sim.units[0].is_alive(), "fight log: written when a hero falls")
	if all.size() != 1:
		return
	var fight: Dictionary = all[0]
	var death: Dictionary = fight["deaths"][0]
	var names := sim.units.filter(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.ENEMY).map(
		func(u: BattleUnit) -> String: return u.display_name)
	t.check(death["who"] == sim.units[0].display_name and death["by"] in names, "fight log: names the killer: %s" % [death])
	var hit: Array = fight["turns"].back()["hits"].back()
	t.check(hit.size() == 6 and hit[0] == death["who"] and hit[1] == death["by"] and hit[3] > 0 and hit[4] == 0,
		"fight log: the last hit: %s" % [hit])
	t.check(logger.last_fight(1)["turns"].size() == 1, "fight log: the last turns")
	var ref: WeakRef = weakref(sim)
	sim = null
	t.check(ref.get_ref() == null, "fight log: the recorder does not keep the fight alive")
	# The same fight again, as after a resume: the unfinished entry is replaced.
	if fight["won"] == null:
		var again := _sim(1)
		logger.watch(again)
		_play(again)
		t.check(logger.fights().size() == 1, "fight log: a replayed fight takes the place of the unfinished one")


func _test_keeps_ten() -> void:
	DirAccess.remove_absolute(PATH)
	var seeds: Array = []
	for i in 11:
		var sim := _sim(100 + i)
		logger.watch(sim)
		_play(sim)
		seeds.append(sim.rng.seed)
	var kept: Array = logger.fights().map(func(f: Dictionary) -> int: return f["seed"])
	t.check(kept == seeds.slice(1), "fight log: 11 fights keep the last 10: %s" % [kept])


func _test_broken_files() -> void:
	for text: String in ["", "{", "{}", "[1, {\"time\": 2}]"]:
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		t.check(logger.fights().is_empty() and logger.last_fight() == {}, "fight log: broken file gives an empty log (%s)" % text)
	DirAccess.remove_absolute(PATH)
	logger.file_path = "user://no_such_folder/fights.json"
	var sim := _sim(1)
	logger.watch(sim)
	_play(sim)
	t.check(not sim.units[0].is_alive() and logger.fights().is_empty(), "fight log: an unwritable file does not break the fight")
	logger.file_path = PATH
