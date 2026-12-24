class_name ClassStatRelicEffect
extends RelicEffect
## Heroes of one class get extra HP and/or Strength.

@export var unit_class: UnitData.UnitClass = UnitData.UnitClass.SENTINEL
## Ignore unit_class and buff every hero.
@export var all_classes: bool = false
@export var hp_percent: int = 30
@export var strength: int = 0
## UI bridge: the old name, still read by screens.
var attack_percent: int:
	get:
		return strength


func apply_to_hero(unit: BattleUnit) -> void:
	if not all_classes and unit.data.unit_class != unit_class:
		return
	unit.max_hp = int(round(unit.max_hp * (1.0 + hp_percent / 100.0)))
	unit.hp = unit.max_hp
	unit.strength += strength


func describe() -> String:
	var parts: PackedStringArray = []
	if hp_percent != 0:
		parts.append("+%d%% HP" % hp_percent)
	if strength != 0:
		parts.append("+%d Strength" % strength)
	var who := "Heroes" if all_classes else UnitData.class_name_of(unit_class) + "s"
	return "%s get %s" % [who, " and ".join(parts)]
