class_name CardRefusals
extends RefCounted
## What a ban or trick has against a card or skill, and what a card costs on top.
## Static functions on the state of BattleSim; other scripts call them through it.


## A card of the deck or an own skill.
static func card_refusal(sim: BattleSim, card: CardInstance) -> String:
	if sim.trick_rules != null and sim.trick_rules.frozen.has(card):
		return "Frozen this turn"
	var sealed := sim.mult.sealed_element
	if sealed != CardData.Element.NEUTRAL and _is_of(card.data, sealed) and not is_own_skill(sim, card):
		return "%s is sealed" % CardData.element_name(sealed as CardData.Element)
	if TippingPoint.is_card(card.data) and TippingPoint.find(sim).is_empty():
		return "No number to double yet"
	var legend := sim.legends.refusal(sim, card)
	if legend != "":
		return legend
	var wisp := sim.wisp_cards.refusal(sim, card)
	if wisp != "":
		return wisp
	if not card.data.moves.is_empty():
		var refusal := sim.fusion_rules.moves.refusal(sim, card) if sim.fusion_rules != null else "This hero is not in the fight"
		if refusal != "":
			return refusal
	return sim.ban_rules.card_refusal(sim, card) if sim.ban_rules != null else ""


## Of a merged spell both halves must be of `element`.
static func _is_of(data: CardData, element: int) -> bool:
	if data.is_merged_spell():
		return data.halves.all(func(half: CardData) -> bool: return int(half.element) == element)
	return int(data.element) == element


## The skill card of a hero.
static func skill_refusal(sim: BattleSim, unit: BattleUnit) -> String:
	if sim.legends.stolen.refusal(sim) != "":
		return StolenHour.OVER
	if sim.trick_rules != null and sim.trick_rules.jailed == unit:
		return "Locked by the %s" % sim.trick_rules.data.display_name
	if is_enraged(unit):
		return "In a Rage"
	return sim.ban_rules.skill_refusal(unit) if sim.ban_rules != null else ""


## Rage: the bar still charges, the SKILL can't be cast.
static func is_enraged(unit: BattleUnit) -> bool:
	return unit.get_status(BattleUnit.Status.RAGE) > 0


static func own_skill_refusal(sim: BattleSim, index: int) -> String:
	if is_own_skill_locked(sim, index):
		return "Locked by the %s" % sim.trick_rules.data.display_name
	if index < 0 or index >= sim.player_skills.size():
		return ""
	var refusal := card_refusal(sim, sim.player_skills[index])
	return refusal if refusal != "" else sim.skill_rules.refusal(sim, sim.player_skills[index].data)


## Putting `card` in the recipe slot; null asks for the slot itself.
static func slot_refusal(sim: BattleSim, card: CardInstance) -> String:
	if sim.legends.stolen.refusal(sim) != "":
		return StolenHour.OVER
	if card != null and sim.trick_rules != null and sim.trick_rules.frozen.has(card):
		return "Frozen this turn"
	return sim.ban_rules.slot_refusal(sim) if sim.ban_rules != null else ""


## Energy on top of what `card` costs. Own skills are no cards of the deck.
static func extra_cost(sim: BattleSim, card: CardInstance) -> int:
	if is_own_skill(sim, card):
		return 0
	if sim.relic_rules != null and sim.relic_rules.has(&"weightless"):
		return -card.get_cost()
	if sim.wisp_cards.costs.has(card):
		return int(sim.wisp_cards.costs[card]) - card.get_cost()
	var extra := sim.trick_rules.extra_cost() if sim.trick_rules != null else 0
	return extra if card.data.moves.is_empty() or sim.fusion_rules == null else extra + sim.fusion_rules.moves.extra_cost(sim, card)


## One of your own skills, or a card one of them lets you choose.
static func is_own_skill(sim: BattleSim, card: CardInstance) -> bool:
	return sim.player_skills.has(card) or sim._own_choices.values().any(func(cards: Array) -> bool: return cards.has(card))


## The cards own skill `index` lets you choose from, for play_player_skill() and outlook(); empty for most.
static func own_skill_choices(sim: BattleSim, index: int) -> Array[CardInstance]:
	var result: Array[CardInstance] = []
	if index >= 0 and index < sim.player_skills.size():
		result.assign(sim._own_choices.get(sim.player_skills[index], []))
	return result


static func is_own_skill_locked(sim: BattleSim, index: int) -> bool:
	return sim.trick_rules != null and index >= 0 and sim.trick_rules.jailed_skill == index


static func _is_jailed(sim: BattleSim, unit: BattleUnit) -> bool:
	return sim.trick_rules != null and sim.trick_rules.jailed == unit
