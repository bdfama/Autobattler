class_name MultEffect
extends Effect
## Adds to the Mult, whatever the order of the cards.

@export var amount: float = 1.0
@export var per_level: float = 0.5


func _init() -> void:
	target = Target.SELF


func apply(sim: BattleSim, source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	if source.is_commander:
		sim.mult.add(amount + per_level * level, &"cards")


func describe(level: int) -> String:
	return "+%s Mult" % Effect.number(amount + per_level * level)
