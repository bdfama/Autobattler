class_name ClassStatRelicEffect
extends RelicEffect
## Heroes of one class get extra HP and/or attack.

@export var unit_class: UnitData.UnitClass = UnitData.UnitClass.GUARDIAN
@export var hp_percent: int = 30
@export var attack_percent: int = 0


func apply_to_hero(unit: BattleUnit) -> void:
	if unit.data.unit_class != unit_class:
		return
	unit.max_hp = int(round(unit.max_hp * (1.0 + hp_percent / 100.0)))
	unit.hp = unit.max_hp
	unit.attack = int(round(unit.attack * (1.0 + attack_percent / 100.0)))


func describe() -> String:
	var parts: PackedStringArray = []
	if hp_percent != 0:
		parts.append("+%d%% HP" % hp_percent)
	if attack_percent != 0:
		parts.append("+%d%% attack" % attack_percent)
	return "%ss get %s" % [UnitData.class_name_of(unit_class), " and ".join(parts)]
