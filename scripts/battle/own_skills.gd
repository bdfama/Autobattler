class_name OwnSkills
extends RefCounted
## Your own skills: handing them out, their cards and playing one.
## Static functions on the state of BattleSim; other scripts call them through it.


## Gives You your own skills; call before start(). They start partly charged and grow with the world.
## `p_ultimate_charge` is what the meter of the ultimate had left after the last fight.
static func use_player_skills(sim: BattleSim, cards: Array[CardData], p_ultimate_charge: float = 0.0) -> void:
	sim.player_skills.clear()
	sim._player_charge.clear()
	sim._own_choices.clear()
	for data in cards:
		var card := CardInstance.new(data, clampi(sim.world, 1, sim.rules.max_level))
		sim.player_skills.append(card)
		sim._player_charge.append(mini(sim.rules.player_skill_start_turns, data.player_charge_turns()))
		if not data.choices.is_empty():
			sim._own_choices[card] = data.choices.map(func(c: CardData) -> CardInstance: return CardInstance.new(c, card.level))
	sim.ultimates.setup(sim.player_skills, p_ultimate_charge)


## Your own skills in their order: {"index", "card", "name", "element", "combo_type", "charge" 0..1,
## "ready", "turns" until it is, "charge_turns", "ultimate", "awakening" (bosses beaten, 0..3)}. An ultimate
## has no turns: its charge is its meter.
static func player_skill_cards(sim: BattleSim) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if sim.finished:
		return result
	for i in sim.player_skills.size():
		var data := sim.player_skills[i].data
		var full := data.player_charge_turns()
		var spent := sim.skill_rules.is_spent(data)
		var left := 0 if data.ultimate or spent else full - sim._player_charge[i]
		var share := sim.ultimates.charge / UltimateRules.FULL if data.ultimate else 1.0 - float(left) / maxi(full, 1)
		result.append({"index": i, "card": sim.player_skills[i], "name": data.display_name, "element": int(data.element),
			"combo_type": data.combo_type, "charge": 0.0 if spent else share, "spent": spent, "ready": _own_skill_full(sim, i), "turns": left, "charge_turns": full,
			"ultimate": data.ultimate, "awakening": UltimateRules.stage_of(sim.player_skills[i].level) if data.ultimate else 0})
	return result


static func _own_skill_full(sim: BattleSim, index: int) -> bool:
	var data := sim.player_skills[index].data
	if sim.skill_rules.is_spent(data):
		return false
	return sim.ultimates.is_full() if data.ultimate else sim._player_charge[index] >= data.player_charge_turns()


## Plays your own skill `index` like a card; it starts to charge again. Whoever calls it pays its cost.
## outlook(player_skills[index], aim) says what it does to the combo. `choice` picks one of
## own_skill_choices(), which is then what is played; -1 leaves that to the sim. A refused skill keeps its
## charge and its meter.
static func play_player_skill(sim: BattleSim, index: int, aim: Vector2 = BattleSim.NO_AIM,
		focus: BattleUnit = null, choice: int = -1) -> bool:
	if sim.finished or not sim.planning or index < 0 or index >= sim.player_skills.size() or not _own_skill_full(sim, index) \
			or sim.own_skill_refusal(index) != "":
		return false
	var card := sim.player_skills[index]
	var choices := sim.own_skill_choices(index)
	if not choices.is_empty():
		if choice < 0:
			choice = PlayerSkillRules.auto_choice(sim, card.data.choices)
		if choice >= choices.size() or sim.card_refusal(choices[choice]) != "":
			return false
		card = choices[choice]
	match PlayerSkillRules.mode_of(card.data):
		PlayerSkillEffect.Mode.WAR_HORN:
			if focus != null and not sim.skill_rules.callable_heroes(sim).has(focus):
				return false
		PlayerSkillEffect.Mode.BANNER:
			var cell := sim.skill_rules.banner_spot(sim, card.data, Vector2(focus.cell) if aim == BattleSim.NO_AIM and focus != null else aim)
			if cell == BattleSim.NOWHERE:
				return false
			aim = Vector2(cell)
	sim._player_charge[index] = 0
	if card.data.ultimate:
		sim.ultimates.begin(sim, card)
	var played := sim.play_spell(card, focus, aim)
	sim.ultimates.end(sim)
	if played and not choices.is_empty():
		sim._emit("form", {"id": card.data.id, "turns": PlayerSkillRules.form_turns(card)})
	return played
