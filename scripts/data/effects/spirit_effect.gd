class_name SpiritEffect
extends Effect
## A Spirit fights for you for some turns, with or without any hero. HP and ATTACK grow with the world
## like card damage.

const SPIRIT_CALL := "res://data/hero_moves/spirit_call.tres"

@export var hp: float = 60.0
@export var hp_per_level: float = 27.0
@export var attack: float = 15.0
@export var attack_per_level: float = 7.0
@export var turns: int = 2


func _init() -> void:
	target = Target.YOU # Nothing to aim at or click.


func apply(sim: BattleSim, _source: BattleUnit, level: int, _focus: BattleUnit = null) -> void:
	var core := sim.wisp_cards.ensure_summons(sim)
	var made := {"unit": sim.commander, "data": load(SPIRIT_CALL), "turns": turns, "magic": false,
		"source": sim.current_source(),
		"element": sim._current_element, "body": sim._current_element}
	var front := Vector2((BattleSim.BOARD_WIDTH - 1) / 2.0, BattleSim.PLAYER_FIRST_ROW)
	core.moves.summon_spirit(core, sim, made, front, roundi((hp + hp_per_level * level) * sim.card_power),
		roundi((attack + attack_per_level * level) * sim.card_power))


func describe(level: int) -> String:
	return "A Spirit fights for you for %d turns: %d HP, %d ATTACK" % [turns,
		roundi(hp + hp_per_level * level), roundi(attack + attack_per_level * level)]
