class_name SpellPlay
extends RefCounted
## Playing a card from the hand (and curse cards).
## Static functions on the state of BattleSim; other scripts call them through it.


## Plays a spell card now. Returns false while the turn runs or when the battle is over.
## `aim` is the center of an aimed card's area in cell units; NO_AIM picks best_aim().
## `focus` is the clicked unit: a hero or You for SELF effects, else who a single-target effect hits.
static func play_spell(sim: BattleSim, card: CardInstance, focus: BattleUnit = null, aim: Vector2 = BattleSim.NO_AIM) -> bool:
	if sim.finished or not sim.planning or sim.card_refusal(card) != "" or not sim.wisp_cards.focus_ok(sim, card, focus):
		return false
	var radius := spell_radius(sim, card)
	if not card.data.is_aimed() or plays_on_you(sim, card.data, focus):
		aim = BattleSim.NO_AIM
	elif aim == BattleSim.NO_AIM:
		aim = sim.best_aim(card) if focus == null or (focus == sim.commander and DavidTarget.takes(card.data)) \
			else Vector2(focus.cell)
	sim.command_log.append({"tick": sim.tick, "turn": sim.turn, "card": String(card.data.id), "level": card.level,
		"focus": focus.id if focus != null else "", "aim": aim})
	sim.cards_played += 1
	sim.wisp_cards.on_played(sim, card)
	sim._chosen = focus if focus != null and focus.is_alive() else null
	sim._spell_focus = sim._chosen if sim._chosen != null and sim._chosen.team == BattleSim.Team.PLAYER and not card.data.is_aimed() else null
	sim._emit("spell", {"name": card.get_display_name(), "card_id": String(card.data.id),
		"aim": aim, "radius": radius, "shape": card.data.aim_shape})
	sim.blows.open(sim)
	var outer_skill := sim.begin_skill()
	var from_hand := not sim.is_own_skill(card)
	if from_hand:
		sim.legends.deja.note(sim, card)
		sim.ultimates.on_played(sim, &"card", card.data.combo_type)
		sim.skill_rules.count_spell(int(card.data.element))
		if sim.ban_rules != null:
			sim.ban_rules.pay_toll(sim)
		if sim.trick_rules != null:
			sim.trick_rules.on_card(sim)
	sim._count_card(sim._combo_element(card.data), card.data.cost, card.data.combo_type)
	if sim.relic_rules != null and from_hand:
		sim.relic_rules.elements.on_card(sim, sim.relic_rules, int(card.data.element))
	var casts := 1 + card.perk_bonus(&"spell_echo") + (1 if from_hand and sim.skill_rules.take_echo() else 0)
	if sim.totem_rules != null and not card.data.ultimate:
		casts += sim.totem_rules.on_spell(sim, card.data)
	var extra: Array[Dictionary] = []
	var prism := 0.0
	if from_hand and sim.fusion_rules != null:
		extra = sim.fusion_rules.moves.repeats(sim, card, sim._chosen)
	if from_hand and sim.hero_rules != null:
		prism = sim.hero_rules.prism_share(sim)
	var clicked := sim._chosen
	var element_relics: ElementRelics = sim.relic_rules.elements if sim.relic_rules != null and from_hand else null
	if element_relics != null:
		element_relics.before_card(sim.relic_rules)
	_resolve_spell(sim, card, aim, radius, from_hand, casts)
	for again in extra:
		if not sim.finished:
			_play_again(sim, card, again["focus"], again["element"], 1.0)
	if prism > 0.0 and not sim.finished:
		_play_again(sim, card, clicked, -1, prism)
	if from_hand and sim.fusion_rules != null and not sim.finished:
		sim.fusion_rules.moves.note_card(sim, card, clicked)
	if element_relics != null:
		if element_relics.repeats_card(sim, sim.relic_rules, int(card.data.element)):
			_play_again(sim, card, clicked, -1, 1.0)
		element_relics.after_card(sim, sim.relic_rules, int(card.data.element))
	sim._chosen = null
	sim._spell_focus = null
	sim.end_skill(outer_skill)
	CardOrder._end_detonate(sim)
	sim._relic_hook(func(effect: RelicEffect) -> bool: return effect.on_card_played(sim))
	sim.counts.cards_this_turn += 1
	BuildRelics.on_card(sim)
	if from_hand:
		HauntedGroveEffect.on_card(sim, int(card.data.element), card.data)
	if sim.hero_rules != null and from_hand and not sim.finished:
		sim.hero_rules.on_card(sim, card)
	sim.surges.check()
	sim.blows.close(sim)
	sim._check_end()
	sim._sync_spots()
	return true


## Held on David: the card does its `you_effects` instead.
static func plays_on_you(sim: BattleSim, data: CardData, focus: BattleUnit) -> bool:
	return focus == sim.commander and not data.you_effects.is_empty() and DavidTarget.takes(data)


## The order effects resolve in: Block is taken away first, else it would stop the rest of the card.
static func effect_order(effects: Array[Effect]) -> Array:
	var order := range(effects.size())
	return order.filter(func(i: int) -> bool: return effects[i] is RemoveBlockEffect) \
		+ order.filter(func(i: int) -> bool: return not effects[i] is RemoveBlockEffect)


## The effects of a card, `casts` times; everything that was resolving goes on afterwards.
static func _resolve_spell(sim: BattleSim, card: CardInstance, aim: Vector2, radius: float, from_hand: bool, casts: int) -> void:
	var before := [sim._source, sim._current_element, sim._magic, sim._caster, sim._aim, sim._aim_radius, sim._aim_shape, sim._aim_enemies, sim._total, sim._spell, sim._chosen,
		sim._spell_focus, sim.gold_rules.casting]
	sim._source = FightSources.source(&"spell", card.data.id, card.data.display_name, sim.commander)
	sim._row(sim._source)["uses"] += 1
	sim._current_element = card.data.element
	sim._magic = true
	sim._caster = sim.commander
	sim._aim = aim
	sim._aim_radius = radius
	sim._aim_shape = card.data.aim_shape
	sim._aim_enemies = card.data.aims_at_enemies()
	sim._total = from_hand and sim.skill_rules.wide
	if sim._total and aim != BattleSim.NO_AIM:
		sim._aim_radius = PlayerSkillRules.WHOLE_FIELD
		sim._aim_shape = CardData.AimShape.CIRCLE
	var on_you := plays_on_you(sim, card.data, sim._chosen)
	var effects := card.data.you_effects if on_you else card.data.effects
	sim._spell = {"card": String(card.data.id), "effects": effects, "david": DavidTarget.takes(card.data), "group": card.data.spell_group,
		"level": card.effect_level(), "touched": [], "healed": [], "factor": 1.0, "hits": [], "deaths": sim.counts.enemy_deaths,
		"team_hit": _team_hit(sim) if from_hand and card.data.moves.is_empty() else 0, "helped": {},
		"tide": sim.hero_rules.water_points(sim, sim._current_element) if sim.hero_rules != null else 0}
	sim.gold_rules.casting = card
	for _cast in casts:
		if not card.data.moves.is_empty():
			var hero := sim.unit_of(card)
			if hero != null and not sim.finished:
				sim._spell["hero"] = hero
				sim.fusion_rules.moves.play(sim.fusion_rules, sim, hero, card.data)
			continue
		for i: int in effect_order(effects):
			if effects[i] == null or card.effect_level() < effects[i].from_level:
				continue
			sim._current_element = sim.element_override if sim.element_override >= 0 else card.data.effect_element(i)
			sim._spell["factor"] = _spell_factor(sim, card.data, sim._current_element)
			sim._spell["tide"] = sim.hero_rules.water_points(sim, sim._current_element) if sim.hero_rules != null else 0
			# Two copies of one spell share their effects; as halves they still add up.
			if card.data.is_merged_spell():
				sim._spell["index"] = i
			effects[i].apply(sim, sim.commander, card.effect_level() - 1)
	sim._current_element = card.data.element
	sim.gold_rules.casting = null
	if sim.totem_rules != null:
		sim.totem_rules.after_spell(sim, sim._spell["hits"])
	if card.data.linger_turns > 0 and not on_you and sim._aim != BattleSim.NO_AIM:
		sim.linger_rules.add(sim, card, casts)
	var merge_combo := card.data.merge_combo()
	if merge_combo != null:
		sim._cast_pair(merge_combo, &"merge", card.effect_level())
	if sim._spell_level(CardData.SpellGroup.BUFF) >= 3:
		for unit: BattleUnit in sim._spell["touched"]:
			if unit.team == BattleSim.Team.PLAYER and unit.is_alive():
				sim.add_mana(unit, GameRules.charge_share(10))
	sim._spell = {}
	sim._total = false
	sim._aim = BattleSim.NO_AIM
	sim._chosen = null
	for perk in card.perks:
		for effect in perk.cast_effects:
			if effect != null:
				effect.apply(sim, sim.commander, 0)
	sim._caster = null
	sim._magic = false
	sim._current_element = -1
	sim._source = before[0]
	sim._current_element = before[1]
	sim._magic = before[2]
	sim._caster = before[3]
	sim._aim = before[4]
	sim._aim_radius = before[5]
	sim._aim_shape = before[6]
	sim._aim_enemies = before[7]
	sim._total = before[8]
	sim._spell = before[9]
	sim._chosen = before[10]
	sim._spell_focus = before[11]
	sim.gold_rules.casting = before[12]


## The card once more, at a share of its strength, on `focus` and in another element (-1 = its own).
static func _play_again(sim: BattleSim, card: CardInstance, focus: BattleUnit, element: int, share: float) -> void:
	var before := [sim.element_override, sim._repeat_factor, sim._chosen, sim._spell_focus]
	sim.element_override = element
	sim._repeat_factor *= share
	sim._chosen = focus if focus != null and focus.is_alive() else null
	sim._spell_focus = sim._chosen if sim._chosen != null and sim._chosen.team == BattleSim.Team.PLAYER and not card.data.is_aimed() else null
	var aim := BattleSim.NO_AIM
	if card.data.is_aimed() and not plays_on_you(sim, card.data, sim._chosen):
		aim = sim.best_aim(card) if sim._chosen == null or (sim._chosen == sim.commander and DavidTarget.takes(card.data)) \
			else Vector2(sim._chosen.cell)
	sim._emit("spell", {"name": card.get_display_name(), "card_id": String(card.data.id), "aim": aim, "radius": spell_radius(sim, card),
		"shape": card.data.aim_shape})
	_resolve_spell(sim, card, aim, spell_radius(sim, card), true, 1)
	sim.element_override = before[0]
	sim._repeat_factor = before[1]
	sim._chosen = before[2]
	sim._spell_focus = before[3]


## A card resolves again for free, without counting as played (Open Grave).
static func resolve_again(sim: BattleSim, card: CardInstance, focus: BattleUnit, element: int) -> void:
	if card.data.once_per_battle:
		return # It left the fight when it was played.
	_play_again(sim, card, focus, element, 1.0)


## What the first hit of a plain card on each enemy gets on top: the highest ATTACK or MAGIC of your heroes.
static func _team_hit(sim: BattleSim) -> int:
	var best := 0
	for unit in sim.units:
		if unit.kit and unit.is_alive() and unit.team == BattleSim.Team.PLAYER:
			best = maxi(best, maxi(unit.attack, unit.skill_magic))
	return best


## An enemy died since the spell that resolves now was played, also by what it set off.
static func spell_killed(sim: BattleSim) -> bool:
	return not sim._spell.is_empty() and sim.counts.enemy_deaths > int(sim._spell.get("deaths", sim.counts.enemy_deaths))


## Radius of an aimed card (half the thickness of a line) with everything that widens it; 0 = not aimed.
static func spell_radius(sim: BattleSim, card: CardInstance) -> float:
	if not card.data.is_aimed():
		return 0.0
	return card.data.aim_radius * (sim.totem_rules.area_factor(card.data) if sim.totem_rules != null else 1.0)


## Factor on the damage of a spell's effects of `element`.
static func _spell_factor(sim: BattleSim, data: CardData, element: int) -> float:
	var factor := 1.0 + GameRules.SAME_ELEMENT_MERGE_BONUS / 100.0 if data.has_same_element_bonus() else 1.0
	return factor * sim.card_power * (sim.totem_rules.power_factor(element) if sim.totem_rules != null else 1.0)


## A curse card was drawn: its effects hit your side. Source is the player.
static func trigger_curse(sim: BattleSim, card: CardInstance) -> void:
	if sim.finished:
		return
	sim.command_log.append({"tick": sim.tick, "turn": sim.turn, "curse": true, "card": String(card.data.id), "level": card.level})
	sim._emit("curse", {"name": card.get_display_name(), "card_id": String(card.data.id)})
	var previous_source := sim._source
	sim._source = FightSources.source(&"curse", card.data.id, card.get_display_name(), sim.commander)
	sim._current_element = CardData.Element.NEUTRAL
	sim._caster = sim.commander
	for effect in card.data.effects:
		if effect != null:
			effect.apply(sim, sim.commander, 0)
	sim._source = previous_source
	sim._caster = null
	sim._current_element = -1
	sim._check_end()
	sim._sync_spots()
