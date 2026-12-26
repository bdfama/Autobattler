class_name ElementGlow
extends RefCounted
## How close an element is to breaking loose (ElementSurges), shown only as light: the live number of
## the cards that count the same thing, and the status chips of it on the field. Never the threshold.

const ELEMENTS := {
	FightCounts.Kind.BURN: CardData.Element.FIRE,
	FightCounts.Kind.THORNS: CardData.Element.EARTH,
	FightCounts.Kind.BLOCK: CardData.Element.WATER,
	FightCounts.Kind.HEALED: CardData.Element.LIGHT,
	FightCounts.Kind.DEATHS: CardData.Element.DARK,
	FightCounts.Kind.CARDS: CardData.Element.LIGHTNING,
}
## How much brighter a chip gets at full strength.
const BRIGHTER := 1.1


## The element whose count this card grows with; -1 = none.
static func element_of(card: CardData) -> int:
	for move in card.moves:
		if move.id == &"thorn_burst":
			return CardData.Element.EARTH
	for effect in card.effects:
		var counting := effect as CountDamageEffect
		if counting != null and ELEMENTS.has(counting.count):
			return ELEMENTS[counting.count]
	return -1


## Calm up to halfway, strong near the end.
static func strength(closeness: float) -> float:
	return pow(clampf(closeness, 0.0, 1.0), 3.0)


static func of_element(sim: BattleSim, element: int) -> float:
	return 0.0 if sim == null or element < 0 else strength(sim.surges.closeness(element))


static func of_card(sim: BattleSim, card: CardData) -> float:
	return of_element(sim, element_of(card))


## Cards played this turn for a deck with Lightning cards; -1 = not a deck that counts them.
static func cards_played(sim: BattleSim, deck: FightDeck) -> int:
	var lightning := sim.surges.active and deck.all_cards().any(func(c: CardInstance) -> bool:
		return c.data.element == CardData.Element.LIGHTNING)
	return sim.counts.cards_this_turn if lightning else -1


## Lets the chips pulse: Burn on the enemy with the most, Thorns and Block on your units.
## `tokens` is unit id -> UnitToken, `time` in seconds.
static func pulse(sim: BattleSim, tokens: Dictionary, time: float) -> void:
	var wave := 0.5 + 0.5 * sin(time * 6.0)
	var burn := of_element(sim, CardData.Element.FIRE)
	var thorns := of_element(sim, CardData.Element.EARTH)
	var block := of_element(sim, CardData.Element.WATER)
	var most: BattleUnit = null
	for foe in sim.living(BattleSim.Team.ENEMY):
		if most == null or foe.get_status(BattleUnit.Status.BURN) > most.get_status(BattleUnit.Status.BURN):
			most = foe
	for unit in sim.units:
		var token: UnitToken = tokens.get(unit.id)
		if token == null:
			continue
		var own := unit.team == BattleSim.Team.PLAYER
		token.light_status(BattleUnit.Status.BURN, _bright(burn if unit == most else 0.0, wave))
		token.light_status(BattleUnit.Status.THORNS, _bright(thorns if own else 0.0, wave))
		token.light_block(_bright(block if own else 0.0, wave))


static func _bright(power: float, wave: float) -> Color:
	var up := 1.0 + BRIGHTER * power * (0.4 + 0.6 * wave)
	return Color(up, up, up)
