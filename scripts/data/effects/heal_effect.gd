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
## Above 0: heals this share of the missing HP instead of `amount`; never grows with the world.
@export_range(0, 100) var missing_percent: int = 0
@export var missing_percent_per_level: int = 0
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
	var card := HealRules.from_card(sim, source)
	for t in sim.effect_targets(source, self, focus):
		if missing_percent > 0:
			sim.spell_heal(t, roundi((t.max_hp - t.hp) * get_missing(level) / 100.0))
			continue
		var value := exact_amount(level) * growth
		if t.hp * 100 < t.max_hp * LOW_HP:
			value += roundi(get_low_bonus(level) * growth)
		sim.spell_heal(t, HealRules.card_heal(sim, self, t, value) if card else int(round(value)))


func get_missing(level: int) -> int:
	return mini(missing_percent + missing_percent_per_level * level, 100)


static func share_text(percent: int) -> String:
	return {25: "a quarter", 33: "a third", 50: "half", 75: "three quarters", 100: "all"}.get(percent, "%d%%" % percent)


func covers_player() -> bool:
	return true


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	if missing_percent > 0:
		return "Heal %s for %s of %s missing HP" % [noun(circle), share_text(get_missing(level)), "their" if is_plural() else "its"]
	if target == Target.YOU:
		return "%s heals %d" % [PlayerClassData.card_name(), shown(get_amount(level))]
	var text := "Heal %d%s" % [shown(get_amount(level)), circle_suffix() if circle else target_suffix()]
	if not circle and HealRules.reaches_you(self):
		text += HealRules.and_you()
	var extras: PackedStringArray = []
	if get_low_bonus(level) > 0:
		extras.append("+%d below %d%% HP" % [shown(get_low_bonus(level)), LOW_HP])
	return text + (" (%s)" % ", ".join(extras) if not extras.is_empty() else "")
