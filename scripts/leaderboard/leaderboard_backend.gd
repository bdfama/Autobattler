class_name LeaderboardBackend
extends RefCounted
## Base class for an online leaderboard. Talo will plug in here.


## Sends one result: {season, score, class, total_floor, time}.
func submit(_entry: Dictionary) -> void:
	pass


## Fetches the top entries of a season. Emits the result through `on_done`.
func fetch_top(_season: int, _count: int, _on_done: Callable) -> void:
	pass
