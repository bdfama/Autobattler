class_name HeroClassData
extends Resource
## One of the six hero classes (data/hero_classes): level 1 stats, growth per level and
## whom its skills reach. Every hero takes its numbers from here, so balance lives in six
## files. HeroSkill holds the skill templates.

## Who a skill reaches.
enum Reach {
	NEAREST, ## The front enemy.
	MARKED, ## A marked enemy, else the front one.
	REAR, ## Enemies in the two rearmost occupied rows.
	LOWEST_HP,
	ADJACENT, ## Enemies next to the caster, else the front one.
	LINE, ## Every enemy in the target's column.
	CONE, ## The target and enemies beside or behind it.
	WIDE, ## Enemies within 2 cells of the target.
	ALL_ENEMIES,
	SELF,
	WEAKEST_ALLY,
	SELF_AND_ADJACENT,
	ALL_ALLIES,
}
## Stats the skills scale with.
enum Scaling { STRENGTH, STRENGTH_CRIT, MAGIC, MAGIC_DEFENSE, DEFENSE_HP }
## When skills are stronger (rules.timing_bonus): in the opening, after it, or never.
enum Timing { FLEXIBLE, RUSH, STALL }

const REACH_TEXT := {
	Reach.NEAREST: "the front enemy", Reach.MARKED: "a marked enemy", Reach.REAR: "the rear enemies",
	Reach.LOWEST_HP: "the lowest-HP enemy", Reach.ADJACENT: "adjacent enemies", Reach.LINE: "enemies in a line",
	Reach.CONE: "enemies in a cone", Reach.WIDE: "enemies in a wide area", Reach.ALL_ENEMIES: "all enemies",
	Reach.SELF: "itself", Reach.WEAKEST_ALLY: "the weakest hero in range", Reach.SELF_AND_ADJACENT: "itself and adjacent heroes",
	Reach.ALL_ALLIES: "all heroes in range",
}

@export var id: StringName
@export var unit_class: UnitData.UnitClass = UnitData.UnitClass.WARRIOR
@export var preferred_zone: UnitData.Zone = UnitData.Zone.FRONT
@export_multiline var role: String = ""

@export_group("Level 1 stats")
@export var max_hp: int = 700
@export var attack: int = 70
@export var attack_interval: float = 1.0
@export var attack_range: int = 1
@export var crit_chance: int = 5
## Hidden inputs of the skill power (skill_power); never a stat of the unit, never shown.
@export var magic_power: int = 0
@export var armor: int = 0
## Block at the start of the fight, percent of max HP.
@export var block_percent: int = 0
@export var start_mana: int = 0
## Mana per second.
@export var mana_regen: float = 1.0
## Percent of max HP per second.
@export var hp_regen: float = 0.0

@export_group("Growth per level")
## HP and attack: percent of the level 1 value. The others: points.
@export var hp_growth: int = 70
@export var attack_growth: int = 70
@export var crit_growth: int = 1
@export var magic_growth: int = 2
@export var armor_growth: int = 1
@export var block_growth: int = 0
@export var start_mana_growth: int = 3
@export var mana_regen_growth: float = 0.2
@export var hp_regen_growth: float = 0.1
## UI bridge: retired numbers that screens still read; no rule uses them.
var magic_resist_growth: int = 0
var resist_growth: int = 0

@export_group("Skills")
## How far from its cell a hero casts its skills, in cells (player side).
@export var cast_range: float = 3.0
@export var skill_mana: int = 40
@export var timing: Timing = Timing.FLEXIBLE
@export var scaling: Scaling = Scaling.STRENGTH
## Multiplies the power that the scaling stats give; the main balance knob of a class.
@export var power_factor: float = 1.0
## Kind of damage of the skills in the damage monitor (attacks or magic).
@export var magic_damage: bool = false
## Shapes of the damaging skills, used in turn (HeroSkill.shape_of). The player aims them.
@export var shapes: Array[CardData.AimShape] = [CardData.AimShape.CIRCLE]
## Scales the radius of this class's circles.
@export var circle_scale: float = 1.0
@export var support_reach: Reach = Reach.SELF
## Part of the power each target gets; lower for skills that reach many.
@export var support_share: float = 1.0


## Skill power of a unit with these stats: 1.0 power in HeroSkill.TEMPLATES is this much
## damage, healing or block.
func skill_power(p_attack: float, crit: int, magic: int, p_armor: int, hp: float, level: int) -> float:
	var value := p_attack
	match scaling:
		Scaling.STRENGTH_CRIT:
			value = p_attack * (1.0 + crit / 100.0)
		Scaling.MAGIC:
			value = 70.0 * (1.0 + 0.7 * (level - 1)) * (1.0 + magic / 100.0)
		Scaling.MAGIC_DEFENSE:
			value = 60.0 * (1.0 + 0.7 * (level - 1)) * (1.0 + (magic + p_armor) / 100.0)
		Scaling.DEFENSE_HP:
			value = 0.06 * hp * (1.0 + p_armor / 100.0)
	return value * power_factor
