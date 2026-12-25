class_name HeroStats
extends RefCounted

## The stats of a hero as the screens show them outside a fight, items and merge included. The same sums
## as BattleSim makes at the start of a fight (test "hero_kits" compares them).

static var _plain_rules: GameRules


## {&"hp", &"attack", &"magic", &"defense", &"crit", &"attacks"} of a hero card.
static func of(card: CardInstance, rules: GameRules) -> Dictionary:
	var stats := _base(card.data.unit, card.level, rules)
	if card.part != null and card.part.unit != null:
		var other := _base(card.part.unit, card.level, rules)
		for key: StringName in stats:
			stats[key] = maxf(stats[key], other[key])
	var gear: Array[StringName] = []
	for item in card.items:
		_add_item(stats, item.data, item.level, gear)
		if item.part != null:
			_add_item(stats, item.part, item.part_level, gear)
	_finish(stats, gear)
	for key: StringName in stats:
		stats[key] = roundi(stats[key])
	return stats


static func _base(unit: UnitData, level: int, rules: GameRules) -> Dictionary:
	var up := level - 1
	var growth := unit.hero_class
	return {&"hp": roundf(unit.hp_at(level, 1.0)), &"attack": roundf(unit.attack_at(level, 1.0)),
		&"magic": float(unit.magic_power + (growth.magic_growth * up if growth != null else 0)),
		&"defense": float(unit.armor + (growth.armor_growth * up if growth != null else 0)),
		&"crit": float(unit.crit_chance + (growth.crit_growth * up if growth != null else 0)),
		&"attacks": float(UnitData.hits_in_turn(unit.attack_interval, rules.turn_seconds, rules.attack_tempo))}


static func _add_item(stats: Dictionary, data: CardData, level: int, gear: Array[StringName]) -> void:
	stats[&"attack"] += data.bonus_attack * level
	stats[&"hp"] += data.bonus_hp * level
	stats[&"hp"] += roundi(stats[&"hp"] * CardData.gear_percent(data.bonus_hp_percent, level) / 100.0)
	stats[&"attack"] += roundi(stats[&"attack"] * CardData.gear_percent(data.bonus_attack_percent, level) / 100.0)
	stats[&"magic"] += roundi(stats[&"magic"] * CardData.gear_percent(data.bonus_magic_percent, level) / 100.0)
	stats[&"defense"] += roundi(stats[&"defense"] * CardData.gear_percent(data.bonus_defense_percent, level) / 100.0)
	stats[&"crit"] += data.bonus_crit * level
	stats[&"attacks"] += data.bonus_attacks * level
	if data.gear_rule != &"":
		gear.append(data.gear_rule)


## Like HeroRules.finish_stats().
static func _finish(stats: Dictionary, gear: Array[StringName]) -> void:
	if gear.has(&"glass_heart"):
		stats[&"attack"] *= 2
		stats[&"magic"] *= 2
	for half: StringName in [&"glass_heart", &"twin_soul"]:
		if gear.has(half):
			stats[&"hp"] = maxi(int(stats[&"hp"]) / 2, 1)
	if gear.has(&"colossus_plate"):
		stats[&"attack"] += stats[&"defense"]
	if gear.has(&"duality_stone"):
		var both: float = stats[&"attack"] + stats[&"magic"]
		stats[&"attack"] = both
		stats[&"magic"] = both


## The stats that CARDs, SKILLs and ULTIMATEs are calculated from.
static func for_texts(card: CardInstance) -> Dictionary:
	if _plain_rules == null:
		_plain_rules = GameRules.new() # Only counts attacks, which no text uses.
	return of(card, _plain_rules)


## One line for the screens.
static func line(stats: Dictionary) -> String:
	return "HP %d   ATTACK %d   MAGIC %d   DEFENSE %d   CRIT %d%%   ATTACKS %d" % [stats[&"hp"], stats[&"attack"], stats[&"magic"],
		stats[&"defense"], stats[&"crit"], stats[&"attacks"]]
