class_name ReactionRules
extends RefCounted
## Element marks that hits leave on enemies and the reactions they set off.
## Static functions on the state of BattleSim; other scripts call them through it.


## Whether hits of this unit mark enemies and set off reactions: You (your cards) and totems do,
## heroes and what they summon only with GameRules.hero_element_pairs.
static func mixes_elements(source: BattleUnit) -> bool:
	return BattleSim.hero_pairs or source.is_commander or source.is_totem()


## Player-side elemental damage marks an enemy; a different element on a marked enemy
## consumes the mark and sets off the matching combo at reduced power.
static func mark_or_react(sim: BattleSim, source: BattleUnit, target: BattleUnit, element: int) -> void:
	if not mixes_elements(source):
		return
	var mark_bonus := 0
	if sim._spell_level(CardData.SpellGroup.DAMAGE) >= 2:
		mark_bonus = roundi((CardData.LEVEL_MARK_HIGH if sim._spell["level"] >= 4 else CardData.LEVEL_MARK) * sim.card_power)
	if not sim._reacting and not sim._no_marks and element != CardData.Element.NEUTRAL and element == target.mark:
		target.mark_bonus = maxi(target.mark_bonus, mark_bonus)
	if sim.finished or sim._reacting or sim._no_marks or element == CardData.Element.NEUTRAL or element == target.mark \
			or (sim.tick < target.mark_ready_tick and not sim._trigger_mark) \
			or (sim._in_hero_skill and sim._skill_reacted):
		return
	var rain := sim.fusion_rules.rain_cooldown(sim.turn_ticks()) if sim.fusion_rules != null else 0
	if rain > 0 and sim.tick < int(target.flags.get("rain_ready", 0)):
		return
	var combo := sim._combo_for(target.mark, element) if target.mark != CardData.Element.NEUTRAL else null
	if combo == null:
		target.mark = element
		target.mark_bonus = mark_bonus
		sim._emit("mark", {"target": target.id, "element": element})
		return
	var strength := target.mark_bonus
	target.mark_bonus = 0
	var old_mark := target.mark
	target.mark = CardData.Element.NEUTRAL
	target.mark_ready_tick = sim.tick + sim.ticks(sim.rules.reaction_cooldown_turns)
	if rain > 0:
		target.mark_ready_tick = sim.tick + rain
		target.flags["rain_ready"] = sim.tick + rain
	sim._emit("mark", {"target": target.id, "element": target.mark})
	var shape := sim._effect_shape(combo.effects)
	sim._emit("reaction", {"unit": source.id, "target": target.id, "name": combo.display_name, "fx": BattleSim._combo_fx(combo),
		"aoe": shape["aoe"], "allies": shape["allies"]})
	var previous := [sim._current_element, sim._magic, sim._caster, sim._spell_focus, sim._aim, sim._spell, sim._source, sim._chosen]
	sim._source = sim._unit_source(source, &"reaction", combo.id, combo.display_name)
	if not sim._source.is_empty():
		sim._row(sim._source)["uses"] += 1
	sim._spell = {}
	sim._current_element = combo.element_a
	sim._magic = true
	sim._caster = source
	sim._spell_focus = null
	sim._aim = BattleSim.NO_AIM
	sim._chosen = null
	sim._reacting = true
	sim._reaction_name = combo.display_name
	sim._reaction_element = element
	sim._reaction_damage = source.mod_of("reaction_hit") + strength
	sim._full_reaction = sim._amplify_mark
	sim._skill_reacted = true
	for effect in combo.effects:
		if effect != null:
			effect.apply(sim, source, source.level - 1, target)
	sim._reacting = false
	sim._full_reaction = false
	sim._current_element = previous[0]
	sim._magic = previous[1]
	sim._caster = previous[2]
	sim._spell_focus = previous[3]
	sim._aim = previous[4]
	sim._spell = previous[5]
	sim._source = previous[6]
	sim._chosen = previous[7]
	if sim.relic_rules != null:
		sim.relic_rules.on_reaction(sim, source, target, combo, old_mark)


## Leaves a mark (or sets off a reaction) as if this unit hit the enemy with `element`. At most
## one reaction together with the skill that was just cast.
static func mark_enemy(sim: BattleSim, source: BattleUnit, target: BattleUnit, element: int) -> void:
	sim._in_hero_skill = true
	mark_or_react(sim, source, target, element)
	sim._in_hero_skill = false


static func set_mark(sim: BattleSim, target: BattleUnit, element: int) -> void:
	target.mark = element
	target.mark_bonus = 0
	sim._emit("mark", {"target": target.id, "element": element})
