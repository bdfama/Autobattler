class_name ContentLibrary
extends RefCounted
## Loads every content resource from the data folders (subfolders included).
## Used by the CardDB autoload and by headless tests.

const DATA_ROOT := "res://data"

var cards: Dictionary = {} ## StringName -> CardData
var enemies: Dictionary = {} ## StringName -> EnemyData
var heroes: Dictionary = {} ## StringName -> HeroData
var encounters: Dictionary = {} ## StringName -> EncounterData


func load_all(root: String = DATA_ROOT) -> void:
	cards = _load_folder(root.path_join("cards"))
	enemies = _load_folder(root.path_join("enemies"))
	heroes = _load_folder(root.path_join("heroes"))
	encounters = _load_folder(root.path_join("encounters"))


static func _load_folder(path: String) -> Dictionary:
	var found := {}
	_load_into(path, found)
	return found


static func _load_into(path: String, found: Dictionary) -> void:
	for entry in ResourceLoader.list_directory(path):
		if entry.ends_with("/"):
			_load_into(path.path_join(entry.trim_suffix("/")), found)
			continue
		if not (entry.ends_with(".tres") or entry.ends_with(".res")):
			continue
		var res := load(path.path_join(entry))
		if res == null or not ("id" in res):
			push_warning("Skipping %s: not a content resource" % entry)
			continue
		if String(res.id) == "":
			res.id = StringName(entry.get_basename())
		if found.has(res.id):
			push_warning("Duplicate content id '%s' in %s" % [res.id, path])
		found[res.id] = res
