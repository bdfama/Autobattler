class_name PerkData
extends Resource
## A level-up choice. When a hero or item card levels up, the player picks one of
## three perks. Hero perks buff that hero; gear perks buff the hero holding the skill.
## Spell perks change the spell itself.
## Run perks (gold, draw, energy) work while the card is in your deck.

@export var id: StringName
@export var display_name: String = "New Perk"
## Leave empty to build the text from the fields below.
@export_multiline var description: String = ""
@export var for_heroes: bool = true
@export var for_items: bool = true ## Items and skills.
@export var for_spells: bool = false ## Spells and player cards: works on every copy.
## Can be picked again on a later level-up of the same card.
@export var stackable: bool = true

@export_group("Unit stats")
@export var hp_per_level: int = 0 ## HP for each level of the hero.
@export var strength_per_level: int = 0 ## Strength for each level of the hero (+1 damage per hit per point).
@export var attacks_per_turn: float = 0.0 ## Extra attacks per turn.
@export var start_block: int = 0
## Status the unit starts each fight with (Thorns, Regen, Strength...).
@export var start_status: BattleUnit.Status = BattleUnit.Status.THORNS
@export var start_status_stacks: int = 0
@export var on_hit_effects: Array[Effect] = []
## A fight rule of its own, handled by PerkRules.
@export var rule: StringName
## One of the PASSIVEs that heroes with their own CARDs choose from.
@export var passive: bool = false
## The SKILL (HeroMoveData) it gives, only to its class.
@export var skill: StringName
## The CARD or ULTIMATE (HeroMoveData) of one hero that this choice gives (data/perks/card_<id>).
@export var card: StringName
## Of a PASSIVE: a hero of one of these classes (UnitData.UnitClass) or of this element draws it.
@export var pool_classes: Array[int] = []
@export var pool_element: int = -1 ## CardData.Element; -1 = none.

@export_group("Run bonuses")
@export var gold_per_win: int = 0
@export var draw_bonus: int = 0
@export var energy_bonus: int = 0

@export_group("Spell upgrades")
@export var spell_levels: int = 0 ## Extra levels for the effects of the spell.
@export var spell_cost: int = 0 ## Energy cost change, e.g. -1.
@export var spell_echo: int = 0 ## Extra times the spell is cast.
@export var cast_effects: Array[Effect] = [] ## Also happens when the spell is cast.


func fits(kind: CardData.Kind) -> bool:
	match kind:
		CardData.Kind.HERO:
			return for_heroes
		CardData.Kind.ITEM, CardData.Kind.SKILL:
			return for_items
		CardData.Kind.SPELL, CardData.Kind.PLAYER:
			return for_spells
	return false


## Applies the unit part of the perk to a hero in battle.
func apply_to_unit(unit: BattleUnit) -> void:
	if hp_per_level != 0:
		unit.max_hp += hp_per_level * unit.level
		unit.hp = unit.max_hp
	unit.strength += strength_per_level * unit.level
	unit.bonus_hits += attacks_per_turn
	if start_block > 0:
		unit.block += start_block
	if start_status_stacks > 0:
		unit.change_status(start_status, start_status_stacks)
	unit.on_hit_effects.append_array(on_hit_effects)
	if rule != &"":
		unit.perk_rules[rule] = display_name


## The text for this hero: a SKILL shows its sum. `stats` as in HeroMoveData.describe_with().
func text_for(stats: Dictionary) -> String:
	var move := move_of()
	return build_description() if move == null else move.describe_with(stats)


## The SKILL, CARD or ULTIMATE it gives; null for a PASSIVE and other perks.
func move_of() -> HeroMoveData:
	var move_id := skill if skill != &"" else card
	return HeroMoveData.by_id(move_id) if move_id != &"" else null


func build_description() -> String:
	if skill != &"" or card != &"":
		return text_for({})
	if description != "":
		return description
	var parts: PackedStringArray = []
	if hp_per_level != 0:
		parts.append("+%d HP per hero level" % hp_per_level)
	if strength_per_level != 0:
		parts.append("+%d Strength per hero level" % strength_per_level)
	if attacks_per_turn != 0.0:
		parts.append(GameRules.attacks_text(attacks_per_turn))
	if start_block > 0:
		parts.append("Start each fight with %d Block" % start_block)
	if start_status_stacks > 0:
		parts.append("Start each fight with %d %s" % [start_status_stacks, BattleUnit.STATUS_NAMES[start_status]])
	for effect in on_hit_effects:
		if effect != null:
			parts.append("On hit: " + effect.describe(0))
	if gold_per_win > 0:
		parts.append("+%d gold after each won fight" % gold_per_win)
	if draw_bonus > 0:
		parts.append("Draw %d extra card%s each fight, hand limit +%d" % [draw_bonus, "" if draw_bonus == 1 else "s", draw_bonus])
	if energy_bonus > 0:
		parts.append("+%d energy each fight" % energy_bonus)
	if spell_levels > 0:
		parts.append("Much stronger effect (+%d levels)" % spell_levels)
	if spell_cost < 0:
		parts.append("Costs %d less energy" % -spell_cost)
	if spell_echo > 0:
		parts.append("Casts one more time")
	for effect in cast_effects:
		if effect != null:
			var text := effect.describe(0)
			parts.append("When cast: " + text[0].to_lower() + text.substr(1))
	return ". ".join(parts) + "."
