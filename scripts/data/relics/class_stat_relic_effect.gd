class_name ClassStatRelicEffect
extends RelicEffect
## Heroes of one class get extra HP and/or Strength.

@export var unit_class: UnitData.UnitClass = UnitData.UnitClass.SENTINEL
## Ignore unit_class and buff every hero.
@export var all_classes: bool = false
@export var hp_per_world: int = 23
@export var strength_per_world: int = 0


func apply_to_hero(unit: BattleUnit, world: int) -> void:
	if not all_classes and unit.data.unit_class != unit_class:
		return
	unit.max_hp += hp_per_world * world
	unit.hp = unit.max_hp
	unit.strength += strength_per_world * world


func describe() -> String:
	var parts: PackedStringArray = []
	if hp_per_world != 0:
		parts.append("+%d HP per world" % hp_per_world)
	if strength_per_world != 0:
		parts.append("+%d Strength per world" % strength_per_world)
	var who := "Heroes" if all_classes else UnitData.class_name_of(unit_class) + "s"
	return "%s get %s" % [who, " and ".join(parts)]
