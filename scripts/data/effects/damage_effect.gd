class_name DamageEffect
extends Effect
## Deals damage. Block takes it first.

@export var amount: float = 12
@export_range(1, 10) var hits: int = 1
## Extra damage per upgrade level.
@export var per_level: float = 6
## Share of the hit in percent that ignores Block.
@export var pierce: int = 0
## Ignores the element wheel.
@export var true_damage: bool = false
## Removes the target's Block first.
@export var strip_block: bool = false
## Percent of max HP below which the hit does `execute_bonus` percent more.
@export var execute_below: int = 0
@export var execute_bonus: int = 0
## Never lands on You, also without heroes (for a card that hurts You with its own effect).
@export var heroes_only: bool = false


## Whole number, for texts.
func get_amount(level: int) -> int:
	return roundi(exact_amount(level))


## Unrounded: the sim rounds once, when the hit or heal lands.
func exact_amount(level: int) -> float:
	return amount + per_level * level


## What it does to this target right now; the damage preview asks this too.
func amount_against(_sim: BattleSim, _target: BattleUnit, level: int) -> float:
	return exact_amount(level)


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for i in hits:
		for t in sim.effect_targets(source, self, focus):
			if heroes_only and t == sim.commander:
				continue
			sim.deal_damage(source, t, amount_against(sim, t, level), false, sim.hit_options(self))


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var text := "Deal %d damage" % get_amount(level)
	if hits > 1:
		text += " %d times" % hits
	text += circle_suffix() if circle else target_suffix()
	var extras: PackedStringArray = []
	if true_damage:
		extras.append("ignores Block and elements")
	elif pierce > 0:
		extras.append("ignores Block" if pierce >= 100 else "%d%% ignores Block" % pierce)
	if strip_block:
		extras.append("removes Block first")
	if execute_bonus > 0:
		extras.append("+%d%% below %d%% HP" % [execute_bonus, execute_below])
	return text + (" (%s)" % ", ".join(extras) if not extras.is_empty() else "")
