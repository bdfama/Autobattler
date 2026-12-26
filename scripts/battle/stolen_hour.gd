class_name StolenHour
extends RefCounted
## Stolen Hour: the running turn ends and is fought without the enemies; one per sim, in LegendCards.
## A missed turn: no moves, attacks, skills, boss skills, charge or growth, and the thief and bomb wait.
## Statuses count down and Burn and Regen tick as ever; a boss's own rule (BossRules.on_tick) goes on.
## Emits `end_turn_request`: the screen or bot gives up the hand (FightDeck.wisp_event) and ends the turn.

const OVER := "The turn is over"

## From the card until the next turn starts.
var running: bool = false


## Whether `unit` can never be made to miss a turn; boss passives hook in here.
static func never_misses_turn(_unit: BattleUnit) -> bool:
	return false


func play(sim: BattleSim) -> void:
	if running or sim.finished:
		return
	running = true
	sim._emit("end_turn_request", {})


func misses_turn(unit: BattleUnit) -> bool:
	return running and unit != null and unit.team == BattleSim.Team.ENEMY and not never_misses_turn(unit)


## Nothing more is played once the hour is stolen; "" else.
func refusal(sim: BattleSim) -> String:
	return OVER if running and sim.planning else ""


func turn_over() -> void:
	running = false
