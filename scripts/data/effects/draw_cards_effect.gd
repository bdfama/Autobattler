class_name DrawCardsEffect
extends Effect
## Draws extra cards this turn (hero only).

@export var amount: int = 2
@export var per_level: int = 1


func _init() -> void:
	target = Target.SELF


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: CombatSim, source: Combatant, level: int) -> void:
	if source.is_player:
		sim.draw_cards(get_amount(level))


func describe(level: int) -> String:
	var n := get_amount(level)
	return "Draw %d card%s" % [n, "" if n == 1 else "s"]
