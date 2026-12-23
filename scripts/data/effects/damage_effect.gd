class_name DamageEffect
extends Effect
## Deals damage. Block absorbs damage first.

@export var amount: int = 60
@export_range(1, 10) var hits: int = 1
## Extra damage per upgrade level.
@export var per_level: int = 30
## Percent of armor, magic resist and element resist that is ignored.
@export var pierce: int = 0
## Ignores resists, armor and the element wheel.
@export var true_damage: bool = false
## Removes the target's block first.
@export var strip_block: bool = false
## Percent of max HP below which the hit does `execute_bonus` percent more.
@export var execute_below: int = 0
@export var execute_bonus: int = 0


func get_amount(level: int) -> int:
	return amount + per_level * level


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for i in hits:
		for t in sim.effect_targets(source, self, focus):
			sim.deal_damage(source, t, get_amount(level), false, sim.hit_options(self))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var text := "Deal %d %sdamage" % [get_amount(level), "true " if true_damage else ""]
	if hits > 1:
		text += " %d times" % hits
	text += circle_suffix() if circle else target_suffix()
	var extras: PackedStringArray = []
	if pierce > 0:
		extras.append("ignores %d%% of defenses" % pierce)
	if strip_block:
		extras.append("removes block first")
	if execute_bonus > 0:
		extras.append("+%d%% below %d%% HP" % [execute_bonus, execute_below])
	return text + (" (%s)" % ", ".join(extras) if not extras.is_empty() else "")
