class_name HealEffect
extends Effect
## Restores HP, up to max HP.

## `low_bonus` works below this share of max HP, in percent.
const LOW_HP := 40

@export var amount: float = 8
@export var per_level: float = 4
## HP extra on targets below LOW_HP.
@export var low_bonus: int = 0
@export var low_bonus_per_level: int = 0
## An enemy's heal grows with its HP (HealRules.growth).
@export var grows: bool = false


func _init() -> void:
	target = Target.SELF


## Whole number, for texts.
func get_amount(level: int) -> int:
	return roundi(exact_amount(level))


## Unrounded: the sim rounds once, when the hit or heal lands.
func exact_amount(level: int) -> float:
	return amount + per_level * level


func get_low_bonus(level: int) -> int:
	return low_bonus + low_bonus_per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	var growth := HealRules.growth(self, source)
	for t in sim.effect_targets(source, self, focus):
		var value := exact_amount(level) * growth
		if t.hp * 100 < t.max_hp * LOW_HP:
			value += roundi(get_low_bonus(level) * growth)
		sim.spell_heal(t, int(round(value)))


func covers_player() -> bool:
	return true


func describe(level: int) -> String:
	return _text(level, false)


## Only cards use this: a heal for one hero can also go on David (DavidHeal).
func describe_in(level: int, circle: bool) -> String:
	var text := _text(level, circle)
	if not DavidHeal.is_one_hero_heal(self):
		return text
	var who := PlayerClassData.you_name()
	var suffix := circle_suffix() if circle else target_suffix()
	return text.replace(suffix, "%s or %s" % [suffix, "you" if who == "You" else who])


func _text(level: int, circle: bool) -> String:
	var text := "Heal %d%s" % [shown(get_amount(level)), circle_suffix() if circle else target_suffix()]
	if not circle and HealRules.reaches_you(self):
		text += HealRules.and_you()
	var extras: PackedStringArray = []
	if get_low_bonus(level) > 0:
		extras.append("+%d below %d%% HP" % [shown(get_low_bonus(level)), LOW_HP])
	return text + (" (%s)" % ", ".join(extras) if not extras.is_empty() else "")
