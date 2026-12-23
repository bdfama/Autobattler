extends RefCounted
## Timing of the timed charms (CharmSequence). Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_lap_and_rest()
	_test_long_lap()
	_test_empty_seats()
	_test_single_and_none()
	_test_short_charge()
	_test_hurry()
	_test_hurry_across_rest()
	_test_helpers()


func _sequence(seconds: Array, min_lap: float = 15.0) -> CharmSequence:
	var typed: Array[float] = []
	typed.assign(seconds)
	return CharmSequence.new(typed, min_lap)


## [tick, seat] of every charm that goes off in the next `ticks` ticks, counted from 1.
func _fired(sequence: CharmSequence, ticks: int) -> Array:
	var fired: Array = []
	for i in ticks:
		var seat := sequence.advance()
		if seat >= 0:
			fired.append([i + 1, seat])
	return fired


func _expect(sequence: CharmSequence, ticks: int, expected: Array, what: String) -> void:
	var fired := _fired(sequence, ticks)
	t.check(fired == expected, "%s: %s" % [what, fired])


func _test_lap_and_rest() -> void:
	_expect(_sequence([3.0, 5.0]), 330,
		[[30, 0], [80, 1], [180, 0], [230, 1], [330, 0]], "laps of 3 s and 5 s start every 15 s")


func _test_long_lap() -> void:
	var sequence := _sequence([10.0, 8.0])
	_expect(sequence, 180, [[100, 0], [180, 1]], "a lap of 18 s")
	t.check(not sequence.is_resting() and sequence.lap_number() == 2, "a long lap has no rest")
	_expect(sequence, 100, [[100, 0]], "the next lap starts at once")
	var exact := _sequence([15.0])
	_expect(exact, 300, [[150, 0], [300, 0]], "a lap of exactly 15 s has no rest")


func _test_empty_seats() -> void:
	_expect(_sequence([0.0, 0.0, 3.0, 5.0]), 80, [[30, 2], [80, 3]], "empty seats in front")
	_expect(_sequence([3.0, 0.0, 0.0, 5.0]), 80, [[30, 0], [80, 3]], "empty seats in the middle")
	_expect(_sequence([3.0, 5.0, 0.0, 0.0, 0.0]), 180, [[30, 0], [80, 1], [180, 0]], "empty seats at the end")


func _test_single_and_none() -> void:
	var single := _sequence([0.0, 4.0])
	t.check(single.charging_seat() == 1 and single.next_seat() == 1, "a single charm follows itself")
	_expect(single, 340, [[40, 1], [190, 1], [340, 1]], "one single charm")
	for seats: Array in [[], [0.0, 0.0, 0.0]]:
		var empty := _sequence(seats)
		_expect(empty, 400, [], "no charms")
		t.check(empty.charging_seat() == -1 and empty.next_seat() == -1 and not empty.is_resting()
			and empty.progress() == 0.0 and empty.rest_seconds_left() == 0.0 and empty.lap_number() == 1,
			"helpers without charms")


func _test_short_charge() -> void:
	_expect(_sequence([0.01, 0.01], 0.0), 3, [[1, 0], [2, 1], [3, 0]], "a charge is at least one tick")


func _test_hurry() -> void:
	var sequence := _sequence([3.0, 5.0, 4.0])
	_expect(sequence, 30, [[30, 0]], "first charm")
	sequence.hurry_next(2.0)
	sequence.hurry_next(2.0)
	_expect(sequence, 25, [[25, 1]], "the next charm charges twice as fast, without stacking")
	_expect(sequence, 40, [[40, 2]], "hurry is used up")


func _test_hurry_across_rest() -> void:
	var sequence := _sequence([3.0, 5.0])
	_fired(sequence, 80)
	sequence.hurry_next(2.0)
	# Rest to tick 150, then 15 ticks for the first seat and 50 for the second.
	_expect(sequence, 135, [[85, 0], [135, 1]], "hurry lasts across the rest, which ends on time")
	var single := _sequence([4.0])
	_fired(single, 40)
	single.hurry_next(2.0)
	_expect(single, 300, [[130, 0], [300, 0]], "a single charm can hurry itself once")


func _test_helpers() -> void:
	var sequence := _sequence([3.0, 0.0, 5.0])
	t.check(sequence.charging_seat() == 0 and sequence.next_seat() == 2 and sequence.progress() == 0.0
		and sequence.lap_number() == 1, "helpers at the start")
	_fired(sequence, 15)
	t.check(is_equal_approx(sequence.progress(), 0.5) and not sequence.is_resting(), "half charged")
	_fired(sequence, 15)
	t.check(sequence.charging_seat() == 2 and sequence.next_seat() == 0 and sequence.progress() == 0.0,
		"the last seat wraps around to the first")
	_fired(sequence, 50)
	t.check(sequence.is_resting() and sequence.charging_seat() == -1 and sequence.next_seat() == 0,
		"resting after the last charm")
	t.check(sequence.progress() == 0.0 and is_equal_approx(sequence.rest_seconds_left(), 7.0), "7 s of rest left")
	_fired(sequence, 69)
	t.check(sequence.is_resting() and is_equal_approx(sequence.rest_seconds_left(), 0.1)
		and sequence.lap_number() == 1, "last tick of the rest")
	sequence.advance()
	t.check(not sequence.is_resting() and sequence.charging_seat() == 0 and sequence.lap_number() == 2
		and sequence.rest_seconds_left() == 0.0, "the second lap starts")
