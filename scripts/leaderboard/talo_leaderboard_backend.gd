class_name TaloLeaderboardBackend
extends LeaderboardBackend
## Online leaderboard through the Talo plugin (addons/talo, autoload "Talo").
## Talo is reached dynamically, so the game still runs without the plugin.
## Talo dashboard: one leaderboard, internal name INTERNAL_NAME, sort descending,
## NOT unique per player. Each entry carries a "season" prop for the 2-week seasons.

const INTERNAL_NAME := "Leaderboard"

var _talo: Node
var _player_name: String


func _init(talo: Node, player_name: String) -> void:
	_talo = talo
	_player_name = player_name


## The Talo autoload, or null when the plugin is not installed and enabled.
static func find_talo() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Talo") if tree != null else null


func _identify() -> bool:
	if _talo.get("current_alias") != null:
		return true
	var alias: Variant = await _talo.players.identify("username", _player_name)
	return alias != null


func submit(entry: Dictionary) -> void:
	if not await _identify():
		push_warning("Talo: could not identify player, score kept locally only.")
		return
	var props: Dictionary[String, Variant] = {
		"season": str(entry["season"]),
		"class": String(entry["class"]),
		"total_floor": str(entry["total_floor"]),
	}
	await _talo.leaderboards.add_entry(INTERNAL_NAME, float(entry["score"]), props)


## on_done receives Array[Dictionary] of {name, score, class, time} (empty on failure).
func fetch_top(season: int, count: int, on_done: Callable) -> void:
	var result: Array[Dictionary] = []
	if await _identify():
		var leaderboards: Object = _talo.leaderboards
		# GetEntriesOptions is an inner class of the plugin's LeaderboardsAPI script.
		var options_class: Variant = leaderboards.get_script().get_script_constant_map().get("GetEntriesOptions")
		var page: Variant = null
		if options_class != null:
			var options: Object = options_class.new()
			options.prop_key = "season"
			options.prop_value = str(season)
			page = await leaderboards.get_entries(INTERNAL_NAME, options)
		if page != null:
			for entry: Object in page.entries.slice(0, count):
				result.append({
					"name": entry.player_alias.identifier,
					"score": int(entry.score),
					"class": str(entry.get_prop("class", "")),
					"time": 0,
				})
	on_done.call(result)
