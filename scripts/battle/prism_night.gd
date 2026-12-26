class_name PrismNight
extends RefCounted
## Prism Night: this turn and the next every card is every element (TeamMult.prism); one per sim, in
## LegendCards. Emits `prism_night` {until: the last turn it works, 0 = over}.

var _until: int = 0


func active(sim: BattleSim) -> bool:
	return sim.turn <= _until


func play(sim: BattleSim) -> void:
	if sim.finished:
		return
	_until = sim.turn + 1
	sim.mult.prism = true
	sim._emit("prism_night", {"until": _until})


## A new turn started.
func on_turn(sim: BattleSim) -> void:
	if _until > 0 and not active(sim):
		_until = 0
		sim.mult.prism = false
		sim._emit("prism_night", {"until": 0})
