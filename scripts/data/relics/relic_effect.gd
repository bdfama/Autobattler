class_name RelicEffect
extends Resource
## Base class for one passive rule of a relic. Override only the hooks you need.


## Extra cards drawn at the start of each fight.
func draw_bonus() -> int:
	return 0


## Most cards you can hold; 0 = no change.
func hand_limit() -> int:
	return 0


## Extra energy each fight.
func energy_bonus() -> int:
	return 0


## Damage multiplier for damage of this element dealt by the player's side.
func damage_multiplier(_element: CardData.Element) -> float:
	return 1.0


## Strength for You.
func you_strength(_hero_count: int, _world: int) -> int:
	return 0


## More HP for You during fights in this world.
func you_hp(_world: int) -> int:
	return 0


## Extra gear slots for You (used by RunState).
func you_slots() -> int:
	return 0


## HP You heal with every hit you deal in this world.
func you_leech(_world: int) -> int:
	return 0


## Change a hero's stats when the fight starts.
func apply_to_hero(_unit: BattleUnit, _world: int) -> void:
	pass


## Runs once when the fight starts (e.g. give the player Thorns).
func on_battle_start(_sim: BattleSim) -> void:
	pass


## Hooks during the fight return true when they did something (the relic's icon flashes).
## Every full second.
func on_turn(_sim: BattleSim, _turn: int) -> bool:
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


## HP the first falling hero keeps in this world; 0 = none.
func cheat_death_hp(_world: int) -> int:
	return 0


func describe() -> String:
	return ""
