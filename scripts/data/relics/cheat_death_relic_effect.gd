class_name CheatDeathRelicEffect
extends RelicEffect
## The first hero that would fall in a fight stays alive with part of its HP.

@export var hp_percent: int = 40


func cheat_death_percent() -> int:
	return hp_percent


func describe() -> String:
	return "Once per fight, a hero that would fall survives with %d%% HP" % hp_percent
