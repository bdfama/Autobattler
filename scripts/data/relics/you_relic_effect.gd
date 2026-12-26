class_name YouRelicEffect
extends RelicEffect
## Buffs You, the player as a fighter.

@export var strength_per_world: int = 0
@export var hp_per_world: int = 0
@export var slots: int = 0
## Extra Strength that only counts with no heroes on the board.
@export var solo_strength_per_world: int = 0
@export var leech_per_world: int = 0


func you_strength(hero_count: int, world: int) -> int:
	return (strength_per_world + (solo_strength_per_world if hero_count == 0 else 0)) * world


func you_hp(world: int) -> int:
	return hp_per_world * world


func you_slots() -> int:
	return slots


func you_leech(world: int) -> int:
	return leech_per_world * world


func describe() -> String:
	var parts: PackedStringArray = []
	if strength_per_world != 0:
		parts.append("+%d Strength per world for %s" % [strength_per_world, PlayerClassData.card_name()])
	if hp_per_world != 0:
		parts.append("+%d HP per world for %s" % [hp_per_world, PlayerClassData.card_name()])
	if slots != 0:
		parts.append("+%d gear slot%s for %s" % [slots, "" if slots == 1 else "s", PlayerClassData.card_name()])
	if solo_strength_per_world != 0:
		parts.append("+%d Strength per world for %s with no heroes" % [solo_strength_per_world, PlayerClassData.card_name()])
	if leech_per_world != 0:
		parts.append("Heal %d HP per world with every hit %s deals" % [leech_per_world, PlayerClassData.card_name()])
	return ". ".join(parts)
