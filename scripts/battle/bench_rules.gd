class_name BenchRules
extends RefCounted
## Passives of the heroes on the bench (David): each gives the team something by its class.
## The number times the level of the benched hero, the same class stacks, a merged hero gives both its classes.

## Points per level of the benched hero. CLERIC: HP healed on the weakest at the end of each turn.
const VALUES := {
	UnitData.UnitClass.RANGER: 3,
	UnitData.UnitClass.SENTINEL: 2,
	UnitData.UnitClass.WARRIOR: 10,
	UnitData.UnitClass.MAGE: 3,
	UnitData.UnitClass.CLERIC: 7,
}
## Crit chance of the Assassin at level 1, 2 and 3.
const CRIT: Array[int] = [10, 15, 20]
const TEXTS := {
	UnitData.UnitClass.RANGER: "All heroes +%s ATTACK",
	UnitData.UnitClass.SENTINEL: "All heroes +%s DEFENSE",
	UnitData.UnitClass.ASSASSIN: "All heroes +%s%% Crit",
	UnitData.UnitClass.WARRIOR: "All heroes +%s HP",
	UnitData.UnitClass.MAGE: "All heroes +%s MAGIC",
	UnitData.UnitClass.CLERIC: "End of each turn: heal the weakest %s HP",
}

## Points per class of the bench as it is now.
var totals: Dictionary = {}
## Unit -> what was added to it, so that a new bench replaces the old one.
var _added: Dictionary = {}


static func classes_of(card: CardInstance) -> Array[int]:
	var result: Array[int] = [int(card.data.unit.unit_class)]
	if card.part != null and card.part.unit != null and not result.has(int(card.part.unit.unit_class)):
		result.append(int(card.part.unit.unit_class))
	return result


static func amounts(card: CardInstance) -> Dictionary:
	var out := {}
	if card == null or card.data == null or card.data.unit == null or card.data.is_totem():
		return out
	for unit_class in classes_of(card):
		if unit_class == UnitData.UnitClass.ASSASSIN:
			out[unit_class] = float(CRIT[clampi(card.level - 1, 0, CRIT.size() - 1)])
		elif VALUES.has(unit_class):
			out[unit_class] = float(VALUES[unit_class] * card.level)
	return out


## What this hero gives from the bench, for the screens; "" when nothing.
static func describe(card: CardInstance) -> String:
	var parts: PackedStringArray = []
	var given := amounts(card)
	for unit_class: int in given:
		parts.append(TEXTS[unit_class] % Effect.number(given[unit_class]))
	return ", ".join(parts)


func apply(sim: BattleSim, heroes: Array[CardInstance]) -> void:
	_revert()
	totals = {}
	var places := sim.rules.bench_places
	for card in heroes:
		if places <= 0:
			break
		if card == null or card.data == null or card.data.unit == null or card.data.is_totem():
			continue
		places -= 1
		var given := amounts(card)
		for unit_class: int in given:
			totals[unit_class] = float(totals.get(unit_class, 0.0)) + given[unit_class]
	for unit in sim.units:
		if unit.team == BattleSim.Team.PLAYER and not unit.is_totem() and not unit.summoned:
			_give(unit)


func on_turn_end(sim: BattleSim) -> void:
	var points := roundi(_total(UnitData.UnitClass.CLERIC))
	if points <= 0:
		return
	var weakest: BattleUnit = null
	for unit: BattleUnit in sim.living(BattleSim.Team.PLAYER) + ([sim.commander] as Array[BattleUnit]):
		if unit.is_alive() and not unit.is_totem() \
				and (weakest == null or float(unit.hp) / unit.max_hp < float(weakest.hp) / weakest.max_hp):
			weakest = unit
	if weakest != null and sim.wants_heal(weakest):
		sim.heal(weakest, points, weakest)


func _give(unit: BattleUnit) -> void:
	var added := {
		"attack": roundi(_total(UnitData.UnitClass.RANGER)),
		"armor": roundi(_total(UnitData.UnitClass.SENTINEL)),
		"crit": roundi(_total(UnitData.UnitClass.ASSASSIN)),
		"magic": roundi(_total(UnitData.UnitClass.MAGE)),
		"max_hp": roundi(_total(UnitData.UnitClass.WARRIOR)),
		"hp": 0,
	}
	var before := unit.hp
	var max_before := unit.max_hp
	unit.attack += added["attack"]
	unit.skill_armor += added["armor"]
	unit.crit_chance += added["crit"]
	unit.skill_magic += added["magic"]
	unit.max_hp += added["max_hp"]
	if unit.is_alive():
		unit.hp = roundi(float(before) * unit.max_hp / max_before)
		added["hp"] = unit.hp - before
	_added[unit] = added


func _revert() -> void:
	for unit: BattleUnit in _added:
		var added: Dictionary = _added[unit]
		unit.attack -= added["attack"]
		unit.skill_armor -= added["armor"]
		unit.crit_chance -= added["crit"]
		unit.skill_magic -= added["magic"]
		unit.max_hp -= added["max_hp"]
		if unit.is_alive():
			unit.hp = clampi(unit.hp - added["hp"], 1, unit.max_hp)
	_added = {}


func _total(unit_class: int) -> float:
	return float(totals.get(unit_class, 0.0))
