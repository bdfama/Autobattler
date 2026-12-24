class_name YouRelicEffect
extends RelicEffect
## Buffs You, the player as a fighter.

@export var strength: int = 0
@export var hp_percent: int = 0
@export var slots: int = 0
## Extra Strength that only counts with no heroes on the board.
@export var solo_strength: int = 0
@export var lifesteal_percent: int = 0


func you_strength(hero_count: int) -> int:
	return strength + (solo_strength if hero_count == 0 else 0)


func you_hp_percent() -> int:
	return hp_percent


func you_slots() -> int:
	return slots


func you_lifesteal_percent() -> int:
	return lifesteal_percent


func describe() -> String:
	var parts: PackedStringArray = []
	if strength != 0:
		parts.append("+%d Strength for you" % strength)
	if hp_percent != 0:
		parts.append("+%d%% HP for you" % hp_percent)
	if slots != 0:
		parts.append("+%d gear slot%s for you" % [slots, "" if slots == 1 else "s"])
	if solo_strength != 0:
		parts.append("+%d Strength for you with no heroes" % solo_strength)
	if lifesteal_percent != 0:
		parts.append("Heal %d%% of the damage you deal" % lifesteal_percent)
	return ". ".join(parts)
