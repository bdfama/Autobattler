class_name GainEnergyEffect
extends Effect
## Gives extra energy this turn (hero only).

@export var amount: int = 1
@export var per_level: int = 0


func _init() -> void:
	target = Target.SELF


func apply(sim: CombatSim, source: Combatant, level: int) -> void:
	if source.is_player:
		sim.gain_energy(amount + per_level * level)


func describe(level: int) -> String:
	return "Gain %d energy" % (amount + per_level * level)
