class_name ChestRating
extends RefCounted
## Class of the treasure chest after a boss, from the turns and the real play time of the won
## fights since the previous chest. Every fight adds par turns by its kind (rules.chest_par_turns),
## so more fights on a route are not punished. Numbers: GameRules, group "Boss chest".

enum Grade { C, B, A, S }

const LETTERS: Array[String] = ["C", "B", "A", "S"]
const EPSILON := 0.000001


static func par_turns(rules: GameRules, kind: EncounterData.Kind) -> int:
	return rules.chest_par_turns[kind]


static func letter(grade: Grade) -> String:
	return LETTERS[grade]


static func turn_grade(rules: GameRules, turns: int, par: int) -> Grade:
	return _grade(rules, float(turns), float(par))


static func time_grade(rules: GameRules, seconds: float, par: int) -> Grade:
	return _grade(rules, seconds, par * rules.chest_par_seconds_per_turn)


## S only when both are S; else the average, a half rounded up (S + A = A, A + B = A, S + C = B, B + C = B).
static func combined(a: Grade, b: Grade) -> Grade:
	if a != b and Grade.S in [a, b]:
		return (Grade.B if Grade.C in [a, b] else Grade.A) as Grade
	return ((int(a) + int(b) + 1) >> 1) as Grade


## The most turns that still give `grade` for turns; -1 = no limit (C).
static func max_turns(rules: GameRules, grade: Grade, par: int) -> int:
	if grade == Grade.C:
		return -1
	return floori(par * rules.chest_limits[grade - 1] + EPSILON)


## The most play seconds that still give `grade` for time; -1 = no limit (C).
static func max_seconds(rules: GameRules, grade: Grade, par: int) -> float:
	if grade == Grade.C:
		return -1.0
	return par * rules.chest_par_seconds_per_turn * rules.chest_limits[grade - 1]


## {turns, seconds, par_turns, turn_grade, time_grade, grade}
static func rate(rules: GameRules, turns: int, seconds: float, par: int) -> Dictionary:
	var by_turns := turn_grade(rules, turns, par)
	var by_time := time_grade(rules, seconds, par)
	return {"turns": turns, "seconds": seconds, "par_turns": par, "turn_grade": by_turns,
			"time_grade": by_time, "grade": combined(by_turns, by_time)}


static func _grade(rules: GameRules, value: float, par: float) -> Grade:
	if par <= 0.0:
		return Grade.C
	for grade: Grade in [Grade.S, Grade.A, Grade.B]:
		if value / par <= rules.chest_limits[grade - 1] + EPSILON:
			return grade
	return Grade.C
