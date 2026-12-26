class_name DrawBonusRelicEffect
extends RelicEffect

@export var amount: int = 1


func draw_bonus() -> int:
	return amount


func describe() -> String:
	var text := "Draw %d extra card%s each fight" % [amount, "" if amount == 1 else "s"]
	return text + (", hand limit +%d" % amount if amount > 0 else "")
