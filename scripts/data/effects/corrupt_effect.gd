class_name CorruptEffect
extends Effect
## Strips Strength, Regen, Thorns, Block and positive changes; each removed kind gives Weak.
## With weak_turns 0 it only takes the buffs away, Shield included (StatusRules.strip).

@export var weak_turns: int = 1
## Cast by an enemy, the Player loses the buffs too.
@export var and_you: bool = false


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	for t in with_you(sim, source, sim.effect_targets(source, self, focus)):
		if strips_only():
			StatusRules.strip(sim, t)
		else:
			sim.corrupt(t, weak_turns)


func strips_only() -> bool:
	return weak_turns <= 0


## `targets`, with the Player when an enemy casts an `and_you` effect.
func with_you(sim: BattleSim, source: BattleUnit, targets: Array[BattleUnit]) -> Array[BattleUnit]:
	if and_you and source.team == BattleSim.Team.ENEMY and sim.commander.is_alive() and not targets.has(sim.commander):
		targets.append(sim.commander)
	return targets


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(_level: int, circle: bool) -> String:
	if strips_only():
		return "Remove all buffs, Block and Shield from %s%s" % [noun(circle), HealRules.and_you() if and_you else ""]
	return "Remove buffs and Block from %s, Weak for %s per kind" % [noun(circle), GameRules.duration_text(weak_turns)]
