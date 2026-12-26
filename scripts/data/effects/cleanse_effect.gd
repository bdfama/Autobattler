class_name CleanseEffect
extends Effect
## Removes debuffs: statuses and negative stat changes. Never Poison, it only runs out.

## Debuffs removed per target; 0 = all.
@export var count: int = 0
@export var per_level: int = 0
## Statuses (BattleUnit.Status) to remove; empty = every debuff status and negative change.
@export var only: Array[int] = []


func get_count(level: int) -> int:
	return count + per_level * level if count > 0 else 0


func apply(sim: BattleSim, source: BattleUnit, level: int, focus: BattleUnit = null) -> void:
	for t in sim.effect_targets(source, self, focus):
		sim.cleanse(t, get_count(level), only)


func describe(level: int) -> String:
	return describe_in(level, false)


func describe_in(level: int, circle: bool) -> String:
	var n := get_count(level)
	var what := "all debuffs"
	if not only.is_empty():
		var names: PackedStringArray = []
		for status in only:
			if status != BattleUnit.Status.POISON:
				names.append(BattleUnit.STATUS_NAMES[status])
		what = " and ".join(names)
		if n > 0:
			what = "%d of %s" % [n, what]
	elif n > 0:
		what = "%d debuff%s" % [n, "" if n == 1 else "s"]
	return "Remove %s from %s" % [what, noun(circle)]
