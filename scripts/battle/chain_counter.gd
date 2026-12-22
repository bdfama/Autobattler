class_name ChainCounter
extends RefCounted
## Counts reactions, crits and kills of the player's side that follow each other within
## WINDOW_SECONDS of fight time. Only reads BattleSim events, so it never changes a fight.

const WINDOW_SECONDS := 2.0

## Links in the running chain, 0 when it is broken.
var count: int = 0
## Longest chain of this fight.
var best: int = 0

var _last_tick: int = 0
var _is_player_unit: Callable


## `is_player_unit`: func(unit_id: String) -> bool, true for heroes and "player".
func _init(is_player_unit: Callable) -> void:
	_is_player_unit = is_player_unit


## Returns true when the event added a link.
func feed(event: Dictionary) -> bool:
	if not _is_link(event):
		return false
	var tick: int = event["tick"]
	advance(tick)
	count += 1
	best = maxi(best, count)
	_last_tick = tick
	return true


## Breaks the chain once the window has passed. Returns true when it broke now.
func advance(tick: int) -> bool:
	if count == 0 or tick - _last_tick <= WINDOW_SECONDS * BattleSim.TICKS_PER_SECOND:
		return false
	count = 0
	return true


## Share of the window that is left, 1 right after a link and 0 when broken.
func time_left(tick: int) -> float:
	if count == 0:
		return 0.0
	return clampf(1.0 - (tick - _last_tick) / (WINDOW_SECONDS * BattleSim.TICKS_PER_SECOND), 0.0, 1.0)


func _is_link(event: Dictionary) -> bool:
	match event["type"]:
		"reaction":
			return _is_player_unit.call(event["unit"])
		"damage":
			return event.get("crit", false) and _is_player_unit.call(event["source"]) and not _is_player_unit.call(event["target"])
		"died":
			return not _is_player_unit.call(event["unit"])
	return false
