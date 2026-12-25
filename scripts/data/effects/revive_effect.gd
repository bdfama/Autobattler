class_name ReviveEffect
extends Effect
## Brings back the first hero that fell this fight. With nobody fallen it heals the weakest hero.

@export var hp: int = 60
@export var per_level: int = 10
@export var fallback_heal: float = 20
@export var fallback_per_level: float = 8


func _init() -> void:
	target = Target.WEAKEST_ALLY


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	if sim.revive(source.team, 0, hp + per_level * level) != null:
		return
	for t in sim.effect_targets(source, self, focus):
		sim.spell_heal(t, roundi(fallback_heal + fallback_per_level * level))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	return "Revive your first fallen hero at %d HP, else heal %s for %d" % [
		hp + per_level * level, noun(circle), roundi(fallback_heal + fallback_per_level * level)]
