class_name PlayerHp
extends RefCounted
## The Player has about 100 HP, heroes and enemies have many hundreds. A fight counts the
## Player's HP in points, SCALE points for 1 HP, so all the fight's numbers work on the Player too.
## RunState, card texts and screens use HP; BattleSim, its events and effect amounts use points.

const SCALE := 7


## HP of the run to points of a fight.
static func to_points(hp: int) -> int:
	return hp * SCALE


## Points of a fight to the HP that is shown and kept. Anything above 0 is at least 1.
static func to_hp(points: int) -> int:
	return ceili(float(points) / SCALE)
