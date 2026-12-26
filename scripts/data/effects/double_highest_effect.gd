class_name DoubleHighestEffect
extends Effect
## Tipping Point: doubles the highest number on the field. The rule is in TippingPoint.


func _init() -> void:
	target = Target.YOU


func apply(sim: BattleSim, _source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	TippingPoint.double(sim)


## Nobody is picked: the field decides.
func has_target() -> bool:
	return false


func describe(_level: int) -> String:
	return "Double the highest number on the field: Burn, Thorns, Regen, Shield or Strength, on whoever has it." \
		+ " Even if it is theirs. Burn stops at %d" % BattleUnit.BURN_DOUBLE_CAP
