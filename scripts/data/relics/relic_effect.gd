class_name RelicEffect
extends Resource
## Base class for one passive rule of a relic. Override only the hooks you need.


## Extra cards drawn at the start of each fight.
func draw_bonus() -> int:
	return 0


## Extra energy each fight.
func energy_bonus() -> int:
	return 0


## Damage multiplier for damage of this element dealt by the player's side.
func damage_multiplier(_element: CardData.Element) -> float:
	return 1.0


## Percent more attack for You.
func you_attack_percent(_hero_count: int) -> int:
	return 0


## Percent more HP for You during fights.
func you_hp_percent() -> int:
	return 0


## Extra gear slots for You (used by RunState).
func you_slots() -> int:
	return 0


## Percent of the damage You deal that heals You.
func you_lifesteal_percent() -> int:
	return 0


## Change a hero's stats when the fight starts.
func apply_to_hero(_unit: BattleUnit) -> void:
	pass


## Runs once when the fight starts (e.g. give the player Thorns).
func on_battle_start(_sim: BattleSim) -> void:
	pass


func describe() -> String:
	return ""
