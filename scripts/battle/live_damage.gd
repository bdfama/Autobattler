class_name LiveDamage
extends RefCounted
## What a card that grows with your build deals right now, without the Mult (CardData.live_damage).
## `built` false = with nothing built up, the number to compare with. -1 = the card does not grow.


static func of(card: CardData, sim: BattleSim, level: int, built: bool = true) -> int:
	if sim == null:
		return -1
	for move in card.moves:
		var amount := _move(move, sim, built)
		if amount >= 0:
			return amount
	for i in card.effects.size():
		var effect := card.effects[i] as CountDamageEffect
		if effect != null:
			var raw := effect.unscaled_amount(sim, level - 1) if built else effect.exact_amount(level - 1)
			return roundi(raw * sim._spell_factor(card, card.effect_element(i)))
	return -1


## The hero CARDs that grow: Thorn Burst, Wither and Chain Blink (of Voltstrider).
static func _move(move: HeroMoveData, sim: BattleSim, built: bool) -> int:
	if not move.id in [&"thorn_burst", &"wither", &"voltstrider"]:
		return -1
	var owner: BattleUnit = null
	for unit in sim.living(BattleSim.Team.PLAYER):
		if unit.data != null and unit.data.id == move.owner:
			owner = unit
	if owner == null:
		return -1
	match move.id:
		&"thorn_burst":
			return roundi(HeroRules.thorns(owner) * BattleUnit.THORNS_POWER * move.value("times")) if built else 0
		&"wither":
			var most := 0
			for foe in sim.living(BattleSim.Team.ENEMY):
				most = maxi(most, foe.get_status(BattleUnit.Status.POISON))
			return roundi(most * move.value("times")) if built else 0
	var hit := maxi(roundi(float(HeroMoveData.stats_of(owner).get(move.stat, 0)) * move.value("damage_power")), 1)
	# The card itself counts when it is played.
	return hit * (clampi(sim.cards_played + 1, 1, int(move.value("most"))) if built else 1)
