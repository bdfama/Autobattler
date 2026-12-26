class_name Effect
extends Resource
## Base class for one building block of a card or enemy action.
## Combine several effects on a card to build its behaviour.
## To add a new kind of effect: extend this class, override apply() and describe().

enum Target {
	ENEMY, ## The unit being hit (on-hit effects), else the nearest / front-most enemy.
	RANDOM_ENEMY, ## A random living enemy.
	ALL_ENEMIES, ## Every living enemy.
	SELF, ## The caster. For spells this is you, the player.
	ALL_ALLIES, ## Every living hero on your side (not the player).
	WEAKEST_ALLY, ## The hero with the lowest HP.
	WEAKEST_ENEMY, ## The enemy with the lowest share of its HP left.
	STRONGEST_ENEMY, ## The enemy with the highest attack.
	FULLEST_ENEMY, ## The enemy with the most share of its mana bar filled.
	STRONGEST_ALLY, ## The hero with the highest attack.
	ALLY, ## The hero nearest the center of the circle.
	YOU, ## The player, whatever the card is aimed at.
}

const ENEMY_TARGETS: Array[Target] = [Target.ENEMY, Target.RANDOM_ENEMY, Target.ALL_ENEMIES,
	Target.WEAKEST_ENEMY, Target.STRONGEST_ENEMY, Target.FULLEST_ENEMY]

## Targets that are one or a few enemies the player can choose from.
const PICKED_ENEMIES: Array[Target] = [Target.ENEMY, Target.WEAKEST_ENEMY, Target.STRONGEST_ENEMY, Target.FULLEST_ENEMY]

@export var target: Target = Target.ENEMY
## How many units the single-unit targets pick (ignored by SELF and ALL_*).
@export var target_count: int = 1
## Card level from which this effect works: what a card without a growing number gains.
@export var from_level: int = 1
## A SELF effect of a player card: its text is about the Player and shows HP, not points.
@export var player_text: bool = false


## The amount as card text shows it.
func shown(points: int) -> int:
	var about_player := target == Target.YOU or (player_text and target == Target.SELF)
	return PlayerHp.to_hp(points) if about_player else points


## Runs the effect in a battle. `level` is the bonus level (0 = level 1).
## `focus` is the unit being hit, for on-hit effects.
func apply(_sim: BattleSim, _source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	pass


## A protecting, healing or Thorns effect: as a card for all heroes it covers the player too.
func covers_player() -> bool:
	return false


## Short English text for the card description, e.g. "Deal 6 damage".
func describe(_level: int) -> String:
	return ""


func targets_enemies() -> bool:
	return has_target() and target in ENEMY_TARGETS


## False for draw and energy effects: whatever their data says, nobody is picked.
func has_target() -> bool:
	return true


static func any_picks_enemy(effects: Array) -> bool:
	return effects.any(func(e: Effect) -> bool: return e != null and e.has_target() and e.target in PICKED_ENEMIES)


## describe() on a card; `circle` when this effect only reaches the aimed circle.
func describe_in(level: int, circle: bool) -> String:
	var text := describe(level)
	if not circle or circle_suffix() == "":
		return text
	var suffix := target_suffix()
	if suffix != "":
		return text.replace(suffix, circle_suffix())
	# Effects on one enemy have no suffix of their own.
	return text + circle_suffix() if self is DamageEffect or self is ApplyStatusEffect else text


## Who the effect reaches, e.g. "the 3 weakest heroes in the circle".
func noun(circle: bool) -> String:
	var n := target_count
	var inside := " in the circle" if circle else ""
	var center := " nearest the center" if circle else ""
	match target:
		Target.ENEMY:
			if n > 1:
				return "%s%d enemies%s" % ["the " if circle else "", n, center]
			return "the enemy" + center
		Target.RANDOM_ENEMY:
			return ("%d random enemies" % n if n > 1 else "a random enemy") + inside
		Target.ALL_ENEMIES:
			return "enemies in the circle" if circle else "all enemies"
		Target.SELF:
			return "the chosen hero"
		Target.ALL_ALLIES:
			return "heroes in the circle" if circle else "all heroes"
		Target.WEAKEST_ALLY:
			if n > 1:
				return "%s %d weakest heroes%s" % ["the" if circle else "your", n, inside]
			return ("the chosen or weakest hero" + inside) if circle else "your weakest hero"
		Target.WEAKEST_ENEMY:
			return ("the %d weakest enemies" % n if n > 1 else "the %sweakest enemy" % ("chosen or " if circle else "")) + inside
		Target.STRONGEST_ENEMY:
			return ("the %d strongest enemies" % n if n > 1 else "the %sstrongest enemy" % ("chosen or " if circle else "")) + inside
		Target.FULLEST_ENEMY:
			return ("the %d enemies with the fullest skill bars" % n if n > 1 else ("the chosen enemy or the one with the fullest skill bar" if circle else "the enemy with the fullest skill bar")) + inside
		Target.STRONGEST_ALLY:
			if n > 1:
				return "%s %d strongest heroes%s" % ["the" if circle else "your", n, inside]
			return ("the chosen or strongest hero" + inside) if circle else "your strongest hero"
		Target.YOU:
			return PlayerClassData.card_name()
		Target.ALLY:
			if n > 1:
				return "%s%d heroes%s" % ["the " if circle else "", n, center]
			return "the center hero" if circle else "a hero"
	return ""


## More than one unit: "get" instead of "gets".
func is_plural() -> bool:
	return target == Target.ALL_ENEMIES or target == Target.ALL_ALLIES or (target != Target.SELF and target_count > 1)


## Replaces target_suffix() on aimed cards.
func circle_suffix() -> String:
	return "" if target == Target.SELF else " to " + noun(true)


func target_suffix() -> String:
	if target == Target.SELF or (target == Target.ENEMY and target_count <= 1):
		return ""
	return " to " + noun(false)


static func sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func number(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0")
