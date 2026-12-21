class_name EnergyBonusRelicEffect
extends RelicEffect

@export var amount: int = 1


func energy_bonus() -> int:
	return amount


func describe() -> String:
	return "+%d energy each fight" % amount
