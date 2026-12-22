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


## Hooks during the fight return true when they did something (the relic's icon flashes).
## Every full second.
func on_second(_sim: BattleSim, _second: int) -> bool:
	return false


## After a basic attack of a hero or of You.
func on_attack(_sim: BattleSim, _unit: BattleUnit, _foe: BattleUnit) -> bool:
	return false


func on_enemy_died(_sim: BattleSim) -> bool:
	return false


## The first time a hero or You drops below half HP.
func on_half_hp(_sim: BattleSim, _unit: BattleUnit) -> bool:
	return false


func on_card_played(_sim: BattleSim) -> bool:
	return false


## Damage factor of a guaranteed crit on everyone's first attack; 0 = none.
func first_attack_crit() -> float:
	return 0.0


## HP percent the first falling hero keeps; 0 = none.
func cheat_death_percent() -> int:
	return 0


func describe() -> String:
	return ""
