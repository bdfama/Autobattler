class_name PlayerDamageEffect
extends Effect
## Takes exactly `hp` HP from You, the number on the card and on screen. Block and Strength don't
## count (Block only stops enemy skills). Use with target YOU.

@export var hp: int = 12


func apply(sim: BattleSim, source: BattleUnit, _level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		# Counted in HP, not points, so rounding never shows one HP off.
		sim.lose_hp(t, t.hp - PlayerHp.to_points(maxi(PlayerHp.to_hp(t.hp) - hp, 0)), "Curse")


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(_level: int, _circle: bool) -> String:
	return "Deal %d damage to %s" % [hp, PlayerClassData.card_name()]
