class_name StartStatusRelicEffect
extends RelicEffect
## Gives the player (or all heroes) a status at the start of every fight.

@export var status: BattleUnit.Status = BattleUnit.Status.THORNS
@export var stacks: int = 3
## Duration of Weak, Shock, Silence and Stun; `stacks` is not used then. Poison: `stacks` are its turns.
@export var turns: float = 1.0
## Off: the player gets it. On: every hero gets it.
@export var to_heroes: bool = false


func _amount() -> int:
	if status == BattleUnit.Status.STUN:
		return GameRules.stun_units(turns)
	return int(turns) if _timed() else stacks


func _timed() -> bool:
	return status in [BattleUnit.Status.WEAK, BattleUnit.Status.SHOCK, BattleUnit.Status.SILENCE, BattleUnit.Status.STUN,
		BattleUnit.Status.RAGE, BattleUnit.Status.SLOW, BattleUnit.Status.BLIND]


func on_battle_start(sim: BattleSim) -> void:
	var stacks := _amount()
	if to_heroes:
		for unit in sim.living(BattleSim.Team.PLAYER):
			sim.add_status(unit, status, stacks)
	else:
		sim.add_status(sim.commander, status, stacks)


func describe() -> String:
	if status == BattleUnit.Status.POISON:
		return "%s Poisoned for the first %s of each fight" % ["Every hero is" if to_heroes else PlayerClassData.card_name() + " is",
			GameRules.turns_text(stacks)]
	if _timed():
		return "%s each fight %s for %s" % ["Every hero starts" if to_heroes else "Start",
			BattleUnit.STATUS_NAMES[status], GameRules.duration_text(turns)]
	return "Start each fight with %d %s%s" % [stacks, BattleUnit.STATUS_NAMES[status], " on every hero" if to_heroes else ""]
