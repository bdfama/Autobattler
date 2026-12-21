class_name PerkData
extends Resource
## A level-up choice. When a hero or item card levels up, the player picks one of
## three perks. Hero perks buff that hero; item perks buff the hero holding the item.
## Run perks (gold, draw, energy) work while the card is in your deck.

@export var id: StringName
@export var display_name: String = "New Perk"
## Leave empty to build the text from the fields below.
@export_multiline var description: String = ""
@export var for_heroes: bool = true
@export var for_items: bool = true
## Can be picked again on a later level-up of the same card.
@export var stackable: bool = true

@export_group("Unit stats")
@export var hp_percent: int = 0
@export var attack_percent: int = 0
@export var attack_speed_percent: int = 0
@export var start_block: int = 0
## Status the unit starts each fight with (Thorns, Regen, Strength...).
@export var start_status: BattleUnit.Status = BattleUnit.Status.THORNS
@export var start_status_stacks: int = 0
@export var on_hit_effects: Array[Effect] = []

@export_group("Run bonuses")
@export var gold_per_win: int = 0
@export var draw_bonus: int = 0
@export var energy_bonus: int = 0


func fits(kind: CardData.Kind) -> bool:
	return (kind == CardData.Kind.HERO and for_heroes) or (kind == CardData.Kind.ITEM and for_items)


## Applies the unit part of the perk to a hero in battle.
func apply_to_unit(unit: BattleUnit) -> void:
	if hp_percent != 0:
		unit.max_hp = int(round(unit.max_hp * (1.0 + hp_percent / 100.0)))
		unit.hp = unit.max_hp
	if attack_percent != 0:
		unit.attack = maxi(int(round(unit.attack * (1.0 + attack_percent / 100.0))), 1)
	if attack_speed_percent != 0:
		unit.attack_ticks = maxi(int(round(unit.attack_ticks * maxf(1.0 - attack_speed_percent / 100.0, 0.2))), 1)
	if start_block > 0:
		unit.block += start_block
	if start_status_stacks > 0:
		unit.change_status(start_status, start_status_stacks)
	unit.on_hit_effects.append_array(on_hit_effects)


func build_description() -> String:
	if description != "":
		return description
	var parts: PackedStringArray = []
	if hp_percent != 0:
		parts.append("+%d%% HP" % hp_percent)
	if attack_percent != 0:
		parts.append("+%d%% attack" % attack_percent)
	if attack_speed_percent != 0:
		parts.append("+%d%% attack speed" % attack_speed_percent)
	if start_block > 0:
		parts.append("Start each fight with %d block" % start_block)
	if start_status_stacks > 0:
		parts.append("Start each fight with %d %s" % [start_status_stacks, BattleUnit.STATUS_NAMES[start_status]])
	for effect in on_hit_effects:
		if effect != null:
			parts.append("On hit: " + effect.describe(0))
	if gold_per_win > 0:
		parts.append("+%d gold after each won fight" % gold_per_win)
	if draw_bonus > 0:
		parts.append("Draw %d extra card%s each fight" % [draw_bonus, "" if draw_bonus == 1 else "s"])
	if energy_bonus > 0:
		parts.append("+%d energy each fight" % energy_bonus)
	return ". ".join(parts) + "."
