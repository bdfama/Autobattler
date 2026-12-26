class_name RiseEffect
extends Effect
## The next time the hero would die this fight, it rises with `hp` HP instead (DeathRules). Once; a second
## one replaces the first. A card's HP grows with the world like its heals.

## Key in BattleUnit.flags.
const FLAG := "rise_hp"

@export var hp: int = 30
@export var per_level: int = 0


func _init() -> void:
	target = Target.ALLY


func get_hp(level: int) -> int:
	return hp + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	var value := get_hp(level)
	if HealRules.from_card(sim, source):
		value = roundi(value * sim.card_power)
	for t in sim.effect_targets(source, self, focus):
		if not t.is_commander and not t.companion:
			t.flags[FLAG] = value


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	if is_plural():
		return "The next time %s would die this fight, they rise with %d HP" % [noun(circle), get_hp(level)]
	var who := "the chosen hero" if target == Target.ALLY and not circle else noun(circle)
	return "The next time %s would die this fight, it rises with %d HP" % [who, get_hp(level)]
