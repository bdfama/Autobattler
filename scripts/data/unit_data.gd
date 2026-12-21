class_name UnitData
extends Resource
## Stats of a unit on the board: a hero (placed by a hero card) or an enemy.
## Stats are for level 1; GameRules.level_multipliers scales HP and attack per level.

enum UnitClass { WARRIOR, GUARDIAN, RANGER, MAGE, ROGUE, BEAST }
enum Zone { FRONT, MIDDLE, BACK }

## GameRules.attack_tempo, set by ContentLibrary so texts show the speed used in fights.
static var attack_tempo: float = 1.0

@export var id: StringName
@export var display_name: String = "New Unit"
@export var element: CardData.Element = CardData.Element.NEUTRAL
@export var unit_class: UnitClass = UnitClass.WARRIOR
## Heroes in this zone of the board get the zone bonus (GameRules.zone_bonus).
@export var preferred_zone: Zone = Zone.FRONT
## 48x48 sprite. Empty = colored placeholder.
@export var art: Texture2D
## Optional animated sprite with "idle" (loop) and "hit" animations; replaces `art` on the board.
@export var sprite_frames: SpriteFrames

@export_group("Stats")
@export var max_hp: int = 50
@export var attack: int = 5
## Seconds between attacks.
@export_range(0.2, 5.0, 0.1) var attack_interval: float = 1.0
## 1 = melee (next cell). Range counts cells in any direction, diagonals included.
@export_range(1, 9) var attack_range: int = 1
## Seconds per step when walking to a target.
@export_range(0.1, 3.0, 0.1) var move_interval: float = 0.5

@export_group("Combat stats")
## Chance in percent that a basic attack is a critical hit (rules.crit_multiplier damage).
@export_range(0, 100) var crit_chance: int = 5
## Bonus in percent to damage from abilities and skills.
@export_range(0, 200) var magic_power: int = 0
## Damage resistance in percent against basic attacks and on-hit damage.
@export_range(-50, 75) var armor: int = 0
## Magic resistance in percent against abilities, skills and spells.
@export_range(-50, 75) var magic_resist: int = 0
## Elemental resistances in percent (negative = weakness). Units also resist their own
## element by rules.own_element_resist.
@export_range(-50, 75) var water_resist: int = 0
@export_range(-50, 75) var nature_resist: int = 0
@export_range(-50, 75) var fire_resist: int = 0
@export_range(-50, 75) var shadow_resist: int = 0

@export_group("Abilities")
## Effects applied to the target on every hit, e.g. ApplyStatus Burn 1.
@export var on_hit_effects: Array[Effect] = []
## Active ability, cast when mana is full. Mana comes from attacking and being hit.
@export var ability_name: String = ""
## Mana needed to cast the ability. 0 = no ability.
@export var ability_mana: int = 0
## Effects of the ability. Source is this unit; ENEMY hits its current target.
@export var ability_effects: Array[Effect] = []


func has_ability() -> bool:
	return ability_mana > 0 and not ability_effects.is_empty()


func ability_text(level: int = 1) -> String:
	if not has_ability():
		return ""
	var parts: PackedStringArray = []
	for effect in ability_effects:
		if effect != null:
			parts.append(effect.describe(level - 1))
	return "%s (%d mana): %s." % [ability_name, ability_mana, ". ".join(parts)]


## Resistance in percent against `against` (an element), including the own-element bonus.
func resist_for(against: CardData.Element, own_bonus: int) -> int:
	var value := 0
	match against:
		CardData.Element.WATER:
			value = water_resist
		CardData.Element.NATURE:
			value = nature_resist
		CardData.Element.FIRE:
			value = fire_resist
		CardData.Element.SHADOW:
			value = shadow_resist
		_:
			return 0
	if against == element:
		value += own_bonus
	return value


static func class_name_of(value: UnitClass) -> String:
	return UnitClass.keys()[value].capitalize()


static func zone_name(value: Zone) -> String:
	return Zone.keys()[value].capitalize()


func describe() -> String:
	var text := "%s %s · best in %s\nHP %d · ATK %d · every %.1fs · range %d" % [
		CardData.element_name(element), class_name_of(unit_class), zone_name(preferred_zone).to_lower(),
		max_hp, attack, attack_interval * attack_tempo, attack_range]
	for effect in on_hit_effects:
		if effect != null:
			text += "\nOn hit: " + effect.describe(0)
	return text
