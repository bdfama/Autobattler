class_name PlayerHp
extends RefCounted
## The Player has about 100 HP. A fight counts the Player's HP in points, 7 points for every
## 5 HP, so all the fight's numbers work on the Player too. RunState, card texts and screens
## use HP; BattleSim, its events and effect amounts use points.

## Points per HP.
const SCALE := 1.4
## SCALE as a fraction, so turning HP into points and back never drifts.
const _POINTS := 7
const _HP := 5


## HP of the run to points of a fight. Rounded down, so to_hp() gives the same HP back.
static func to_points(hp: int) -> int:
	return floori(float(hp * _POINTS) / _HP)


## Damage announced for `unit` as it is shown: in HP for You, as it is for a hero. Nearest, not up, so that
## several hits add up to what You really lose.
static func shown_damage(unit: BattleUnit, points: int) -> int:
	return points if unit == null or not unit.is_commander or points <= 0 else maxi(roundi(float(points * _HP) / _POINTS), 1)


## Points of a fight to the HP that is shown and kept. Anything above 0 is at least 1.
static func to_hp(points: int) -> int:
	return ceili(float(points * _HP) / _POINTS)
