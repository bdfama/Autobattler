class_name GameRules
extends Resource
## All tunable numbers of a run in one place: data/rules.tres.

@export_group("Player")
@export var energy_per_round: int = 3
## During a fight you get +1 energy every this many seconds. 0 = off.
@export var energy_regen_seconds: int = 5
@export var max_energy: int = 10

@export_group("Cards")
@export var deck_size: int = 20
@export var max_spell_copies: int = 3
@export var base_hand_size: int = 5
## You draw one extra card every this many floors.
@export var floors_per_extra_card: int = 3
@export var default_deck: Array[CardData] = []

@export_group("Levels")
@export var max_level: int = 4
## HP and attack multiplier per level (index 0 = level 1).
@export var level_multipliers: Array[float] = [1.0, 1.6, 2.4, 3.4]
## Extra damage for heroes standing in their preferred zone (0.2 = +20%).
@export var zone_bonus: float = 0.2

@export_group("Map")
@export var map_floors: int = 10
## Enemy HP and attack grow by this much per floor (0.05 = +5%).
@export var enemy_scaling_per_floor: float = 0.05

@export_group("Battle")
## Mana a unit with an ability gains per attack and when it is hit.
@export var mana_per_attack: int = 10
@export var mana_per_hit: int = 5
## Mana the elite leader needs before it curses you.
@export var elite_curse_mana: int = 100
## Enemies hitting you directly deal this part of their attack (0.25 = 25%).
@export var player_damage_factor: float = 0.25
## After this many seconds every enemy also chips the player each second.
@export var overtime_seconds: int = 45
## After this many seconds the fight ends as a retreat (no reward).
@export var max_battle_seconds: int = 120

@export_group("Services")
@export var remove_price: int = 50
## Shop price to cleanse one affliction (curse from an elite).
@export var cleanse_price: int = 60
@export var rest_heal_percent: int = 30
@export var relic_price: int = 120


func level_multiplier(level: int) -> float:
	return level_multipliers[clampi(level - 1, 0, level_multipliers.size() - 1)]


func hand_size(floor_number: int) -> int:
	return base_hand_size + floor_number / maxi(floors_per_extra_card, 1)
