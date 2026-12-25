class_name KillBonusEffect
extends Effect
## Cards and energy when this card killed an enemy. Put it after the damage of the card.

@export var draw: int = 2
@export var energy: int = 1


func _init() -> void:
	target = Target.SELF


func apply(sim: BattleSim, source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	if not source.is_commander or not sim.spell_killed():
		return
	if draw > 0:
		sim.request_draw(draw)
	if energy > 0:
		sim.request_energy(energy)


func describe(_level: int) -> String:
	return "If this kills: draw %d card%s and gain %d energy" % [draw, "" if draw == 1 else "s", energy]
