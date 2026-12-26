class_name EnemyPlans
extends RefCounted
## What the enemies are about to do when this turn runs, for the player to see while planning: whom each one
## attacks, how often and how hard, and which skill comes. A dry run without crits that changes nothing.
## BattleSim itself only uses head_start() and draw_targets().

## An enemy skill as the player reads it.
## The pairs run in order, so what one pair writes is never swapped again by a later one.
const OWN_WORDS: Array[Array] = [["your weakest hero", "the weakest monster"], ["your strongest hero", "the strongest monster"],
	["the strongest enemy", "your strongest hero"], ["all heroes", "all monsters"], ["All heroes", "All monsters"], ["all enemies", "all your heroes"],
	["All enemies", "All your heroes"], ["the weakest enemy", "your weakest hero"], ["The weakest enemy", "Your weakest hero"], ["a random enemy", "a random hero"],
	["random enemies", "random heroes"]]


## The enemies with a skill start with bars of different lengths left, so that a group takes turns: the first one
## casts in turn 2, the next one in turn 3 and so on.
static func head_start(units: Array[BattleUnit]) -> void:
	var place := 0
	for unit in units:
		if unit.team != BattleSim.Team.ENEMY or unit.ability_effects.is_empty() or unit.max_mana <= 0:
			continue
		var turns := maxi(ceili(float(unit.max_mana) / GameRules.CHARGE_PER_TURN), 1)
		unit.mana = clampi((turns - 1 - place % turns) * GameRules.CHARGE_PER_TURN, 0, unit.max_mana - 1)
		place += 1


## Fixes the random targets of the skills that come this turn.
static func draw_targets(sim: BattleSim) -> void:
	if sim.marks != null:
		sim.marks.drawing = true
	for unit in sim.living(BattleSim.Team.ENEMY):
		_draw_aims(sim, unit)
	if sim.marks != null:
		sim.marks.drawing = false


## The same for one enemy whose skill was set off while you plan (BossRules.strikes_now); keeps what was drawn.
static func draw_targets_of(sim: BattleSim, unit: BattleUnit) -> void:
	if not unit.skill_aims.is_empty():
		return
	if sim.marks != null:
		sim.marks.drawing = true
	_draw_aims(sim, unit)
	if sim.marks != null:
		sim.marks.drawing = false


static func _draw_aims(sim: BattleSim, unit: BattleUnit) -> void:
	unit.skill_aims.clear()
	if not casts_now(sim, unit):
		return
	var aims: Array[BattleUnit] = []
	for effect in unit.ability_effects:
		if effect == null or effect.target != Effect.Target.RANDOM_ENEMY:
			continue
		for i in _hits_of(effect):
			aims.append_array(sim.get_targets(unit, effect.target, null, effect.target_count))
	unit.skill_aims = aims


## Its skill goes off as soon as this turn runs.
static func casts_now(sim: BattleSim, unit: BattleUnit) -> bool:
	return unit.is_alive() \
		and (unit.max_mana > 0 and unit.mana >= unit.max_mana or sim.boss_rules != null and sim.boss_rules.strikes_now(unit)) \
		and not unit.ability_effects.is_empty() \
		and unit.stun_ticks < sim.turn_ticks() and not unit.flags.has("wake")


## {"target": BattleUnit it attacks (null = nobody), "hits": attacks it has left after walking, "damage": of one,
## "skills": [{"name", "text", "boss" (one of BossSkills), "targets": [{"unit", "damage", "stopped" (Block, see all()),
## "unblockable" (only there, and true, for a strip of buffs: Block and Shield go with it)}]}]}
static func of(sim: BattleSim, unit: BattleUnit) -> Dictionary:
	var plan := {"target": null, "hits": 0, "damage": 0, "skills": [] as Array[Dictionary]}
	if sim == null or sim.finished or not unit.is_alive() or unit.team != BattleSim.Team.ENEMY:
		return plan
	if sim.legends.stolen.misses_turn(unit):
		return plan
	if unit.flags.has(TrickRules.BOMB):
		if sim.trick_rules != null and sim.trick_rules.turns_to_blast(sim) <= 1: # 0: it waited out a stolen turn.
			plan["skills"].append(_blast(sim))
		return plan
	if casts_now(sim, unit):
		plan["skills"].append(_ability(sim, unit))
	if sim.boss_skills != null and sim.boss_skills.boss == unit:
		var extra := sim.boss_skills.next()
		if extra != null:
			plan["skills"].append(_boss_skill(sim, unit, extra))
	var target := _attack_target(sim, unit)
	plan["target"] = target
	if target != null:
		plan["hits"] = _attacks_left(sim, unit, target)
		plan["damage"] = hit(sim, unit, target, unit.attack, true)
	return plan


## The plans of all enemies: unit id -> of(). Block goes to the skills in the order in which the enemies cast.
static func all(sim: BattleSim) -> Dictionary:
	var plans := {}
	var left := {} # BattleUnit -> Block the skills before this one leave.
	for unit in sim.living(BattleSim.Team.ENEMY):
		plans[unit.id] = of(sim, unit)
		for skill: Dictionary in plans[unit.id]["skills"]:
			for entry: Dictionary in skill["targets"]:
				var target: BattleUnit = entry["unit"]
				if entry.get("unblockable", false):
					left[target] = 0
					continue
				var block: int = left.get(target, target.block)
				entry["stopped"] = block > 0
				left[target] = maxi(block - 1, 0)
	return plans


## What the skills in `plans` do to each of your units: unit id -> {"count", "damage" (what gets through Block),
## "stopped" (skills Block stops)}.
static func skills_on(plans: Dictionary) -> Dictionary:
	var result := {}
	for id: String in plans:
		for skill: Dictionary in plans[id]["skills"]:
			for entry: Dictionary in skill["targets"]:
				var target: BattleUnit = entry["unit"]
				var sum: Dictionary = result.get(target.id, {"count": 0, "damage": 0, "stopped": 0})
				sum["count"] += 1
				if entry["stopped"]:
					sum["stopped"] += 1
				else:
					sum["damage"] += entry["damage"]
				result[target.id] = sum
	return result


## What comes for You in `plans` (see all()): {"attackers" (enemies going for You), "attacks" (their damage),
## "skills" (what gets through Block), "burn" (new Burn a skill puts on You), "shield", "loss" (HP you lose, that Burn too), "deadly", "running" (marked walkers that
## come for You but do not hit this turn)}.
static func on_you(plans: Dictionary, sim: BattleSim) -> Dictionary:
	var result := {"attackers": 0, "attacks": 0, "skills": 0, "burn": 0, "shield": sim.commander.shield, "loss": 0, "deadly": false, "running": 0}
	var stripped := false
	for id: String in plans:
		var plan: Dictionary = plans[id]
		var coming := false
		if plan["target"] == sim.commander and plan["hits"] > 0:
			coming = true
			result["attacks"] += plan["hits"] * plan["damage"]
		for skill: Dictionary in plan["skills"]:
			for entry: Dictionary in skill["targets"]:
				if entry["unit"] == sim.commander:
					coming = true
					stripped = stripped or entry.get("unblockable", false)
					if not entry["stopped"]:
						result["skills"] += entry["damage"]
						result["burn"] += entry.get("burn", 0)
		if coming:
			result["attackers"] += 1
		elif sim.marks != null and plan["target"] == sim.commander and sim.marks.is_running(sim.find_unit(id)):
			result["running"] += 1
	if stripped: # Skills come first: your Shield is gone before the attacks.
		result["shield"] = 0
	result["loss"] = maxi(result["attacks"] - result["shield"], 0) + result["skills"] + BossGrowth.burn_loss(sim, result["burn"])
	result["deadly"] = result["loss"] > 0 and result["loss"] >= sim.commander.hp
	return result


## Damage of one hit on a unit of your side, before Block.
static func hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float, basic: bool, sized: bool = true) -> int:
	var damage := amount
	if source.get_status(BattleUnit.Status.WEAK) > 0:
		damage *= sim.rules.weak_factor
	if sim.relic_rules != null:
		damage *= sim.relic_rules.damage_factor(sim, source)
	if sized:
		damage *= sim._enemy_factor(source, basic)
	var wheel := sim.relic_rules.wheel(sim, source, target, source.element) if sim.relic_rules != null \
		else BattleSim.element_factor(sim.rules, source.element, target.defense_element())
	damage = sim._target_side(damage, source, target, source.element, {}, wheel)
	if basic:
		damage *= BattleSim.defense_factor(target)
	if target.is_commander and sim.skill_rules.draws(source):
		damage *= sim.skill_rules.strike_share()
	if sim.marks != null and target.is_commander:
		damage *= sim.marks.damage_factor(source)
	damage = FlatHits.add(sim, damage, source, target, source.element, basic)
	return maxi(roundi(damage), 0)


static func _ability(sim: BattleSim, unit: BattleUnit) -> Dictionary:
	var damage := {} # BattleUnit -> damage; 0 = only its other effects.
	var aims := unit.skill_aims.duplicate()
	# A hunter chooses again when the turn runs.
	var focus := sim.hunt_target(unit) if sim.planning and sim.is_hunter(unit) else unit.target
	var held: BattleUnit = sim.marks.held_by(unit) if sim.marks != null else null
	if held != null:
		focus = held
	for effect in unit.ability_effects:
		if effect == null or not effect.targets_enemies():
			continue
		if sim.marks != null and _hits_of(effect) > 1:
			sim.marks.begin_volley(unit)
		for i in _hits_of(effect):
			var targets: Array[BattleUnit] = []
			if effect.target == Effect.Target.RANDOM_ENEMY:
				targets.assign(aims.slice(0, effect.target_count))
				targets = sim.skill_rules.aimed_at(sim, unit, targets)
				if sim.marks != null:
					targets = sim.marks.aimed_at(unit, effect.target, targets)
				aims = aims.slice(effect.target_count)
			else:
				targets = sim.get_targets(unit, effect.target, focus, effect.target_count)
			if effect is CorruptEffect:
				targets = (effect as CorruptEffect).with_you(sim, unit, targets)
			for target in targets:
				if target.is_alive():
					var more := hit(sim, unit, target, (effect as DamageEffect).amount_against(sim, target, unit.level - 1), false) \
						if effect is DamageEffect else 0
					damage[target] = int(damage.get(target, 0)) + more
		if sim.marks != null:
			sim.marks.end_volley(unit)
	var rows := _rows(damage)
	if unit.ability_effects.all(func(e: Effect) -> bool:
			return e == null or not e.targets_enemies() or e is CorruptEffect and (e as CorruptEffect).strips_only()):
		for row in rows:
			row["stopped"] = false
			row["unblockable"] = true
	var skill := {"name": unit.ability_name, "text": ability_text(unit), "boss": false, "targets": rows}
	BossGrowth.plan(sim, unit, skill)
	return skill


static func _boss_skill(sim: BattleSim, unit: BattleUnit, skill: BossSkillData) -> Dictionary:
	var damage := {}
	var was := sim.boss_skills.casting
	sim.boss_skills.casting = true
	for entry in sim.boss_skills.planned_hits(sim, skill):
		damage[entry[0]] = hit(sim, unit, entry[0], unit.attack * skill.value("power") / 100.0 * entry[1], false)
	sim.boss_skills.casting = was
	return {"name": skill.display_name, "text": BossSkills.text(skill), "boss": true, "targets": _rows(damage)}


## The bomb goes off when this turn ends, after every other skill.
static func _blast(sim: BattleSim) -> Dictionary:
	var damage := {}
	for hit in sim.trick_rules.blast_hits(sim):
		damage[hit[0]] = hit[1]
	return {"name": "Explosion", "text": sim.trick_rules.data.describe(sim.world), "boss": false, "targets": _rows(damage)}


static func _rows(damage: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for unit: BattleUnit in damage:
		rows.append({"unit": unit, "damage": damage[unit], "stopped": unit.block > 0})
	return rows


## Its skill with the damage and healing it really does in this fight.
static func ability_text(unit: BattleUnit) -> String:
	return _text(unit, unit.ability_effects)


## The skill after the next one of a unit with two, in the same words; "" without.
static func other_ability_text(unit: BattleUnit) -> String:
	return "" if unit.other_ability_effects.is_empty() else _text(unit, unit.other_ability_effects)


static func _text(unit: BattleUnit, effects: Array[Effect]) -> String:
	var enemy := unit.team == BattleSim.Team.ENEMY
	var parts: PackedStringArray = []
	for effect in effects:
		if effect == null:
			continue
		var part := (_sized(unit, effect) if enemy else effect).describe(unit.level - 1)
		if enemy and HealRules.reaches_you(effect): # An enemy's heal never reaches You.
			part = part.replace(HealRules.and_you(), "")
		parts.append(part)
	var text := "%s." % ". ".join(parts)
	if enemy: # Effects speak from the side of the caster.
		for words: Array in OWN_WORDS:
			text = text.replace(words[0], words[1])
	return text


## A copy of an enemy's `effect` with the numbers it has in this fight.
static func _sized(unit: BattleUnit, effect: Effect) -> Effect:
	if effect is DamageEffect:
		var damage: DamageEffect = effect.duplicate()
		damage.amount *= unit.skill_factor
		damage.per_level *= unit.skill_factor
		return damage
	if effect is HealEffect and (effect as HealEffect).grows:
		var heal: HealEffect = effect.duplicate()
		var growth := HealRules.growth(heal, unit)
		heal.amount = heal.exact_amount(unit.level - 1) * growth
		heal.per_level = 0.0
		heal.low_bonus = roundi(heal.get_low_bonus(unit.level - 1) * growth)
		heal.low_bonus_per_level = 0
		return heal
	if effect is ShieldEffect and (effect as ShieldEffect).grows:
		var shield: ShieldEffect = effect.duplicate()
		shield.amount = shield.exact_amount(unit.level - 1) * HealRules.growth(shield, unit)
		shield.per_level = 0.0
		return shield
	return effect


static func _hits_of(effect: Effect) -> int:
	return (effect as DamageEffect).hits if effect is DamageEffect else 1


## As in BattleSim._act: the target it has, else the nearest; You when no hero is left.
static func _attack_target(sim: BattleSim, unit: BattleUnit) -> BattleUnit:
	if sim.skill_rules.draws(unit):
		return sim.commander
	if sim.marks != null and sim.marks.goes_for_you(unit):
		return sim.marks.plan_target(unit)
	var held: BattleUnit = sim.marks.held_by(unit) if sim.marks != null else null
	if held != null:
		return held
	var taunt := sim.fusion_rules.taunter(sim, unit) if sim.fusion_rules != null else null
	if taunt == null and sim.totem_rules != null:
		taunt = sim.totem_rules.taunter(sim, unit)
	if taunt != null:
		return taunt
	if sim.is_hunter(unit):
		var prey := sim.hunt_target(unit) if sim.planning else sim._hunter_aim(unit)
		if prey != null or unit.data.hunt == UnitData.Hunt.PLAYER:
			return prey if prey != null or not sim.commander.is_alive() else sim.commander
	var target := unit.target
	if target == null or not target.is_alive() or target.flags.has("wake"):
		target = sim._find_target(unit)
	return target if target != null or not sim.commander.is_alive() else sim.commander


## Attacks left this turn: every step to its target costs one, a Stun its share of the turn.
static func _attacks_left(sim: BattleSim, unit: BattleUnit, target: BattleUnit) -> int:
	if target.is_commander and sim.marks != null and sim.marks.is_running(unit):
		return sim.marks.hits_after_run(unit)
	var cell := BattleSim.PLAYER_CELL if target.is_commander else target.cell
	var steps := maxi(BattleSim.cells_apart(unit.cell, cell) - unit.attack_range, 0)
	if sim.will_jump(unit) or sim.skill_rules.draws(unit) or (sim.marks != null and sim.marks.goes_for_you(unit)):
		steps = 0
	var awake := 1.0 - clampf(float(unit.stun_ticks) / sim.turn_ticks(), 0.0, 1.0)
	return maxi(floori(unit.hits_per_turn() * awake) - steps, 0)
