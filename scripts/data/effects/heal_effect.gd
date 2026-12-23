class_name HealEffect
extends Effect
## Restores HP, up to max HP.

## `low_bonus` works below this share of max HP, in percent.
const LOW_HP := 40

@export var amount: int = 40
@export var per_level: int = 20
## Also heals this percent of the HP each target misses.
@export var missing_percent: int = 0
## Percent extra on targets below LOW_HP.
@export var low_bonus: int = 0


func _init() -> void:
	target = Target.SELF


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		var value := float(get_amount(level) + int(round((t.max_hp - t.hp) * missing_percent / 100.0)))
		if low_bonus != 0 and t.hp * 100 < t.max_hp * LOW_HP:
			value *= 1.0 + low_bonus / 100.0
		sim.spell_heal(t, int(round(value)))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var text := "Heal %d%s" % [shown(get_amount(level)), circle_suffix() if circle else target_suffix()]
	var extras: PackedStringArray = []
	if missing_percent > 0:
		extras.append("+%d%% of missing HP" % missing_percent)
	if low_bonus > 0:
		extras.append("+%d%% below %d%% HP" % [low_bonus, LOW_HP])
	return text + (" (%s)" % ", ".join(extras) if not extras.is_empty() else "")
