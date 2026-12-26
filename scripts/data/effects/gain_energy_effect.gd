class_name GainEnergyEffect
extends Effect
## Gives extra energy during the fight.

@export var amount: int = 1
@export var per_level: int = 0


func _init() -> void:
	target = Target.SELF


func has_target() -> bool:
	return false


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	if source.is_commander:
		sim.request_energy(amount + per_level * level)


func describe(level: int) -> String:
	return "Gain %d energy" % (amount + per_level * level)
