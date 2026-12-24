class_name FirstCritRelicEffect
extends RelicEffect
## The first basic attack of each hero and of You is always a crit of a fixed strength.

## Damage in percent of a normal hit (250 = x2.5).
@export var damage_percent: int = 250


func first_attack_crit() -> float:
	return damage_percent / 100.0


func describe() -> String:
	return "Everyone's first attack is always a Crit for %d%% damage" % damage_percent
