class_name Effect
extends Resource
## Base class for one building block of a card or enemy action.
## Combine several effects on a card to build its behaviour.
## To add a new kind of effect: extend this class, override apply() and describe().

enum Target {
	ENEMY, ## The front-most living opponent.
	RANDOM_ENEMY, ## A random living opponent.
	ALL_ENEMIES, ## Every living opponent.
	SELF, ## The one who plays the card or action.
	ALL_ALLIES, ## Every living ally, including self.
}

@export var target: Target = Target.ENEMY


## Runs the effect inside a combat. `level` is the card upgrade level (0 = base).
func apply(_sim: CombatSim, _source: Combatant, _level: int) -> void:
	pass


## Short English text for the card description, e.g. "Deal 6 damage".
func describe(_level: int) -> String:
	return ""


func target_suffix() -> String:
	match target:
		Target.RANDOM_ENEMY:
			return " to a random enemy"
		Target.ALL_ENEMIES:
			return " to all enemies"
		Target.ALL_ALLIES:
			return " to all allies"
		_:
			return ""
