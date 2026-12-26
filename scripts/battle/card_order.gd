class_name CardOrder
extends RefCounted
## The order of cards and skills: what one does to the combo, and the skill of the pair it links.
## Static functions on the state of BattleSim; other scripts call them through it.


## The element a card counts as in the combo: of a merged spell the half that fits, the first
## one when both or none do.
static func _combo_element(sim: BattleSim, data: CardData) -> int:
	if not data.is_merged_spell():
		return int(data.element)
	var first := int(data.halves[0].element)
	var second := int(data.halves[1].element)
	return second if sim.mult.fits(second) and not sim.mult.fits(first) else first


## What playing this card now adds to the Mult: the order of the cards.
## Changes nothing and rolls no dice.
static func mult_gain(sim: BattleSim, card: CardInstance, aim: Vector2 = BattleSim.NO_AIM) -> float:
	if sim.finished:
		return 0.0
	return outlook(sim, card, aim)["gain"]


## What playing this card now does to the combo; changes nothing and rolls no dice:
## {"gain": change of the Mult, "mult": what it hits with, "after": the Mult afterwards, "breaks",
## "kind": &"bridge" / &"break" / &"" and the skill of that pair: "skill" (id), "skill_name", "skill_text"}.
static func outlook(sim: BattleSim, card: CardInstance, aim: Vector2 = BattleSim.NO_AIM) -> Dictionary:
	return _outlook(sim, _combo_element(sim, card.data), card.data.cost, card.data.combo_type)


## outlook() of the skill card of `unit`.
static func outlook_skill(sim: BattleSim, unit: BattleUnit, aim: Vector2 = BattleSim.NO_AIM) -> Dictionary:
	var card := sim.next_cast(unit)
	return _outlook(sim, card["element"], 0, card["combo_type"], BattleSim.hero_pairs)


static func _outlook(sim: BattleSim, element: int, cost: int, type: int, pairs := true) -> Dictionary:
	var hits := sim.mult.preview(element, cost, type)
	var detonates := type == CardData.ComboType.DETONATE
	var after := 1.0 if detonates and not sim.mult.detonate_keeps else hits
	var link := sim.mult.link_of(element, type)
	var pair := _pair_of(sim, link) if pairs else null
	return {"gain": after - sim.mult.value(), "mult": hits * (sim.mult.detonate_factor() if detonates else 1.0), "after": after,
		"breaks": sim.mult.breaks(element, type), "kind": link["kind"] if pair != null else &"",
		"skill": pair.id if pair != null else &"", "skill_name": pair.display_name if pair != null else "",
		"skill_text": pair.build_description(_pair_level(sim)) if pair != null else ""}


static func _pair_of(sim: BattleSim, link: Dictionary) -> SkillComboData:
	if link.is_empty() or not _element_pairs(sim):
		return null
	for pair: SkillComboData in (BattleSim.bridges if link["kind"] == &"bridge" else BattleSim.combos):
		if pair.matches(link["from"], link["to"]):
			return pair
	return null


## David's breaks and Bridges set off no skill of the two elements; Gwyn's do.
static func _element_pairs(sim: BattleSim) -> bool:
	if sim._you == null or not sim._you.is_you:
		return true
	var player := PlayerClassData.current()
	return player == null or player.id != &"warrior"


## The skills of element pairs grow with the world.
static func _pair_level(sim: BattleSim) -> int:
	return maxi(sim.world, 1) * 2 - 1


## A card is played: the order and the Mult, then the skill of the two elements it linked (with `pairs`).
static func _count_card(sim: BattleSim, element: int, cost: int, type: int, pairs := true) -> void:
	var link := sim.mult.link_of(element, type)
	var pair := _pair_of(sim, link) if pairs else null
	sim.mult.count_card(element, cost, type)
	if sim.ban_rules != null:
		sim.ban_rules.on_card(sim, type)
	if sim.boss_rules != null:
		sim.boss_rules.on_card(sim, element, type)
	if sim.boss_skills != null:
		sim.boss_skills.on_card(element)
	if pair != null:
		_cast_pair(sim, pair, link["kind"])


## The Detonate that was just played is done.
static func _end_detonate(sim: BattleSim) -> void:
	if sim.mult.end_detonate() and sim.relic_rules != null:
		sim.relic_rules.elements.on_detonate(sim, sim.relic_rules)
		sim.wisphalo.on_detonate(sim)


## You cast the skill of a break, a Bridge or a merged spell (`level`, 0 = that of the world).
## It leaves no marks and sets off no reactions.
static func _cast_pair(sim: BattleSim, pair: SkillComboData, kind: StringName, level: int = 0) -> void:
	if sim.finished:
		return
	if level <= 0:
		level = _pair_level(sim)
	var foes := sim.living(BattleSim.Team.ENEMY)
	var target: BattleUnit = null
	if not foes.is_empty():
		target = sim.chosen_foe()
		if target == null:
			target = sim._closest_to_aim(foes) if sim._aim != BattleSim.NO_AIM and sim._aim_enemies else sim._closest_to_source(sim.commander, foes)
	var shape := sim._effect_shape(pair.effects)
	sim._emit("skill", {"unit": sim.commander.id, "name": pair.display_name, "fx": BattleSim._combo_fx(pair), "combo": true, "kind": kind,
		"aoe": shape["aoe"], "allies": shape["allies"], "target": target.id if target != null else ""})
	var previous := [sim._current_element, sim._magic, sim._caster, sim._spell_focus, sim._aim, sim._spell, sim._source, sim._no_marks, sim._chosen]
	sim._source = FightSources.source(&"reaction", pair.id, pair.display_name, sim.commander)
	sim._row(sim._source)["uses"] += 1
	sim._spell = {}
	sim._current_element = pair.element_a
	sim._magic = true
	sim._caster = sim.commander
	sim._spell_focus = null
	sim._aim = BattleSim.NO_AIM
	sim._chosen = null
	sim._no_marks = true
	var outer_skill := sim.begin_skill()
	for effect in pair.effects:
		if effect != null:
			effect.apply(sim, sim.commander, level - 1, target if effect.targets_enemies() else null)
	sim.end_skill(outer_skill)
	if sim.relic_rules != null and not sim.finished:
		sim.relic_rules.on_pair(sim, pair)
	sim._current_element = previous[0]
	sim._magic = previous[1]
	sim._caster = previous[2]
	sim._spell_focus = previous[3]
	sim._aim = previous[4]
	sim._spell = previous[5]
	sim._source = previous[6]
	sim._no_marks = previous[7]
	sim._chosen = previous[8]


## What playing the skill card of `unit` now adds to the Mult; 0 without one.
## Changes nothing and rolls no dice.
static func mult_gain_skill(sim: BattleSim, unit: BattleUnit, aim: Vector2 = BattleSim.NO_AIM) -> float:
	if sim.finished or not sim._held.has(unit):
		return 0.0
	return outlook_skill(sim, unit, aim)["gain"]
