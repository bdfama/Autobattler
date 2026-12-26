class_name AdventureProgress
extends RefCounted
## The player's way through the adventure, one thing to show at a time (current()). Kept in one
## dictionary of the save (SaveManager.adventure_progress()), not part of RunState.
##
## Every step has "kind", "chapter", "stop" and "title" (may be ""), and by kind:
## - lines: "lines" [{"speaker", "name", "text", "portrait"}]; name and portrait "" = narration.
## - choice_hero: "prompt", "options" [{"id", "name", "pitch", "portrait"}] -> choose(id)
## - choice_build: "prompt", "speaker", "name", "portrait", "options" [{"id", "label", "seen"}] -> choose(id)
## - side_offer: "grants" ("note" or ""), "player" ("gwyn" or "") -> take_side(bool)
## - fight: "encounter" ("" = not built yet), "boss", "skipped"
## - cards: "hero", "build", "wisp_card", "wisp_name", "from_heroes", "deck", "skipped"
## - ending: "lines" as above; closes the chapter.
## lines, fight, cards and ending go on with advance().

const LOCKED := "locked"
const OPEN := "open"
const DONE := "done"
const HIDDEN := "hidden"
const TAKE := "take"

var story: AdventureStory
## Fights and card picks only pass by; there are no others yet.
var skip_fights := true
## The chapter being played, "" for none.
var chapter_id := ""
## {"done": [chapter], "notes": [side stop id], "builds": [build id],
##  "choices": {chapter: {"hero", "build"}}, "at": {chapter: {"stop", "step", "branch"}}}
var _data: Dictionary
var _on_changed: Callable


func _init(adventure: AdventureStory, data: Dictionary = {}, on_changed: Callable = Callable()) -> void:
	story = adventure
	_data = data
	_on_changed = on_changed
	for key: String in ["done", "notes", "builds"]:
		if not _data.get(key) is Array:
			_data[key] = []
	for key: String in ["choices", "at"]:
		if not _data.get(key) is Dictionary:
			_data[key] = {}


## In story order: {"id", "title", "place", "element", "state", "roads_taken", "roads_total",
## "in_progress"}. A hidden chapter gives no name away.
func chapters() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Dictionary in story.chapters:
		var id: String = entry["id"]
		var state := chapter_state(id)
		list.append({
			"id": id,
			"title": "???" if state == HIDDEN else str(entry["title"]),
			"place": "" if state == HIDDEN else str(entry["place"]),
			"element": entry.get("element", ""),
			"state": state,
			"roads_taken": roads_taken(id),
			"roads_total": (entry["heroes"] as Array).size() * 2,
			"in_progress": _data["at"].has(id),
		})
	return list


## Chapters open in order; a hidden one also needs its notes. "" for an unknown id.
func chapter_state(id: String) -> String:
	var previous := ""
	for entry: Dictionary in story.chapters:
		if entry["id"] != id:
			previous = entry["id"]
			continue
		if _data["done"].has(id):
			return DONE
		var reached: bool = previous == "" or _data["done"].has(previous)
		var open: bool = reached and notes() >= int(entry.get("needs_notes", 0))
		if open:
			return OPEN
		return HIDDEN if entry.get("hidden", false) else LOCKED
	return ""


## Builds of this chapter's heroes that were ever picked.
func roads_taken(id: String) -> int:
	var count := 0
	for hero: String in story.chapter(id).get("heroes", []):
		for build: Dictionary in story.heroes[hero]["builds"]:
			if _data["builds"].has(build["id"]):
				count += 1
	return count


func notes() -> int:
	return _data["notes"].size()


## {"hero", "build"} picked last in this chapter; keys are missing until picked.
func choice(id: String) -> Dictionary:
	return _data["choices"].get(id, {}).duplicate()


## Goes on where the chapter was left, else (or with `restart`) from its start. False if not open.
func start_chapter(id: String, restart: bool = false) -> bool:
	if chapter_state(id) not in [OPEN, DONE]:
		return false
	chapter_id = id
	if restart or not _data["at"].has(id):
		_move_to(0)
	_settle()
	_changed()
	return true


## The thing to show now; empty when no chapter is being played (or it just ended).
func current() -> Dictionary:
	if chapter_id == "":
		return {}
	var at: Dictionary = _data["at"][chapter_id]
	return _queue()[int(at["step"])]


## Goes past lines, a fight, cards or an ending. Does nothing on a choice.
func advance() -> void:
	if current().get("kind", "") not in ["lines", "fight", "cards", "ending"]:
		return
	_data["at"][chapter_id]["step"] = int(_data["at"][chapter_id]["step"]) + 1
	_settle()
	_changed()


## Picks a hero or a build. False if `option_id` is not one of the options shown.
func choose(option_id: String) -> bool:
	var step := current()
	if step.get("kind", "") not in ["choice_hero", "choice_build"]:
		return false
	if not (step["options"] as Array).any(func(o: Dictionary) -> bool: return o["id"] == option_id):
		return false
	var picked: Dictionary = _data["choices"].get_or_add(chapter_id, {})
	var at: Dictionary = _data["at"][chapter_id]
	if step["kind"] == "choice_hero":
		picked["hero"] = option_id
		picked.erase("build")
		at["step"] = 1
	else:
		picked["build"] = option_id
		if not _data["builds"].has(option_id):
			_data["builds"].append(option_id)
		at["branch"] = option_id
		at["step"] = 0
	_settle()
	_changed()
	return true


## Takes the side path of a side_offer, or walks on.
func take_side(take: bool) -> void:
	if current().get("kind", "") != "side_offer":
		return
	if take:
		_data["at"][chapter_id]["branch"] = TAKE
		_data["at"][chapter_id]["step"] = 0
	else:
		_move_to(_stop_index() + 1)
	_settle()
	_changed()


func _changed() -> void:
	if _on_changed.is_valid():
		_on_changed.call()


## The stop is kept by id, so that the story may get stops without moving a saved place.
func _move_to(index: int) -> void:
	var stops: Array = story.chapter(chapter_id)["stops"]
	if index < stops.size():
		_data["at"][chapter_id] = {"stop": stops[index]["id"], "step": 0, "branch": ""}
		return
	_data["at"].erase(chapter_id)
	if not _data["done"].has(chapter_id):
		_data["done"].append(chapter_id)
	chapter_id = ""


## The place of the current stop; 0 when the saved stop left the story.
func _stop_index() -> int:
	var stops: Array = story.chapter(chapter_id)["stops"]
	for i in stops.size():
		if stops[i]["id"] == _data["at"][chapter_id]["stop"]:
			return i
	return 0


## Moves on until there is something to show or the chapter ended.
func _settle() -> void:
	while chapter_id != "":
		var at: Dictionary = _data["at"][chapter_id]
		if int(at["step"]) < _queue().size():
			return
		var index := _stop_index()
		var stop: Dictionary = story.chapter(chapter_id)["stops"][index]
		if stop.get("grants", "") == "note" and at["branch"] == TAKE and not _data["notes"].has(stop["id"]):
			_data["notes"].append(stop["id"])
		_move_to(index + 1)


## Everything the current stop shows, given what was decided in it.
func _queue() -> Array[Dictionary]:
	var stop: Dictionary = story.chapter(chapter_id)["stops"][_stop_index()]
	var branch: String = _data["at"][chapter_id]["branch"]
	var picked: Dictionary = _data["choices"].get(chapter_id, {})
	var hero: String = picked.get("hero", "")
	var part: Dictionary = story.heroes.get(hero, {})
	var list: Array[Dictionary] = []
	match stop["kind"]:
		"scene":
			_add_lines(list, stop, stop["lines"])
		"hero_scene":
			_add_lines(list, stop, part.get(stop["part"], []))
		"choice_hero":
			var options: Array = story.chapter(chapter_id)["heroes"].map(func(id: String) -> Dictionary:
				return {"id": id, "name": story.speaker_name(id), "pitch": story.heroes[id]["pitch"],
					"portrait": story.portrait_id(id)})
			list.append(_step("choice_hero", stop, {"prompt": stop["prompt"], "options": options}))
		"choice_build":
			if part.is_empty():
				return list
			for build: Dictionary in part["builds"]:
				if build["id"] == branch:
					_add_lines(list, stop, build["reply"])
					return list
			var builds: Array = (part["builds"] as Array).map(func(b: Dictionary) -> Dictionary:
				return {"id": b["id"], "label": b["label"], "seen": _data["builds"].has(b["id"])})
			list.append(_step("choice_build", stop, {"prompt": part["ask"], "speaker": hero,
				"name": story.speaker_name(hero), "portrait": story.portrait_id(hero), "options": builds}))
		"fight":
			list.append(_fight(stop))
		"cards":
			var wisp: String = stop.get("wisp_card", "")
			list.append(_step("cards", stop, {"hero": hero, "build": picked.get("build", ""),
				"wisp_card": wisp, "wisp_name": "" if wisp == "" else story.speaker_name(wisp),
				"from_heroes": stop.get("from_heroes", false),
				"deck": story.chapter(chapter_id).get("deck", ""), "skipped": skip_fights}))
		"side":
			if branch != TAKE:
				list.append(_step("side_offer", stop, {"grants": stop.get("grants", ""),
					"player": stop.get("player", "")}))
				return list
			_add_lines(list, stop, stop["before"])
			list.append(_fight(stop))
			_add_lines(list, stop, stop["after"])
		"all_heroes":
			var knew: Array = []
			for entry: Dictionary in story.chapters:
				if entry["id"] == chapter_id:
					break
				var id: String = _data["choices"].get(entry["id"], {}).get("hero", "")
				if story.heroes.has(id):
					knew.append([id, story.heroes[id][stop["part"]]])
			_add_lines(list, stop, knew)
		"ending":
			if not stop.has("unless_notes") or notes() < int(stop["unless_notes"]):
				list.append(_step("ending", stop, {"lines": _resolved(stop["lines"])}))
	return list


func _step(kind: String, stop: Dictionary, more: Dictionary) -> Dictionary:
	more.merge({"kind": kind, "chapter": chapter_id, "stop": stop["id"], "title": stop.get("title", "")})
	return more


func _fight(stop: Dictionary) -> Dictionary:
	return _step("fight", stop, {"encounter": stop.get("encounter", ""), "boss": stop.get("boss", false),
		"skipped": skip_fights})


func _add_lines(list: Array[Dictionary], stop: Dictionary, lines: Array) -> void:
	if not lines.is_empty():
		list.append(_step("lines", stop, {"lines": _resolved(lines)}))


func _resolved(lines: Array) -> Array:
	return lines.map(func(line: Array) -> Dictionary:
		return {"speaker": line[0], "name": story.speaker_name(line[0]), "text": line[1],
			"portrait": story.portrait_id(line[0])})
