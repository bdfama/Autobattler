class_name CharmSequence
extends RefCounted
## Timing of the timed charms. One charm charges at a time, seats from left to right; empty seats
## take no time. A lap lasts at least `min_lap_seconds`: the sequence rests until then.
## Counts whole ticks (BattleSim.TICKS_PER_SECOND) and has no random parts. It only knows seats,
## what a charm does is up to the caller.

var _charge_ticks: Array[int] = [] ## Ticks per seat, 0 = empty seat.
var _seats: Array[int] = [] ## Filled seats, left to right.
var _min_lap_ticks: int = 0
var _index: int = 0 ## Position in `_seats` of the charm that charges (or charges after the rest).
var _elapsed: int = 0 ## Ticks charged so far.
var _needed: int = 0 ## Ticks of the running charge, fixed on its first tick.
var _lap_ticks: int = 0 ## Ticks since the lap started.
var _lap: int = 1
var _resting: bool = false
var _hurry: float = 1.0 ## Speed of the next charge that starts.


## `charge_seconds` holds one entry per seat, 0 = empty seat. A charge takes at least one tick.
func _init(charge_seconds: Array[float], min_lap_seconds: float) -> void:
	for seat in charge_seconds.size():
		var seconds := charge_seconds[seat]
		var ticks := 0
		if seconds > 0.0:
			ticks = maxi(roundi(seconds * BattleSim.TICKS_PER_SECOND), 1)
			_seats.append(seat)
		_charge_ticks.append(ticks)
	_min_lap_ticks = roundi(min_lap_seconds * BattleSim.TICKS_PER_SECOND)


## Moves one tick and returns the seat that goes off on this tick, or -1.
func advance() -> int:
	if _seats.is_empty():
		return -1
	_lap_ticks += 1
	if _resting:
		if _lap_ticks >= _min_lap_ticks:
			_start_lap()
		return -1
	if _elapsed == 0:
		_needed = maxi(roundi(_charge_ticks[_seats[_index]] / _hurry), 1)
		_hurry = 1.0
	_elapsed += 1
	if _elapsed < _needed:
		return -1
	var seat := _seats[_index]
	_elapsed = 0
	_index = (_index + 1) % _seats.size()
	if _index == 0:
		if _lap_ticks >= _min_lap_ticks:
			_start_lap()
		else:
			_resting = true
	return seat


## Makes the next charge that starts `factor` times as fast, once. Call it while a charm is going
## off. Does not stack: the highest factor counts.
func hurry_next(factor: float) -> void:
	_hurry = maxf(_hurry, factor)


## The seat that is charging, -1 while resting or without charms.
func charging_seat() -> int:
	if _resting or _seats.is_empty():
		return -1
	return _seats[_index]


## Progress of the running charge, 0..1. 0 while resting.
func progress() -> float:
	if _elapsed == 0:
		return 0.0
	return float(_elapsed) / _needed


## Seconds until the charging charm goes off; 0 while resting.
func seconds_left() -> float:
	if _resting or _seats.is_empty():
		return 0.0
	var needed := _needed if _elapsed > 0 else maxi(roundi(_charge_ticks[_seats[_index]] / _hurry), 1)
	return float(needed - _elapsed) / BattleSim.TICKS_PER_SECOND


## The seat that charges after the charging one (may be the same seat). While resting: the seat
## that charges when the rest ends. -1 without charms.
func next_seat() -> int:
	if _seats.is_empty():
		return -1
	if _resting:
		return _seats[_index]
	return _seats[(_index + 1) % _seats.size()]


func is_resting() -> bool:
	return _resting


func rest_seconds_left() -> float:
	if not _resting:
		return 0.0
	return float(_min_lap_ticks - _lap_ticks) / BattleSim.TICKS_PER_SECOND


## The running lap, starting at 1.
func lap_number() -> int:
	return _lap


func _start_lap() -> void:
	_lap += 1
	_lap_ticks = 0
	_resting = false
