class_name YouRelicEffect
extends RelicEffect
## Buffs You, the player as a fighter.

@export var attack_percent: int = 0
@export var hp_percent: int = 0
@export var slots: int = 0
## Extra attack that only counts with no heroes on the board.
@export var solo_attack_percent: int = 0
@export var lifesteal_percent: int = 0


func you_attack_percent(hero_count: int) -> int:
	return attack_percent + (solo_attack_percent if hero_count == 0 else 0)


func you_hp_percent() -> int:
	return hp_percent


func you_slots() -> int:
	return slots


func you_lifesteal_percent() -> int:
	return lifesteal_percent


func describe() -> String:
	var parts: PackedStringArray = []
	if attack_percent != 0:
		parts.append("+%d%% attack for you" % attack_percent)
	if hp_percent != 0:
		parts.append("+%d%% HP for you" % hp_percent)
	if slots != 0:
		parts.append("+%d gear slot%s for you" % [slots, "" if slots == 1 else "s"])
	if solo_attack_percent != 0:
		parts.append("+%d%% attack for you with no heroes" % solo_attack_percent)
	if lifesteal_percent != 0:
		parts.append("Heal %d%% of the damage you deal" % lifesteal_percent)
	return ". ".join(parts)
