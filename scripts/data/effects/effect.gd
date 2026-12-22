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
}

@export var target: Target = Target.ENEMY


## Runs the effect in a battle. `level` is the bonus level (0 = level 1).
## `focus` is the unit being hit, for on-hit effects.
func apply(_sim: BattleSim, _source: BattleUnit, _level: int, _focus: BattleUnit = null) -> void:
	pass


## Short English text for the card description, e.g. "Deal 6 damage".
func describe(_level: int) -> String:
	return ""


func targets_enemies() -> bool:
	return target == Target.ENEMY or target == Target.RANDOM_ENEMY or target == Target.ALL_ENEMIES


## Replaces target_suffix() on aimed cards.
func circle_suffix() -> String:
	match target:
		Target.ENEMY:
			return " to the enemy nearest the center"
		Target.RANDOM_ENEMY:
			return " to a random enemy in the circle"
		Target.ALL_ENEMIES:
			return " to enemies in the circle"
		Target.ALL_ALLIES:
			return " to heroes in the circle"
		Target.WEAKEST_ALLY:
			return " to the weakest hero in the circle"
		_:
			return ""


func target_suffix() -> String:
	match target:
		Target.RANDOM_ENEMY:
			return " to a random enemy"
		Target.ALL_ENEMIES:
			return " to all enemies"
		Target.ALL_ALLIES:
			return " to all heroes"
		Target.WEAKEST_ALLY:
			return " to your weakest hero"
		_:
			return ""
