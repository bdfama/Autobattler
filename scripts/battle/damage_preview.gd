class_name DamagePreview
extends RefCounted
## What a card or skill would do to the enemies if it were played now: a dry run of
## BattleSim.deal_damage without crits, reactions or what relics add afterwards. Uses no rng and
## leaves the sim as it found it. Result: unit id -> {"damage" (before block), "lost" (HP),
## "kills", "effect" (1 strong, -1 weak, 0)}; empty when there is nothing to show, or the targets
## are random.

const _SAVED: Array[String] = ["_current_element", "_magic", "_caster", "_spell_focus", "_reacting",
	"_aim", "_aim_radius", "_aim_shape", "_aim_enemies", "_chosen", "_spell", "_mult_override", "_in_skill", "_stopped",
	"_total"]


static func card(sim: BattleSim, card_instance: CardInstance, aim: Vector2 = BattleSim.NO_AIM,
		chosen: BattleUnit = null) -> Dictionary:
	var data := card_instance.data
	if sim == null or sim.finished or not data.is_castable() or SpellPlay.plays_on_you(sim, data, chosen):
		return {}
	var saved := _save(sim)
	if not data.is_aimed():
		aim = BattleSim.NO_AIM
	elif aim == BattleSim.NO_AIM:
		aim = sim.best_aim(card_instance)
	sim.begin_skill()
	var hits := {}
	var from_hand := not sim.is_own_skill(card_instance)
	sim._mult_override = sim.outlook(card_instance, aim)["mult"]
	sim._reacting = false
	sim._spell_focus = null
	sim._chosen = chosen
	var sure := true
	# The skill of a break or a Bridge goes off first.
	var pair := sim._pair_of(sim.mult.link_of(sim._combo_element(data), data.combo_type))
	if pair != null:
		sure = _pair(sim, pair, BattleSim.NO_AIM, false, sim._pair_level(), hits) # Before the card is aimed.
	sim._current_element = data.element
	sim._magic = true
	sim._caster = sim.commander
	sim._aim = aim
	sim._aim_radius = sim.spell_radius(card_instance)
	sim._aim_shape = data.aim_shape
	sim._aim_enemies = data.aims_at_enemies()
	sim._total = from_hand and sim.skill_rules.wide
	if sim._total and aim != BattleSim.NO_AIM:
		sim._aim_radius = PlayerSkillRules.WHOLE_FIELD
		sim._aim_shape = CardData.AimShape.CIRCLE
	sim._spell = {"card": String(data.id), "effects": data.effects, "group": data.spell_group,
		"level": card_instance.effect_level(), "touched": [], "healed": [], "factor": 1.0, "hits": [],
		"team_hit": sim._team_hit() if from_hand and data.moves.is_empty() else 0, "helped": {}}
	var casts := 1 + card_instance.perk_bonus(&"spell_echo") + (1 if from_hand and sim.skill_rules.is_echo_armed() else 0)
	for _cast in casts:
		for i: int in SpellPlay.effect_order(data.effects):
			var effect := data.effects[i]
			if effect == null or not sure:
				continue
			sim._current_element = data.effect_element(i)
			sim._spell["factor"] = sim._spell_factor(data, sim._current_element)
			sim._spell["tide"] = sim.hero_rules.water_points(sim, sim._current_element) if sim.hero_rules != null else 0
			if effect is DamageEffect:
				sure = _effect(sim, sim.commander, effect, card_instance.effect_level() - 1, null, hits)
			elif data.ultimate and effect is PlayerSkillEffect:
				sim.ultimates.preview(sim, effect, card_instance.effect_level() - 1, hits)
			_statuses(sim, sim.commander, effect, card_instance.effect_level() - 1, null)
			if effect is LegendEffect and effect.kind == LegendEffect.Kind.RECKONING:
				_reckoning(sim, hits)
	var merged := data.merge_combo()
	if sure and merged != null:
		sure = _pair(sim, merged, aim, data.aims_at_enemies(), card_instance.effect_level(), hits)
	var result := _result(hits) if sure else {}
	_restore(sim, saved)
	return result


## The next skill of a hero: its hero skill and what is cast along with it.
static func skill(sim: BattleSim, unit: BattleUnit, aim: Vector2 = BattleSim.NO_AIM,
		chosen: BattleUnit = null) -> Dictionary:
	if sim == null or sim.finished or not unit.is_alive():
		return {}
	var entry: Dictionary = {} if unit.hero_skills.is_empty() else sim._hero_entry(unit, unit.next_skill)
	if entry.has("fusion"):
		return {}
	var saved := _save(sim)
	sim.begin_skill()
	var hits := {}
	sim._mult_override = sim.outlook_skill(unit, aim)["mult"]
	sim._reacting = false
	sim._spell_focus = null
	sim._chosen = chosen
	sim._spell = {}
	sim._aim = BattleSim.NO_AIM
	var focus := sim._cast_focus(unit)
	if focus == null or not focus.is_alive():
		var foes := sim.living(BattleSim.Team.ENEMY)
		focus = null if foes.is_empty() else sim._closest_to_source(unit, foes)
	sim._magic = true
	sim._caster = unit
	var sure := true
	sim._current_element = -1
	sure = _effects(sim, unit, unit.ability_effects, unit.level - 1, focus, hits)
	if sure and not unit.part_ability.is_empty():
		sim._current_element = unit.part_ability["element"]
		sure = _effects(sim, unit, unit.part_ability["effects"], unit.part_ability["level"] - 1, focus, hits)
	if sure and not entry.is_empty() and not sim.skill_aim(unit).is_empty():
		_hero_skill(sim, unit, entry, aim, hits)
	for cast in unit.skill_casts:
		if not sure:
			break
		sim._current_element = cast["element"]
		sim._magic = true
		sim._caster = unit
		sure = _effects(sim, unit, cast["effects"], cast["level"] - 1, focus, hits)
	var result := _result(hits) if sure else {}
	_restore(sim, saved)
	return result


static func _hero_skill(sim: BattleSim, unit: BattleUnit, entry: Dictionary, aim: Vector2, hits: Dictionary) -> void:
	var source: UnitData = entry["unit"]
	var hero_class := source.hero_class
	var index: int = entry["index"]
	if aim == BattleSim.NO_AIM:
		aim = sim.best_skill_aim(unit)
	if aim == BattleSim.NO_AIM:
		return
	var power := sim._merged_power(unit, entry["part"]) * sim._timing_factor(hero_class)
	if sim.relic_rules != null:
		power *= sim.relic_rules.skill_factor()
	var amount := HeroSkill.exact_damage(power, HeroSkill.TEMPLATES[index]["damage"], HeroSkill.share_of(source, index))
	sim._magic = hero_class.magic_damage
	sim._current_element = source.element
	for foe in sim.skill_aim_targets(unit, aim):
		_hit(sim, unit, foe, amount, {}, hits)


static func _pair(sim: BattleSim, pair: SkillComboData, aim: Vector2, at_enemies: bool, level: int, hits: Dictionary) -> bool:
	var foes := sim.living(BattleSim.Team.ENEMY)
	if foes.is_empty():
		return true
	var target := sim.chosen_foe()
	if target == null:
		target = sim._closest_to(foes, aim) if aim != BattleSim.NO_AIM and at_enemies \
			else sim._closest_to_source(sim.commander, foes)
	sim._spell = {}
	sim._current_element = pair.element_a
	sim._magic = true
	sim._caster = sim.commander
	sim._aim = BattleSim.NO_AIM
	var outer_skill := sim.begin_skill()
	var sure := _effects(sim, sim.commander, pair.effects, level - 1, target, hits)
	sim.end_skill(outer_skill)
	return sure


static func _effects(sim: BattleSim, source: BattleUnit, effects: Array, level: int, focus: BattleUnit, hits: Dictionary) -> bool:
	for effect: Effect in effects:
		if effect is DamageEffect and not _effect(sim, source, effect, level, focus, hits):
			return false
		_statuses(sim, source, effect, level, focus)
	return true


## Shock, Poison (double_if) and Burn raise the hits that follow them, so the dry run lays them too; so does lost Block.
static func _statuses(sim: BattleSim, source: BattleUnit, effect: Effect, level: int, focus: BattleUnit) -> void:
	if effect is RemoveBlockEffect and effect.target != Effect.Target.RANDOM_ENEMY:
		for target in sim.get_targets(source, effect.target, focus, effect.target_count, sim._chosen):
			target.block = 0
			sim._stopped.erase(target)
	var status := effect as ApplyStatusEffect
	if status == null or not status.status in [BattleUnit.Status.SHOCK, BattleUnit.Status.POISON, BattleUnit.Status.BURN] or not status.targets_enemies() \
			or status.target == Effect.Target.RANDOM_ENEMY:
		return
	for target in sim.get_targets(source, status.target, focus, status.target_count, sim._chosen):
		if target.team != BattleSim.Team.ENEMY or sim._immune(target, status.status) or sim.use_block(target):
			continue
		if status.status == BattleUnit.Status.SHOCK:
			target.statuses[BattleUnit.Status.SHOCK] = maxi(target.get_status(BattleUnit.Status.SHOCK), 1)
			continue
		var stacks := sim._scaled(status.get_stacks(level))
		if sim.relic_rules != null:
			stacks = sim.relic_rules.status_stacks(sim, source, target, status.status, stacks, sim._current_element)
		var total := target.get_status(status.status) + stacks
		target.statuses[status.status] = mini(total, sim.rules.max_poison) if status.status == BattleUnit.Status.POISON else total


## Reckoning's own hits; the statuses go too, so a second cast finds none.
static func _reckoning(sim: BattleSim, hits: Dictionary) -> void:
	var reckoning := sim.legends.reckoning
	for hit in reckoning.hits(sim):
		var foe: BattleUnit = hit["unit"]
		_hit(sim, sim.commander, foe, hit["amount"], reckoning.options(sim), hits)
		for status: int in hit["statuses"]:
			foe.statuses.erase(status)


## False when the targets are random.
static func _effect(sim: BattleSim, source: BattleUnit, effect: DamageEffect, level: int, focus: BattleUnit,
		hits: Dictionary) -> bool:
	if not effect.targets_enemies():
		return true
	var everybody := sim._hits_all(source, effect)
	if effect.target == Effect.Target.RANDOM_ENEMY and not everybody:
		return false
	for i in effect.hits:
		for target in sim.living(BattleSim.Team.ENEMY) if everybody \
				else effect.chain(sim, sim.get_targets(source, effect.target, focus, effect.target_count, sim._chosen)):
			_hit(sim, source, target, effect.amount_against(sim, target, level), sim.hit_options(effect), hits)
	return true


static func _hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float, options: Dictionary,
		hits: Dictionary) -> void:
	if target.team != BattleSim.Team.ENEMY or not target.is_alive() or target.summoned or target.flags.has("wake"):
		return
	if amount > 0.0 and UnitPassives.hide_up(sim, source, target):
		target.flags[UnitPassives.HIDE] = sim.turn
		hits[target.id] = hits.get(target.id, {"unit": target, "hp": target.hp, "damage": 0, "effect": 0})
		return
	var element: int = sim._current_element if sim._current_element >= 0 else int(source.element)
	if sim.relic_rules != null:
		element = sim.relic_rules.hit_element(sim, source, element, false)
	var damage := sim._scaled_hit(amount)
	if source.get_status(BattleUnit.Status.WEAK) > 0:
		damage *= sim.rules.weak_factor
	if not sim._spell.is_empty() and source.is_commander:
		damage *= sim._spell["factor"]
		if sim._spell.has("helped") and not sim._spell["helped"].has(target):
			sim._spell["helped"][target] = true
			damage += sim._spell["team_hit"]
	if sim.relic_rules != null:
		damage *= sim.relic_rules.damage_factor(sim, source)
	if sim.boss_rules != null:
		damage *= sim.boss_rules.damage_factor(sim, source, false)
	if sim.ban_rules != null:
		damage *= sim.ban_rules.damage_factor(sim, source, element, false, &"")
	var true_damage: bool = options.get("true", false)
	var pierce := 100 if true_damage else sim.block_pierce(source, element, options.get("pierce", 0))
	var wheel := sim.relic_rules.wheel(sim, source, target, element) if sim.relic_rules != null \
		else BattleSim.element_factor(sim.rules, element, target.defense_element())
	if true_damage:
		wheel = 1.0
	damage = sim._target_side(damage, source, target, element, options, wheel)
	damage = FlatHits.add(sim, damage, source, target, element)
	var total := maxi(int(round(damage)), 0)
	var rest := damage - total
	if target.flags.get("drone", false):
		total = 0
	if sim.boss_rules != null:
		total = sim.boss_rules.incoming(target, total)
	if total > 0:
		total = maxi(int(round((total + rest) * sim._mult_factor(source, target))), 0)
	var hit: Dictionary = hits.get(target.id, {"unit": target, "hp": target.hp, "damage": 0, "effect": 0})
	if options.get("strip_block", false):
		target.block = 0
		sim._stopped.erase(target)
	var blocked := sim.take_block(target, total, pierce)
	target.hp = maxi(target.hp - (total - blocked), sim._hp_floor(target))
	hit["damage"] += total
	hit["effect"] = signi(int(signf(wheel - 1.0)))
	hits[target.id] = hit


static func _result(hits: Dictionary) -> Dictionary:
	var result := {}
	for id: String in hits:
		var hit: Dictionary = hits[id]
		var unit: BattleUnit = hit["unit"]
		result[id] = {"damage": hit["damage"], "lost": hit["hp"] - unit.hp, "kills": unit.hp <= 0,
			"effect": hit["effect"]}
	return result


## The enemies carry the outcome of earlier hits during the dry run (who is weakest, who is
## dead, Shock), so their HP, block and statuses are kept here too.
static func _save(sim: BattleSim) -> Array:
	var fields := _SAVED.map(func(name: String) -> Variant: return sim.get(name))
	var foes := sim.living(BattleSim.Team.ENEMY).map(func(u: BattleUnit) -> Array:
		return [u, u.hp, u.block, u.statuses.duplicate(), u.flags.get(UnitPassives.HIDE, -1)])
	var blow := sim.blows.save()
	sim.blows.open() # The dry run is one blow (BlowLimit).
	return [fields, foes, blow]


static func _restore(sim: BattleSim, saved: Array) -> void:
	for i in _SAVED.size():
		sim.set(_SAVED[i], saved[0][i])
	for kept: Array in saved[1]:
		var unit: BattleUnit = kept[0]
		unit.hp = kept[1]
		unit.block = kept[2]
		unit.statuses = kept[3]
		if kept[4] >= 0:
			unit.flags[UnitPassives.HIDE] = kept[4]
		else:
			unit.flags.erase(UnitPassives.HIDE)
	sim.blows.restore(saved[2])
