class_name RunHand
extends RefCounted
## How many cards a turn draws and how many you can hold in the run (RunState.hand_size / hand_limit).


static func size(run: Node) -> int:
	return mini(run.rules.base_hand_size + _draw_bonus(run), limit(run))


## A draw bonus would do nothing at a full hand, so a positive one raises the limit by as much.
static func limit(run: Node) -> int:
	var most: int = run.rules.max_hand_size
	for relic: RelicData in run.bonuses():
		for effect in relic.effects:
			if effect != null:
				most = maxi(most, effect.hand_limit())
	return mini(most + maxi(_draw_bonus(run), 0), maxi(run.rules.top_hand_size, run.rules.max_hand_size))


static func _draw_bonus(run: Node) -> int:
	var bonus: int = run.perk_bonus(&"draw_bonus")
	for relic: RelicData in run.bonuses():
		for effect in relic.effects:
			if effect != null:
				bonus += effect.draw_bonus()
	return bonus
