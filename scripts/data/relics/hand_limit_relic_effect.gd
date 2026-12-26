class_name HandLimitRelicEffect
extends RelicEffect

@export var amount: int = 8


func hand_limit() -> int:
	return amount


func describe() -> String:
	var rules: GameRules = load("res://data/rules.tres")
	return "You can hold %d cards instead of %d" % [amount, rules.max_hand_size]
