class_name StartStatusRelicEffect
extends RelicEffect
## Gives the player (or all heroes) a status at the start of every fight.

@export var status: BattleUnit.Status = BattleUnit.Status.THORNS
@export var stacks: int = 3
## Off: the player gets it. On: every hero gets it.
@export var to_heroes: bool = false


func on_battle_start(sim: BattleSim) -> void:
	if to_heroes:
		for unit in sim.living(BattleSim.Team.PLAYER):
			sim.add_status(unit, status, stacks)
	else:
		sim.add_status(sim.commander, status, stacks)


func describe() -> String:
	if status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.STUN]:
		return "%s each fight %s for %s" % ["Every hero starts" if to_heroes else "Start",
			BattleUnit.STATUS_NAMES[status], GameRules.duration_text(stacks)]
	return "Start each fight with %d %s%s" % [stacks, BattleUnit.STATUS_NAMES[status], " on every hero" if to_heroes else ""]
