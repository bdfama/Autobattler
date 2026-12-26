class_name DrawCardsEffect
extends Effect
## Draws extra cards from your deck during the fight.

@export var amount: int = 2
@export var per_level: int = 1


func _init() -> void:
	target = Target.SELF


func has_target() -> bool:
	return false


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	if source.is_commander:
		sim.request_draw(get_amount(level))


func describe(level: int) -> String:
	var n := get_amount(level)
	return "Draw %d card%s" % [n, "" if n == 1 else "s"]
