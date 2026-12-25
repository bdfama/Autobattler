class_name CheatDeathRelicEffect
extends RelicEffect
## The first hero that would fall in a fight stays alive with some HP.

@export var hp_per_world: int = 30


func cheat_death_hp(world: int) -> int:
	return hp_per_world * world


func describe() -> String:
	return "Once per fight, a hero that would fall survives with %d HP per world" % hp_per_world
