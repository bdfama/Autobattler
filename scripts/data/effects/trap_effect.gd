class_name TrapEffect
extends Effect
## A trap snaps shut: one random hero loses a share of its max HP, or You when no hero stands. Never deadly.

@export var percent: int = 15


func apply(sim: BattleSim, _source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	var team := sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return not u.is_totem())
	var victim: BattleUnit = sim.commander if team.is_empty() else team[sim.rng.randi_range(0, team.size() - 1)]
	var loss := mini(roundi(victim.max_hp * percent / 100.0), victim.hp - 1)
	if loss > 0:
		sim.lose_hp(victim, loss, "Trap")


func describe(_level: int) -> String:
	return "A random hero loses %d%% of its max HP (%s, if you have no hero)" % [percent, PlayerClassData.card_name()]
