class_name SkillCasting
extends RefCounted
## Casting what a unit has: ability, hero skill, gear skills and their buffs.
## Static functions on the state of BattleSim; other scripts call them through it.


## Ability, merged-in ability, the next hero skill and gear skills: together one skill.
## `echo` is the queued repeat of a perk; it casts the same hero skill again.
## `aim` is the player's aim for the hero skill; repeats pick their own.
static func cast_all(sim: BattleSim, unit: BattleUnit, echo: Dictionary = {}, aim: Vector2 = BattleSim.NO_AIM) -> void:
	if sim.perk_rules != null:
		sim.perk_rules.on_cast_start(unit)
	sim.blows.open(sim if unit.team == BattleSim.Team.PLAYER else null)
	var outer_skill := sim.begin_skill()
	var twin := sim.fusion_rules != null and sim.fusion_rules.twin_active(unit)
	var cast_index := -1
	var outer_split := echo.has("split")
	if not unit.ability_effects.is_empty():
		sim._emit("ability", {"unit": unit.id, "name": unit.ability_name})
		sim._magic = true
		sim._caster = unit
		var previous_source := sim._source
		sim._source = sim._cast_source(unit, &"hero_skill", &"ability", unit.ability_name)
		var mirrored := unit.ability_effects.any(func(e: Effect) -> bool:
			return e != null and (e.targets_enemies() or e is AddCurseCardEffect)) and sim.skill_rules.begin_mirror(sim, unit)
		for effect in unit.ability_effects:
			if effect != null:
				effect.apply(sim, unit, unit.level - 1, _cast_focus(sim, unit))
		if mirrored:
			sim.skill_rules.end_mirror(sim)
		sim._source = previous_source
		sim._caster = null
		sim._magic = false
		if sim.boss_rules != null:
			sim.boss_rules.on_cast(sim, unit)
		unit.swap_abilities()
	if not unit.part_ability.is_empty() and not sim.finished:
		var part := unit.part_ability
		sim._emit("ability", {"unit": unit.id, "name": part["name"]})
		sim._current_element = part["element"]
		sim._magic = true
		sim._caster = unit
		var previous_source := sim._source
		sim._source = sim._cast_source(unit, &"hero_skill", &"part_ability", part["name"])
		for effect: Effect in part["effects"]:
			if effect != null:
				effect.apply(sim, unit, part["level"] - 1, _cast_focus(sim, unit))
		sim._source = previous_source
		sim._caster = null
		sim._magic = false
		sim._current_element = -1
	if not unit.hero_skills.is_empty() and not sim.finished:
		var index: int = unit.next_skill if echo.is_empty() else echo["skill"]
		var skill := sim._hero_entry(unit, index)
		if echo.is_empty():
			unit.next_skill += 1
		cast_index = maxi(index, 0)
		# Prism Split waits for a skill that is not a fusion skill.
		var split := echo.is_empty() and unit.flags.has("split") and not skill.has("fusion")
		if split:
			unit.flags.erase("split")
		if echo.is_empty():
			SkillCards.cast(sim, unit, skill, aim)
		else:
			cast_hero_skill(sim, unit, skill, 1.0, aim)
		if split:
			echo = {"skill": cast_index, "perk": true, "split": true}
	for cast in unit.skill_casts:
		if sim.finished:
			break
		var shape := _effect_shape(sim, cast["effects"])
		sim._emit("skill", {"unit": unit.id, "name": cast["name"], "fx": cast["fx"], "combo": cast["combo"], "aoe": shape["aoe"],
			"allies": shape["allies"], "target": _cast_focus(sim, unit).id if _cast_focus(sim, unit) != null else ""})
		sim._current_element = cast["element"]
		sim._magic = true
		sim._caster = unit
		var previous_source := sim._source
		sim._source = sim._cast_source(unit, &"skill", cast["id"], cast["name"])
		for effect: Effect in cast["effects"]:
			if effect != null:
				effect.apply(sim, unit, cast["level"] - 1, _cast_focus(sim, unit))
		sim._source = previous_source
		sim._caster = null
		sim._magic = false
		sim._current_element = -1
	if twin:
		_repeat_by_twin(sim, unit, cast_index)
	if echo.has("split") and not outer_split:
		if not sim.finished and unit.is_alive():
			sim.fusion_rules.split_repeat(sim, unit, echo)
	elif sim.perk_rules != null:
		sim.perk_rules.after_cast(sim, unit, echo, cast_index)
	sim.end_skill(outer_skill)
	unit.skill_aims.clear()
	if echo.is_empty():
		sim.set_bar(unit)
	# What the skill sets off belongs to its blow (BlowLimit); it keeps its own Mult.
	if unit.team == BattleSim.Team.PLAYER and sim.blows.is_outermost():
		var factor := sim._mult_override
		sim._mult_override = -1.0
		sim.surges.check()
		sim._mult_override = factor
	sim.blows.close(sim)
	sim._check_end(false) # A next round waits until the cast is done.


## Who the ability and the gear skills of `unit` hit: the clicked enemy, else its own target.
static func _cast_focus(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	var foe := sim.chosen_foe()
	return foe if foe != null and unit.team == BattleSim.Team.PLAYER else unit.target


## The Void Twin casts the same skills again, weaker; not the fusion skill itself.
static func _repeat_by_twin(sim: BattleSim, unit: BattleUnit, index: int) -> void:
	var share := sim.fusion_rules.twin_share(unit)
	if share <= 0.0 or sim.finished or not unit.is_alive():
		return
	if index >= 0 and not unit.hero_skills.is_empty():
		var entry := unit.hero_skills[index % unit.hero_skills.size()]
		if not entry.has("fusion") or entry["fusion"] is HeroMoveData:
			cast_hero_skill(sim, unit, entry, share)
	for cast in unit.skill_casts:
		if sim.finished:
			break
		var previous := [sim._current_element, sim._magic, sim._caster, sim._source]
		sim._current_element = cast["element"]
		sim._magic = true
		sim._caster = unit
		sim._source = sim._unit_source(unit, &"skill", cast["id"], cast["name"])
		sim._repeat_factor = share
		for effect: Effect in cast["effects"]:
			if effect != null:
				effect.apply(sim, unit, cast["level"] - 1, _cast_focus(sim, unit))
		sim._repeat_factor = 1.0
		sim._current_element = previous[0]
		sim._magic = previous[1]
		sim._caster = previous[2]
		sim._source = previous[3]


## Casts one HeroSkill. Its element is that of the hero it came from.
static func cast_hero_skill(sim: BattleSim, unit: BattleUnit, entry: Dictionary,
		strength: float = 1.0, aim: Vector2 = BattleSim.NO_AIM) -> void:
	if entry.has("fusion"):
		sim.fusion_rules.cast(sim, unit, entry, strength)
		return
	var source: UnitData = entry["unit"]
	var hero_class := source.hero_class
	var index: int = entry["index"]
	var skill: Dictionary = HeroSkill.TEMPLATES[index]
	var status := HeroSkill.status_of(source, index)
	var power := _merged_power(sim, unit, entry["part"]) * strength * _timing_factor(sim, hero_class)
	if sim.relic_rules != null:
		power *= sim.relic_rules.skill_factor()
	var share := HeroSkill.share_of(source, index)
	var foes: Array[BattleUnit] = []
	var area := CastAim._skill_area(sim, unit, entry)
	if not area.is_empty():
		if aim == BattleSim.NO_AIM:
			aim = CastAim._best_area_aim(sim, unit, entry, area)
		if aim != BattleSim.NO_AIM:
			foes = CastAim._area_targets(sim, unit, area, aim)
		# The closest one first: the screen turns to it.
		if not foes.is_empty():
			var closest := sim._closest_to_source(unit, foes)
			foes.erase(closest)
			foes.push_front(closest)
	var allies: Array[BattleUnit] = []
	if skill.has("shield") or skill.has("heal") or skill.get("buff", "") == "allies":
		allies = sim.reach_targets(unit, hero_class.support_reach, sim._cast_range(unit))
	var shown := {"unit": unit.id, "name": source.skill_names[index], "fx": String(CardData.Element.keys()[source.element]).to_lower(),
		"combo": false, "aoe": false, "allies": foes.is_empty(), "target": foes[0].id if not foes.is_empty() else "",
		"targets": (foes if not foes.is_empty() else allies).map(func(u: BattleUnit) -> String: return u.id)}
	if not area.is_empty() and aim != BattleSim.NO_AIM:
		shown["area"] = {"shape": area["shape"], "radius": area["radius"], "origin": area["origin"], "aim": aim,
			"half_length": area["half_length"]}
	sim._emit("skill", shown)
	sim._caster = unit
	sim._current_element = source.element
	var previous_source := sim._source
	sim._source = sim._cast_source(unit, &"hero_skill", BattleSim._skill_id(source, index), source.skill_names[index])
	sim._skill_reacted = false
	sim._in_hero_skill = true
	for foe in foes:
		sim._trigger_mark = skill.get("trigger", false)
		sim._amplify_mark = skill.get("amplify", false)
		_deal_skill_damage(sim, unit, foe, HeroSkill.exact_damage(power, skill["damage"], share), hero_class.magic_damage)
		sim._trigger_mark = false
		sim._amplify_mark = false
		if sim.finished or not foe.is_alive():
			continue
		if skill.has("status") and status != HeroSkill.NO_STATUS:
			sim.add_status(foe, status, HeroSkill.dot_stacks(power * skill["dot"] * share * share, status) if HeroSkill.is_dot(status) else HeroSkill.status_stacks(status, skill["status"], share))
		if skill.has("sap") and not foe.is_commander:
			sim.add_status(foe, BattleUnit.Status.WEAK, int(skill["sap"]))
	sim._in_hero_skill = false
	for ally in allies:
		if sim.finished:
			break
		if skill.has("shield"):
			sim.gain_block(ally)
		if skill.has("heal"):
			sim.heal(ally, HeroSkill.amount(power, skill["heal"], hero_class.support_share))
		if skill.has("mana") and ally != unit:
			# Straight into the bar: a skill never makes another hero cast in the middle of it.
			sim.add_mana(ally, GameRules.charge_share(int(skill["mana"])))
	if skill.has("heal") and HealRules.skill_reaches_you(hero_class) and not unit.companion and not sim.finished:
		sim.heal(sim.commander, HeroSkill.amount(power, skill["heal"], hero_class.support_share))
	if skill.has("buff") and not sim.finished:
		var buff := HeroSkill.buff_of(source, index)
		var buff_share := hero_class.support_share if skill["buff"] == "allies" else 1.0
		var buffed: Array[BattleUnit] = [unit]
		if unit.companion:
			buffed = _companion_buffed(sim, unit, buff)
		elif skill["buff"] == "allies":
			buffed = HealRules.with_you(sim, allies) if buff == HeroSkill.Buff.REGEN and HealRules.skill_reaches_you(hero_class) else allies
		for target in buffed:
			add_buff(sim, target, buff, HeroSkill.buff_amount(buff, unit.level, power, buff_share))
	if skill.has("cleanse") and status != HeroSkill.NO_STATUS:
		for ally in sim._companion_team() if unit.companion else sim.living(unit.team):
			if not sim._in_reach(unit.cell, Vector2(ally.cell), sim._cast_range(unit)):
				continue
			var stacks := ally.get_status(status)
			if stacks > 0:
				sim.cleanse(ally, 0, [status] as Array[int])
	sim._source = previous_source
	sim._caster = null
	sim._current_element = -1
	if sim.relic_rules != null:
		RelicCasts.on_cast(sim.relic_rules, sim, unit, entry, foes, power)


## A buff of a companion raises its own power, and helps You and the totems where the stat does
## anything for them.
static func _companion_buffed(sim: BattleSim, unit: BattleUnit, buff: HeroSkill.Buff) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = [unit]
	for ally in sim._companion_team():
		var works := true
		match buff:
			HeroSkill.Buff.STRENGTH:
				works = not ally.is_totem()
			HeroSkill.Buff.CRIT:
				works = ally.attack > 0
		if works:
			result.append(ally)
	return result


## Rush classes hit harder in the opening, Stall classes after it.
static func _timing_factor(sim: BattleSim, hero_class: HeroClassData) -> float:
	var opening := sim.relic_rules.is_opening(sim) if sim.relic_rules != null else sim.tick < sim.ticks(BattleSim.OPENING_TURNS)
	match hero_class.timing:
		HeroClassData.Timing.RUSH:
			return 1.0 + (sim.rules.timing_bonus if opening else 0.0)
		HeroClassData.Timing.STALL:
			return 1.0 + (0.0 if opening else sim.rules.timing_bonus)
	return 1.0


## Power of the own or merged-in skills, including what the other half adds (capped).
static func _merged_power(sim: BattleSim, unit: BattleUnit, of_part: bool) -> float:
	return unit.total_skill_power(sim.rules, of_part)


static func _deal_skill_damage(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float, magic: bool) -> void:
	sim._magic = magic
	sim.deal_damage(source, target, amount)
	sim._magic = false


## A hero skill's buff of `amount` points (Crit: percent). Block and Regen are used up; the
## others wear off after HeroSkill.BUFF_TURNS, and the same buff again only renews them.
static func add_buff(sim: BattleSim, target: BattleUnit, stat: HeroSkill.Buff, amount: int) -> void:
	if target.companion and stat in [HeroSkill.Buff.BLOCK, HeroSkill.Buff.REGEN, HeroSkill.Buff.THORNS]:
		return
	if stat == HeroSkill.Buff.BLOCK:
		sim.gain_block(target)
		return
	if stat == HeroSkill.Buff.REGEN:
		sim.add_status(target, BattleUnit.Status.REGEN, amount)
		return
	for buff in target.buffs:
		if buff["stat"] == stat and signi(buff["amount"]) == signi(amount):
			buff["until"] = sim.tick + sim.ticks(HeroSkill.BUFF_TURNS)
			return
	target.change_stat(stat, amount)
	var entry := {"stat": stat, "amount": amount, "until": sim.tick + sim.ticks(HeroSkill.BUFF_TURNS)}
	target.buffs.append(entry)
	sim._emit("buff", {"target": target.id, "text": HeroSkill.buff_text(stat, amount)})
	if stat == HeroSkill.Buff.THORNS:
		sim.legends.shared.on_thorns_buff(sim, target, entry)


static func _effect_shape(_sim: BattleSim, effects: Array) -> Dictionary:
	var aoe := false
	var allies := false
	for effect: Effect in effects:
		if effect != null:
			aoe = aoe or effect.target == Effect.Target.ALL_ENEMIES
			allies = allies or effect.target in [Effect.Target.ALL_ALLIES, Effect.Target.WEAKEST_ALLY,
				Effect.Target.STRONGEST_ALLY, Effect.Target.ALLY]
	return {"aoe": aoe, "allies": allies}
