extends RefCounted
## The adventure: the story file, walking through it, notes and the save of the way.

var t: Object
var _save: Node
var _story: AdventureStory


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	_save = t.root.get_node("SaveManager")
	_story = AdventureStory.read()
	var player_file: String = _save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	_test_file()
	_test_roads()
	_test_heroes()
	_test_notes()
	_test_save()
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(player_file):
		DirAccess.remove_absolute(player_file)
	_save.load_game()


## Plays a chapter to its end; returns every step shown.
func _walk(progress: AdventureProgress, id: String, hero: int = 0, build: int = 0, side: bool = false) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	t.check(progress.start_chapter(id, true), "adventure: %s opens" % id)
	while not progress.current().is_empty() and steps.size() < 200:
		var step := progress.current()
		steps.append(step)
		match step["kind"]:
			"choice_hero":
				progress.choose(step["options"][hero % step["options"].size()]["id"])
			"choice_build":
				progress.choose(step["options"][build]["id"])
			"side_offer":
				progress.take_side(side)
			_:
				progress.advance()
	t.check(progress.current().is_empty() and progress.chapter_state(id) == "done", "adventure: %s ends" % id)
	return steps


func _walk_until(progress: AdventureProgress, last: String, side: bool) -> void:
	for chapter: Dictionary in _story.chapters:
		_walk(progress, chapter["id"], 0, 0, side)
		if chapter["id"] == last:
			return


func _has_ending(steps: Array[Dictionary], stop: String) -> bool:
	return steps.any(func(s: Dictionary) -> bool: return s["kind"] == "ending" and s["stop"] == stop)


func _test_file() -> void:
	t.check(_story.errors().is_empty(), "adventure: story is valid %s" % [_story.errors()])
	t.check(_story.speaker_name("solpetal") == "Sunlion" and _story.speaker_name("") == "", "adventure: speaker names")
	t.check(_story.notes_total() == 3, "adventure: three notes")


func _test_roads() -> void:
	var progress := AdventureProgress.new(_story)
	var total := 0
	for chapter: Dictionary in progress.chapters():
		total += chapter["roads_total"]
	t.check(total == 38, "adventure: 38 builds")
	t.check(progress.chapter_state("cold_feet") == "locked" and not progress.start_chapter("cold_feet"),
			"adventure: chapters open in order")


func _test_heroes() -> void:
	var progress := AdventureProgress.new(_story)
	_walk_until(progress, "doorstep", true)
	for chapter: Dictionary in _story.chapters:
		var id: String = chapter["id"]
		for hero in maxi(1, chapter["heroes"].size()):
			for build in 2:
				var steps := _walk(progress, id, hero, build, hero % 2 == 0)
				t.check(steps.any(func(s: Dictionary) -> bool: return s["kind"] == "fight" and s["skipped"]),
						"adventure: skipped fights still show in %s" % id)
	var taken := 0
	for chapter: Dictionary in progress.chapters():
		taken += chapter["roads_taken"]
	t.check(taken == 38, "adventure: every build is reachable (%d)" % taken)
	t.check(progress.notes() == 3, "adventure: a note counts once")


func _test_notes() -> void:
	var progress := AdventureProgress.new(_story)
	_walk_until(progress, "storm_stair", false)
	t.check(_has_ending(_walk(progress, "doorstep"), "shut"), "adventure: the gate stays shut without notes")
	t.check(progress.chapter_state("under") == "hidden" and not progress.start_chapter("under"),
			"adventure: under stays hidden")
	t.check(progress.chapters()[-1]["title"] == "???", "adventure: hidden chapter has no name")
	for id: String in ["cold_feet", "hollow_court"]:
		_walk(progress, id, 0, 0, true)
	t.check(progress.notes() == 2 and _has_ending(_walk(progress, "doorstep"), "shut"),
			"adventure: two notes are not enough")
	_walk(progress, "storm_stair", 0, 0, true)
	t.check(progress.chapter_state("under") == "open", "adventure: three notes and the doorstep open under")
	t.check(not _has_ending(_walk(progress, "doorstep"), "shut"), "adventure: no shut ending with three notes")
	var steps := _walk(progress, "under")
	t.check(_has_ending(steps, "goodbye"), "adventure: under has its ending")
	var knew: Array = steps.filter(func(s: Dictionary) -> bool: return s["stop"] == "knew")
	t.check(knew.size() == 1 and knew[0]["lines"].size() == 6, "adventure: every chosen hero knew")


func _test_save() -> void:
	_save.adventure = {}
	_save.save_game()
	_save.load_game()
	var progress: AdventureProgress = _save.adventure_progress()
	progress.start_chapter("fall")
	progress.advance()
	progress.choose("sporeveil")
	while progress.current()["kind"] != "choice_build":
		progress.advance()
	progress.choose(progress.current()["options"][1]["id"])
	var left := progress.current()
	_save.load_game()
	var loaded: AdventureProgress = _save.adventure_progress()
	t.check(loaded != progress and loaded.chapters()[0]["in_progress"], "adventure: half chapter is saved")
	t.check(loaded.start_chapter("fall") and loaded.current() == left, "adventure: goes on where it was")
	t.check(loaded.choice("fall")["hero"] == "sporeveil" and loaded.roads_taken("fall") == 1,
			"adventure: choices are saved")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_save.SAVE_PATH))
	file.erase("adventure")
	FileAccess.open(_save.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(file))
	_save.load_game()
	t.check(_save.adventure.is_empty() and _save.adventure_progress().notes() == 0, "adventure: old saves load empty")
