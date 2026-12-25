class_name FusionSet
extends RefCounted
## One batch of fusion skills. FusionRules owns the sets and calls these; `core` is that
## FusionRules, with the shared helpers. Holds no sim or core reference.


func handles(_id: StringName) -> bool:
	return false


## Casts made["data"]. Returns the enemies it reaches (for relics that react to a cast).
## The sim's _caster and _source are already the hero and the fusion skill.
func cast(_core: FusionRules, _sim: BattleSim, _made: Dictionary) -> Array[BattleUnit]:
	return []


## Every second of an effect started with core._last().
func turn_end(_core: FusionRules, _sim: BattleSim, _effect: Dictionary) -> void:
	pass


## An effect ends: in time, replaced, or because its hero died ("dies_with").
func finish(_core: FusionRules, _sim: BattleSim, _effect: Dictionary) -> void:
	pass


## Start of every tick: what was put off so that nothing chains inside one hit.
func on_tick(_core: FusionRules, _sim: BattleSim) -> void:
	pass


func on_died(_core: FusionRules, _sim: BattleSim, _unit: BattleUnit) -> void:
	pass


## After a hit of one side on the other.
func after_hit(_core: FusionRules, _sim: BattleSim, _source: BattleUnit, _target: BattleUnit) -> void:
	pass


## A hero casts a skill a second time (Prism Split).
func on_split(_core: FusionRules, _sim: BattleSim, _unit: BattleUnit) -> void:
	pass
