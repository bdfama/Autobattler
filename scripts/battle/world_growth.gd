class_name WorldGrowth
extends RefCounted
## Grows with the world like card damage (BattleSim.card_power): the Thorns, Burn and Poison damage your
## side does to enemies, and the Shield and Strength of cards. Stacks never grow, so it counts only once.


## `amount` of Thorns, Burn or Poison damage on `target`, before the Mult.
static func dot(sim: BattleSim, target: BattleUnit, amount: int) -> int:
	return roundi(amount * sim.card_power) if target.team == BattleSim.Team.ENEMY else amount


static func shield(sim: BattleSim, amount: float) -> int:
	return roundi(amount * sim.card_power)


## Strength stacks of `status` effects: they grow only when a card casts them, never from a relic.
static func strength(sim: BattleSim, stacks: int) -> int:
	return roundi(stacks * sim.card_power) if sim._source.get("kind") == &"spell" else stacks
