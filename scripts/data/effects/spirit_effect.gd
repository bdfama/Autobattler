class_name SpiritEffect
extends Effect
## A Spirit fights for you for some turns, with or without any hero. HP and ATTACK grow with the world
## like card damage.

const SPIRIT_CALL := "res://data/hero_moves/spirit_call.tres"

@export var hp: float = 40.0
@export var hp_per_level: float = 18.0
@export var attack: float = 15.0
@export var attack_per_level: float = 7.0
@export var turns: int = 2
@export var count: int = 1
## Elder Spirit: every enemy attacks it.
@export var elder: bool = false
## Army of the Fallen: a unit that died comes back, so only the highest cap counts (SpiritRules).
var returned: bool = false


func _init() -> void:
	target = Target.YOU # Nothing to aim at or click.


func apply(sim: BattleSim, _source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	for i in count:
		summon(sim, level, sim.current_source(), sim._current_element)


## One Spirit of this kind, booked on `source`; null when there is no room.
func summon(sim: BattleSim, level: int, source: Dictionary, element: CardData.Element) -> BattleUnit:
	var core := sim.wisp_cards.ensure_summons(sim)
	var made := {"unit": sim.commander, "data": load(SPIRIT_CALL), "turns": turns, "magic": false,
		"source": source, "element": element, "body": element, "elder": elder, "returned": returned}
	var front := Vector2((BattleSim.BOARD_WIDTH - 1) / 2.0, BattleSim.PLAYER_FIRST_ROW)
	return core.moves.summon_spirit(core, sim, made, front, roundi((hp + hp_per_level * level) * sim.card_power),
		roundi((attack + attack_per_level * level) * sim.card_power))


func describe(level: int) -> String:
	var health := roundi(hp + hp_per_level * level)
	var bite := roundi(attack + attack_per_level * level)
	if elder:
		return "A big Spirit fights for you for %d turns: %d HP, %d ATTACK. All enemies attack it" % [turns, health, bite]
	if count > 1:
		return "%d Spirits fight for you for %d turns: %d HP, %d ATTACK each" % [count, turns, health, bite]
	return "A Spirit fights for you for %d turns: %d HP, %d ATTACK" % [turns, health, bite]
