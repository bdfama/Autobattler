class_name ReviveEffect
extends Effect
## Brings back the first hero that fell this fight. With nobody fallen it heals the weakest hero.

@export var hp_percent: int = 30
@export var per_level: int = 10
@export var fallback_heal: float = 20
@export var fallback_per_level: float = 8


func _init() -> void:
	target = Target.WEAKEST_ALLY


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	if sim.revive(source.team, hp_percent + per_level * level) != null:
		return
	for t in sim.effect_targets(source, self, focus):
		sim.spell_heal(t, roundi(fallback_heal + fallback_per_level * level))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	return "Revive your first fallen hero at %d%% HP, else heal %s for %d" % [
		mini(hp_percent + per_level * level, 100), noun(circle), roundi(fallback_heal + fallback_per_level * level)]
