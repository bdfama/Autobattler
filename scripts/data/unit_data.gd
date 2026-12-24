class_name UnitData
extends Resource
## Stats of a unit on the board: a hero (placed by a hero card) or an enemy.
## Stats are for level 1; GameRules.level_multipliers scales HP and attack per level.

enum UnitClass { WARRIOR, SENTINEL, RANGER, MAGE, ASSASSIN, BEAST, CLERIC }
## Heroes are Nature or Mech; one of each can merge.
enum HeroType { NONE, NATURE, MECH }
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
## Size of the body on the board compared to other units; bosses are larger. Looks only.
@export_range(1.0, 2.0, 0.5) var board_scale: float = 1.0

@export_group("Stats")
@export var max_hp: int = 500
@export var attack: int = 50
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
@export_range(-50, 75) var earth_resist: int = 0
@export_range(-50, 75) var fire_resist: int = 0
@export_range(-50, 75) var dark_resist: int = 0
@export_range(-50, 75) var lightning_resist: int = 0
@export_range(-50, 75) var light_resist: int = 0

@export_group("Hero")
## Set for heroes: stats, growth and skills come from the class (see use_class).
@export var hero_class: HeroClassData
@export var hero_type: HeroType = HeroType.NONE
@export var theme: String = ""
## One entry per HeroSkill template.
@export var skill_names: PackedStringArray = []
@export var skill_statuses: Array[int] = []
@export var skill_buffs: Array[int] = []

@export_group("Totem")
## A dummy piece of the Mage: it has HP and draws attacks, but never walks, attacks or casts.
@export var totem: bool = false
## What it does (TotemRules); empty = it only takes hits.
@export var totem_rule: StringName
## Numbers of the rule at level 1; "<key>_up" is added per level.
@export var totem_values: Dictionary = {}
## Card text; {key} shows the number at the level.
@export_multiline var totem_text: String = ""

@export_group("Abilities")
## Effects applied to the target on every hit, e.g. ApplyStatus Burn 1.
@export var on_hit_effects: Array[Effect] = []
## Active ability, cast when mana is full. Mana comes from attacking and being hit.
@export var ability_name: String = ""
## Mana needed to cast the ability. 0 = no ability.
@export var ability_mana: int = 0
## Effects of the ability. Source is this unit; ENEMY hits its current target.
@export var ability_effects: Array[Effect] = []


## Basic attacks in one turn: the attack interval as a whole number of hits.
static func hits_in_turn(interval: float, turn_seconds: float = GameRules.TURN_SECONDS,
		tempo: float = -1.0) -> int:
	return maxi(roundi(turn_seconds / (interval * (attack_tempo if tempo < 0.0 else tempo))), 1)


func hits_per_turn(turn_seconds: float = GameRules.TURN_SECONDS) -> int:
	return hits_in_turn(attack_interval, turn_seconds)


## Mana per second and percent of HP healed per second (heroes only).
var start_mana: int = 0
var mana_regen: float = 0.0
var hp_regen: float = 0.0


## Copies the class's level 1 stats, with a small twist per type and element. ContentLibrary
## calls this for every hero, so the class files are the only place with numbers.
func use_class() -> void:
	unit_class = hero_class.unit_class
	preferred_zone = hero_class.preferred_zone
	max_hp = hero_class.max_hp
	attack = hero_class.attack
	attack_interval = hero_class.attack_interval
	attack_range = hero_class.attack_range
	crit_chance = hero_class.crit_chance
	magic_power = hero_class.magic_power
	armor = hero_class.armor
	magic_resist = hero_class.magic_resist
	start_mana = hero_class.start_mana
	mana_regen = hero_class.mana_regen
	hp_regen = hero_class.hp_regen
	ability_mana = hero_class.skill_mana
	if hero_type == HeroType.NATURE:
		hp_regen += 0.3
	elif hero_type == HeroType.MECH:
		armor += 4
	match element:
		CardData.Element.FIRE:
			attack += 1
		CardData.Element.WATER:
			start_mana += 3
		CardData.Element.EARTH:
			max_hp = int(round(max_hp * 1.02))
		CardData.Element.DARK:
			crit_chance += 8
			attack += 1
			max_hp = int(round(max_hp * 1.15))
		CardData.Element.LIGHT:
			magic_resist += 6
			armor += 3
			max_hp = int(round(max_hp * 1.15))
		CardData.Element.LIGHTNING:
			mana_regen += 0.3
			crit_chance += 4


func type_name() -> String:
	return String(HeroType.keys()[hero_type]).capitalize()


## HP and attack at a level. `multiplier` is GameRules.level_multiplier, used without a class.
func hp_at(level: int, multiplier: float) -> float:
	return max_hp * (multiplier if hero_class == null else 1.0 + hero_class.hp_growth / 100.0 * (level - 1))


func attack_at(level: int, multiplier: float) -> float:
	return attack * (multiplier if hero_class == null else 1.0 + hero_class.attack_growth / 100.0 * (level - 1))


## Skill power of this hero on its own (no gear, no merge) at a level.
func skill_power_at(level: int) -> float:
	if hero_class == null:
		return 0.0
	var up := level - 1
	return hero_class.skill_power(attack_at(level, 1.0), crit_chance + hero_class.crit_growth * up,
		magic_power + hero_class.magic_growth * up, armor + hero_class.armor_growth * up, hp_at(level, 1.0), level)


## "Name: what it does" for the given skills.
func skill_lines(level: int, picks: Array[int], power: float = -1.0) -> PackedStringArray:
	var lines: PackedStringArray = []
	for index in picks:
		lines.append("%s: %s" % [skill_names[index], HeroSkill.describe(self, index, level, power if power >= 0.0 else skill_power_at(level))])
	return lines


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
		CardData.Element.EARTH:
			value = earth_resist
		CardData.Element.FIRE:
			value = fire_resist
		CardData.Element.DARK:
			value = dark_resist
		CardData.Element.LIGHT:
			value = light_resist
		CardData.Element.LIGHTNING:
			value = lightning_resist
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


func totem_value(key: String, level: int) -> float:
	return float(totem_values.get(key, 0)) + float(totem_values.get(key + "_up", 0)) * (level - 1)


func describe_totem(level: int) -> String:
	var numbers := {}
	for key: String in totem_values:
		if not key.ends_with("_up"):
			numbers[key] = str(snappedf(totem_value(key, level), 0.1)).trim_suffix(".0")
	return totem_text.format(numbers)
