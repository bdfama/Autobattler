class_name ShieldEffect
extends Effect
## Gives Shield: it takes that much damage of normal attacks until your next turn. Block is for skills.

@export var amount: float = 8
@export var per_level: float = 4
## An enemy's Shield grows with its HP (HealRules.growth).
@export var grows: bool = false


func _init() -> void:
	target = Target.SELF


## Whole number, for texts.
func get_amount(level: int) -> int:
	return roundi(exact_amount(level))


func exact_amount(level: int) -> float:
	return amount + per_level * level


## The amount a cast gives in this fight, before the world factor.
func amount_in(_sim: BattleSim, level: int) -> float:
	return exact_amount(level)


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	var growth := HealRules.growth(self, source)
	var card := HealRules.from_card(sim, source)
	for t in sim.effect_targets(source, self, focus):
		var raw := amount_in(sim, level)
		var amount_now := roundi(raw * growth) if growth != 1.0 else WorldGrowth.shield(sim, raw)
		ShieldRules.give(sim, t, HealRules.in_points(self, t, amount_now) if card and target != Target.SELF else amount_now)


func covers_player() -> bool:
	return true


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var points := "%d Shield" % shown(get_amount(level))
	if target == Target.SELF:
		return "Gain " + points
	if target == Target.YOU:
		return PlayerClassData.card_name() + " gains " + points
	return "Give " + points + (circle_suffix() if circle else target_suffix())
