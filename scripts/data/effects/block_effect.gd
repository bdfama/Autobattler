class_name BlockEffect
extends Effect
## Gives Block. Block takes damage before HP does and stays until it is used up.

@export var amount: int = 50
@export var per_level: int = 30
## Extra Block, percent of the target's max HP.
@export var max_hp_percent: float = 0.0


func _init() -> void:
	target = Target.SELF


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.gain_block(t, get_amount(level) + int(round(t.max_hp * max_hp_percent / 100.0)))


func describe(level: int) -> String:
	var extra := " (+%s%% of max HP)" % number(max_hp_percent) if max_hp_percent > 0.0 else ""
	if target == Target.SELF:
		return "Gain %d Block%s" % [shown(get_amount(level)), extra]
	if target == Target.YOU:
		return "You gain %d Block%s" % [shown(get_amount(level)), extra]
	return "Give %d Block%s%s" % [get_amount(level), target_suffix(), extra]
