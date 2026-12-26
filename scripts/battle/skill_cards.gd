class_name SkillCards
extends RefCounted
## A hero SKILL of David counts as a card of its element: for the element relics and the PASSIVEs and
## cards that count cards. Never for repeats, enemies or companions.


static func counts_for(unit: BattleUnit, skill: Dictionary) -> bool:
	var move := skill.get("fusion") as HeroMoveData
	return move != null and move.slot == HeroMoveData.Slot.SKILL and unit.team == BattleSim.Team.PLAYER \
		and not unit.companion


## The skill card of `unit` is played: it is one more card of this turn.
static func played(sim: BattleSim, unit: BattleUnit) -> void:
	if unit.hero_skills.is_empty() or not counts_for(unit, sim._hero_entry(unit, unit.next_skill)):
		return
	sim.counts.cards_this_turn += 1
	sim.counts.skills_this_turn += 1
	sim.counts.skill_turn[unit.id] = sim.turn
	BuildRelics.on_card(sim)
	var move := sim._hero_entry(unit, unit.next_skill).get("fusion") as HeroMoveData
	HauntedGroveEffect.on_card(sim, sim.element_override if sim.element_override >= 0 else move.element_for(unit.element))


## The first cast of a SKILL (repeats never come here).
static func cast(sim: BattleSim, unit: BattleUnit, skill: Dictionary, aim: Vector2) -> void:
	if not counts_for(unit, skill):
		sim.cast_hero_skill(unit, skill, 1.0, aim)
		return
	var move: HeroMoveData = skill["fusion"]
	var element := sim.element_override if sim.element_override >= 0 else move.element_for(unit.element)
	var relics := sim.relic_rules
	if relics != null:
		relics.elements.on_card(sim, relics, element)
		relics.elements.before_card(relics)
	sim.cast_hero_skill(unit, skill, 1.0, aim)
	if sim.fusion_rules != null:
		sim.fusion_rules.moves.note_element(sim, element)
	if relics != null:
		if relics.elements.repeats_card(sim, relics, element) and unit.is_alive():
			sim.cast_hero_skill(unit, skill, 1.0, aim)
		relics.elements.after_card(sim, relics, element)
	if sim.hero_rules != null and not sim.finished:
		sim.hero_rules.note_element(sim, element)
