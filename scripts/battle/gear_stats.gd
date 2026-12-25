class_name GearStats
extends RefCounted
## The numbers of a gear piece that grow with the level of its wearer: stats (HeroStats makes the same
## sums for the screens), the numbers of its rule and its whole-fight stat mods.

## Keys of CardData.gear_values that are stat mods; any other key is the number of its gear_rule.
const MODS: Array[String] = ["hurt", "mend"]


static func apply(sim: BattleSim, unit: BattleUnit, data: CardData, level: int) -> void:
	var hp := CardData.gear_points(data.bonus_hp_per_level, level, unit.level)
	unit.max_hp += hp
	unit.hp += hp
	if unit.data == null: # You have no ATTACK, MAGIC or DEFENSE of your own.
		unit.strength += data.your_strength(level, sim.world)
	else:
		unit.attack += CardData.gear_points(data.bonus_attack_per_level, level, unit.level)
		unit.skill_magic += CardData.gear_points(data.bonus_magic_per_level, level, unit.level)
		unit.skill_armor += CardData.gear_points(data.bonus_defense_per_level, level, unit.level)
	if data.gear_rule != &"":
		unit.gear_rules[data.gear_rule] = maxi(int(unit.gear_rules.get(data.gear_rule, 0)), level)
	var mods := data.gear_stats(level)
	for key: String in data.gear_values:
		var points := CardData.gear_points(data.gear_values[key], level, unit.level)
		if key in MODS:
			mods[key] = float(mods.get(key, 0.0)) + points
		else:
			unit.gear_amounts[data.gear_rule] = maxi(int(unit.gear_amounts.get(data.gear_rule, 0)), points)
	if not mods.is_empty():
		sim.add_mod(unit, "gear:%s" % data.id, mods, 0.0)
