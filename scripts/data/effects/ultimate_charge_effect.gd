class_name UltimateChargeEffect
extends Effect
## Fills the ultimate meter of the Player, whatever the turn already gave.

@export var amount: float = 20.0 ## Of a meter of 100.
@export var per_level: float = 0.0


func _init() -> void:
	target = Target.YOU


func get_amount(level: int) -> float:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	if source.is_commander:
		sim.ultimates.fill(sim, UltimateRules.FULL * get_amount(level) / 100.0)


func describe(level: int) -> String:
	return "%s's ultimate fills by %s of 100" % [PlayerClassData.card_name(), Effect.number(get_amount(level))]
