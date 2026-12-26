class_name AdventureStory
extends RefCounted
## The adventure story of data/adventure/story.json: chapters, their stops, the heroes' lines and
## who speaks them. Read only; AdventureProgress walks through it.

const PATH := "res://data/adventure/story.json"
## Speakers of `speakers` whose art has another id.
const PORTRAITS := {"imp": "fire_imp", "gwyn": "player_mage"}
const STOP_KINDS: Array[String] = ["scene", "choice_hero", "hero_scene", "choice_build", "fight",
	"cards", "side", "all_heroes", "ending"]

var title := ""
var speakers: Dictionary = {}
var chapters: Array = []
var heroes: Dictionary = {}


## An empty story (with a warning) when the file is unreadable.
static func read(path: String = PATH) -> AdventureStory:
	var story := AdventureStory.new()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_warning("Adventure story is unreadable: %s" % path)
		return story
	story.title = data.get("title", "")
	story.speakers = data.get("speakers", {})
	story.chapters = data.get("chapters", [])
	story.heroes = data.get("heroes", {})
	return story


## Empty for an unknown id.
func chapter(id: String) -> Dictionary:
	for entry: Dictionary in chapters:
		if entry["id"] == id:
			return entry
	return {}


## Side stops that give a note.
func notes_total() -> int:
	var count := 0
	for entry: Dictionary in chapters:
		for stop: Dictionary in entry["stops"]:
			if stop.get("grants", "") == "note":
				count += 1
	return count


## Display name of a speaker; "" is narration.
func speaker_name(speaker: String) -> String:
	if speaker == "":
		return ""
	if speakers.has(speaker):
		return speakers[speaker]
	var card := CardDB.get_card(StringName(speaker))
	if card != null:
		return card.display_name
	var unit: UnitData = CardDB.library.units.get(StringName(speaker))
	return unit.display_name if unit != null else speaker


## Id of the art folder in art/units; "" for narration.
func portrait_id(speaker: String) -> String:
	if PORTRAITS.has(speaker):
		return PORTRAITS[speaker]
	var card := CardDB.get_card(StringName(speaker))
	return String(card.unit.id) if card != null and card.unit != null else speaker


## What is wrong with the story, checked against the content of CardDB. Empty = fine.
func errors() -> PackedStringArray:
	var list := PackedStringArray()
	if chapters.is_empty():
		list.append("no chapters")
	for id: String in heroes:
		if CardDB.get_card(StringName(id)) == null:
			list.append("unknown hero %s" % id)
		if (heroes[id].get("builds", []) as Array).size() != 2:
			list.append("hero %s needs two builds" % id)
		for part: String in ["meet", "camp"]:
			_check_lines(heroes[id].get(part, []), id, list)
		for build: Dictionary in heroes[id].get("builds", []):
			_check_lines(build["reply"], id, list)
	for entry: Dictionary in chapters:
		for id: String in entry["heroes"]:
			if not heroes.has(id):
				list.append("%s: hero %s has no part" % [entry["id"], id])
		for stop: Dictionary in entry["stops"]:
			var where := "%s/%s" % [entry["id"], stop.get("id", "")]
			if stop.get("kind", "") not in STOP_KINDS:
				list.append("%s: unknown stop kind" % where)
			var encounter: String = stop.get("encounter", "")
			if encounter != "" and not CardDB.library.encounters.has(StringName(encounter)):
				list.append("%s: unknown encounter %s" % [where, encounter])
			if stop.has("wisp_card") and CardDB.get_card(StringName(stop["wisp_card"])) == null:
				list.append("%s: unknown card %s" % [where, stop["wisp_card"]])
			for part: String in ["lines", "before", "after"]:
				_check_lines(stop.get(part, []), where, list)
	return list


func _check_lines(lines: Array, where: String, list: PackedStringArray) -> void:
	for line: Array in lines:
		var speaker: String = line[0]
		if speaker != "" and not speakers.has(speaker) and CardDB.get_card(StringName(speaker)) == null \
				and not CardDB.library.units.has(StringName(speaker)):
			list.append("%s: unknown speaker %s" % [where, speaker])
