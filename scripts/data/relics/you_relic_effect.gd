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
		parts.append("+%d Strength per world for you" % strength_per_world)
	if hp_per_world != 0:
		parts.append("+%d HP per world for you" % hp_per_world)
	if slots != 0:
		parts.append("+%d gear slot%s for you" % [slots, "" if slots == 1 else "s"])
	if solo_strength_per_world != 0:
		parts.append("+%d Strength per world for you with no heroes" % solo_strength_per_world)
	if leech_per_world != 0:
		parts.append("Heal %d HP per world with every hit you deal" % leech_per_world)
	return ". ".join(parts)
