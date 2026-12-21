class_name Leaderboard
extends RefCounted
## Eternal leaderboard with 2-week seasons. Scores are kept locally and, when an
## online backend is configured (Talo), also sent there. The top 10 of a season
## earn the season's special skin.

const LOCAL_PATH := "user://leaderboard.json"
## Season 1 starts on Monday 2026-12-21 00:00 UTC. Each season lasts SEASON_DAYS.
const SEASON_EPOCH := 1797811200
const SEASON_DAYS := 14
const TOP_COUNT := 10

## Online backend (TaloLeaderboardBackend) once the Talo plugin and a player name exist.
static var backend: LeaderboardBackend:
	get:
		if backend == null:
			var name: String = _player_name()
			var talo := TaloLeaderboardBackend.find_talo()
			if name != "" and talo != null:
				backend = TaloLeaderboardBackend.new(talo, name)
		return backend
static var _entries: Array[Dictionary] = []
static var _loaded: bool = false


## Read the name from the SaveManager autoload at runtime, so this class also
## compiles in headless test scripts where autoloads are not available.
static func _player_name() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return ""
	var save: Node = tree.root.get_node_or_null("SaveManager")
	if save == null:
		return ""
	return str(save.get("player_name"))


static func is_online() -> bool:
	return backend != null


static func season_at(unix_time: int) -> int:
	return int(floor(float(unix_time - SEASON_EPOCH) / (SEASON_DAYS * 86400.0))) + 1


static func current_season() -> int:
	return season_at(int(Time.get_unix_time_from_system()))


## Seconds until the current season ends and the board resets.
static func seconds_left() -> int:
	var season_end := SEASON_EPOCH + current_season() * SEASON_DAYS * 86400
	return maxi(season_end - int(Time.get_unix_time_from_system()), 0)


## Saves an Eternal result (score = Eternal floors cleared).
static func submit(score: int, class_id: String, total_floor: int) -> void:
	var entry := {
		"season": current_season(),
		"score": score,
		"class": class_id,
		"total_floor": total_floor,
		"time": int(Time.get_unix_time_from_system()),
	}
	_load()
	_entries.append(entry)
	_save()
	if backend != null:
		backend.submit(entry)


## Best local results of a season, highest score first.
static func top_local(season: int = -1, count: int = TOP_COUNT) -> Array[Dictionary]:
	_load()
	var wanted := current_season() if season < 0 else season
	var list: Array[Dictionary] = []
	list.assign(_entries.filter(func(e: Dictionary) -> bool: return int(e["season"]) == wanted))
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	return list.slice(0, count)


static func _save() -> void:
	var file := FileAccess.open(LOCAL_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_entries, "\t"))


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(LOCAL_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOCAL_PATH))
	if data is Array:
		for entry: Variant in data:
			if entry is Dictionary:
				_entries.append(entry)
