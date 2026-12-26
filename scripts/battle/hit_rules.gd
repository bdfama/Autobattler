class_name HitRules
extends RefCounted
## Damage on hits and HP loss: basic attacks, hits of effects, relics and fusion skills,
## and HP lost past Block (Burn, Thorns).
## Static functions on the state of BattleSim; other scripts call them through it.


## `basic_attack` hits can crit. The attacker's Strength raises every hit (FlatHits).
## `options` come from hit_options() for card and ability effects.
static func deal_damage(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float, basic_attack: bool = false,
		options: Dictionary = {}) -> void:
	if not target.is_alive() or target.companion or target.flags.has("wake"):
		return
	if sim.skill_rules.mirrors(sim, target):
		sim.skill_rules.note_hit(sim, source, target, amount)
		return
	if target.summoned:
		if not basic_attack and SpiritRules.boss_hit(sim, source, target, amount):
			return
		var hit := FlatHits.add(sim, scaled_hit(sim, amount), source, target,
			source.element_of_hit(sim._current_element, basic_attack))
		sim.wisp_cards.summons(sim).hurt_summon(sim, source, target, int(round(hit)), "", basic_attack)
		return
	if (sim.perk_rules != null and not basic_attack and sim.perk_rules.dodges(sim, source, target)) or untouchable(sim, target, source):
		sim._emit("miss", {"source": source.id, "target": target.id})
		return
	if UnitPassives.hide_takes(sim, source, target, amount):
		return
	var element := source.element_of_hit(sim._current_element, basic_attack)
	if sim.relic_rules != null:
		element = sim.relic_rules.hit_element(sim, source, element, basic_attack)
		if sim.relic_rules.elements.tracking and target.team == BattleSim.Team.ENEMY:
			sim.relic_rules.elements.card_hits[target] = true
	var damage := scaled_hit(sim, amount)
	if source.get_status(BattleUnit.Status.WEAK) > 0:
		damage *= sim.rules.weak_factor
	# A direct hit of the spell itself: not of a reaction, a relic or a pair skill on the way.
	if not sim._spell.is_empty() and source.is_commander and target.team == BattleSim.Team.ENEMY and not sim._reacting and not sim._no_marks:
		damage *= sim._spell["factor"]
		if not sim._spell["helped"].has(target):
			sim._spell["helped"][target] = true
			damage += sim._spell["team_hit"] * sim._repeat_factor
		sim._spell["hits"].append({"target": target, "element": element, "amount": amount * float(sim._spell["factor"])})
	var crit := false
	var crit_factor := sim.rules.crit_multiplier
	if sim.relic_rules != null:
		crit_factor = sim.relic_rules.crit_multiplier(source, crit_factor)
	crit_factor += source.mod_of("crit_damage") / 100.0
	var watchful := UnitPassives.has(target, &"watchful")
	if watchful:
		crit_factor = 1.0
	if options.get("crit", 0) > 0 and not sim.forecasting and sim.rng.randi_range(1, 100) <= options["crit"]:
		crit = true
		damage *= crit_factor
	var crits: bool = basic_attack or (source.kit and sim._in_hero_skill and not sim._reacting)
	if crits and source.crit_chance > 0 and not sim.forecasting and sim.rng.randi_range(1, 100) <= mini(source.crit_chance, 100 if source.data == null or source.data.hero_class == null \
			or source.mod_of("crit") >= 100.0 else sim.rules.max_crit):
		crit = true
		damage *= crit_factor
	if basic_attack and not watchful and source.team == BattleSim.Team.PLAYER and source.attacks_made == 1:
		var sure_crit := sim._first_attack_crit()
		if sure_crit > 0.0:
			damage *= maxf(sure_crit / (crit_factor if crit else 1.0), 1.0)
			crit = true
	if sim.perk_rules != null and not crit and sim.perk_rules.forced_crit(source, basic_attack):
		crit = true
		damage *= crit_factor
	if source.kit and not sim._reacting:
		if not crit and ((crits and sim.fusion_rules != null and sim.fusion_rules.moves.forced_crit(sim, source, target, basic_attack))
				or (basic_attack and sim.hero_rules != null and sim.hero_rules.forced_crit(source))):
			crit = true
			damage *= crit_factor
		if basic_attack:
			damage *= HeroMoves.aim_factor(source)
	crit = crit and not watchful
	if sim.relic_rules != null:
		damage *= sim.relic_rules.damage_factor(sim, source)
	damage *= enemy_factor(sim, source, basic_attack)
	if sim.ban_rules != null:
		damage *= sim.ban_rules.damage_factor(sim, source, element, basic_attack, sim._source.get("kind", &""))
	var true_damage: bool = options.get("true", false)
	var pierce := 100 if true_damage else block_pierce(sim, source, element, options.get("pierce", 0))
	var wheel := sim.relic_rules.wheel(sim, source, target, element) if sim.relic_rules != null else BattleSim.element_factor(sim.rules, element, target.defense_element())
	if true_damage:
		wheel = 1.0
	damage = target_side(sim, damage, source, target, element, options, wheel)
	if basic_attack and not true_damage:
		damage *= defense_factor(target)
	var returned := 0.0
	if target == sim.commander and sim.skill_rules.draws(source):
		returned = damage / maxf(sim.damage_taken, 0.01) # In full: as it would hit a hero.
		damage *= sim.skill_rules.strike_share()
	if sim.marks != null and target == sim.commander and (basic_attack or sim._in_skill):
		damage *= sim.marks.damage_factor(source)
	damage = FlatHits.add(sim, damage, source, target, element, basic_attack, crit)
	damage *= UnitPassives.ward_factor(source, target)
	var total := maxi(int(round(damage)), 0)
	# What rounding cut off comes back under the Mult, so a hit is only rounded once.
	var rest := damage - total
	if sim.fusion_rules != null:
		total = sim.fusion_rules.incoming(sim, source, target, total, basic_attack)
	if sim.relic_rules != null:
		total = sim.relic_rules.absorb(sim, target, total)
	if sim.boss_rules != null:
		total = sim.boss_rules.incoming(target, total)
	if options.get("strip_block", false):
		target.block = 0
		sim._stopped.erase(target)
	# The Mult goes in here, once. Whatever derives from this hit (healing, reflects, relics)
	# gets the amounts without it.
	var unmultiplied := total
	if total > 0:
		total = maxi(int(round((total + rest) * mult_factor(sim, source, target))), 0)
	if sim.perk_rules != null and sim.perk_rules.guard(sim, source, target,
			total - (mini(total, target.shield) if basic_attack else (BlockRules.stopped_part(total, pierce) if sim.would_block(target) else 0))):
		total = 0
	var blocked := 0 if basic_attack else sim.take_block(target, total, pierce)
	var shielded := ShieldRules.absorb(sim, target, total) if basic_attack else 0
	var hp_loss := total - blocked - shielded
	var hp_before := target.hp
	if hp_loss > 0:
		DeathRules.note_blow(target, source, _hit_name(sim, source, basic_attack), hp_loss)
	sim._drop_hp(target, hp_loss)
	if basic_attack:
		sim.blows.note_turn(sim, source, target, hp_loss)
	target.stats["blocked"] += blocked + shielded
	var removed := hp_before - target.hp
	var base_blocked := mini(blocked, unmultiplied)
	var base_shielded := mini(shielded, unmultiplied - base_blocked)
	var base_removed := mini(removed, unmultiplied - base_blocked - base_shielded)
	if sim.fusion_rules != null:
		sim.fusion_rules.note_taken(target, base_blocked + base_shielded + base_removed)
	if target == sim.commander:
		sim.counts.you_lost += removed
	sim._cheat_death(target)
	sim._record_damage(source, target, blocked + shielded + removed, BattleSim.damage_type(sim._reaction_element if sim._reacting else element, sim._magic),
		wheel, base_blocked + base_shielded + base_removed)
	sim.counts.on_hit(source, target, blocked + shielded + removed, sim._magic and not basic_attack, crit)
	sim.counts.last_element[target.id] = element
	sim._emit("damage", {"source": source.id, "target": target.id, "amount": hp_loss, "blocked": blocked, "shielded": shielded,
		"hp": target.hp, "block": target.block, "element": element, "crit": crit, "basic": basic_attack,
		"effect": signi(int(signf(wheel - 1.0))), "cause": _hit_name(sim, source, basic_attack)})
	if source.team == BattleSim.Team.PLAYER and target.team == BattleSim.Team.ENEMY:
		sim.biggest_hit = maxi(sim.biggest_hit, hp_loss)
	var thorns := HeroRules.thorns(target)
	if thorns > 0 and source != target and not source.is_commander and source.is_alive():
		var thorns_source := sim._status_source(target, BattleUnit.Status.THORNS)
		var previous_source := sim._source
		sim._source = target.status_rows.get(BattleUnit.Status.THORNS, {})
		lose_hp(sim, source, WorldGrowth.dot(sim, source, thorns * BattleUnit.THORNS_POWER), "Thorns", thorns_source if thorns_source != null else target)
		sim._source = previous_source
	if returned > 0.0:
		sim.skill_rules.strike_back(sim, source, returned)
	var burn := int(target.mod_of("burn_attackers"))
	if burn > 0 and source != target and not source.is_commander and source.is_alive():
		var caster := sim._caster
		sim._caster = target
		var previous_source := sim._source
		sim._source = sim._mod_source(target, "burn_attackers")
		sim.add_status(source, BattleUnit.Status.BURN, burn)
		sim._source = previous_source
		sim._caster = caster
	if hp_loss > 0 or shielded > 0:
		BuildRelics.on_foe_hit(sim, source, target)
	sim._mod_leech(source, target, base_removed, base_shielded)
	if element == CardData.Element.DARK and total > 0 and source.team == BattleSim.Team.PLAYER:
		StatusRules.dark_hit(sim, target)
	sim._check_half_hp(target)
	if not target.is_alive():
		sim._on_died(target, source)
	elif hp_loss > 0 and source.team == BattleSim.Team.PLAYER and target.team == BattleSim.Team.ENEMY:
		sim._mark_or_react(source, target, element)
	if sim.relic_rules != null:
		sim.relic_rules.after_hit(sim, source, target, base_removed, base_blocked, basic_attack, element)
	if sim.perk_rules != null:
		sim.perk_rules.after_hit(sim, source, target)
	if sim.fusion_rules != null and source.team != target.team:
		sim.fusion_rules.after_hit(sim, source, target)
		sim.fusion_rules.moves.on_hp_lost(sim.fusion_rules, sim, source, target, removed)
	if sim.hero_rules != null and source.team != target.team and not sim.finished:
		sim.hero_rules.after_hit(sim, source, target, base_removed, basic_attack, crit)


## What a hit is called when it fells a hero.
static func _hit_name(sim: BattleSim, source: BattleUnit, basic_attack: bool) -> String:
	if basic_attack:
		return "Attack"
	if source.team == BattleSim.Team.ENEMY:
		if sim.boss_skills != null and sim.boss_skills.casting:
			return sim.boss_skills.casting_name
		if sim._in_skill and source.ability_name != "":
			return source.ability_name
	return sim._source.get("name", "Attack")


## DEFENSE of a hero: each point takes 1% off a basic attack.
static func defense_factor(target: BattleUnit) -> float:
	return 1.0 - clampi(target.skill_armor, 0, HeroMoves.DEFENSE_CAP) / 100.0 if target.kit else 1.0


## Nothing of the other side can hit it now (Smoke Bomb, First Shadow).
static func untouchable(sim: BattleSim, target: BattleUnit, source: BattleUnit) -> bool:
	return source.team != target.team and target.kit and \
			(HeroMoves.untouchable(sim, target) or (sim.hero_rules != null and sim.hero_rules.untouchable(sim, target)))


## Percent of a hit that ignores Block: the effect's own and relics.
static func block_pierce(sim: BattleSim, source: BattleUnit, element: int, pierce: int) -> int:
	if sim.relic_rules != null:
		pierce += sim.relic_rules.block_pierce(source, element)
	return clampi(pierce, 0, 100)


## What the damage of an enemy is multiplied by: the size of its skills, and the rule of a boss.
static func enemy_factor(sim: BattleSim, source: BattleUnit, basic_attack: bool) -> float:
	var factor := 1.0
	if not basic_attack and source.team == BattleSim.Team.ENEMY and not (sim.boss_skills != null and sim.boss_skills.casting):
		factor = source.skill_factor
	if sim.boss_rules != null:
		factor *= sim.boss_rules.damage_factor(sim, source, basic_attack)
	return factor


## Everything on the target's side of a hit.
static func target_side(sim: BattleSim, damage: float, source: BattleUnit, target: BattleUnit, element: int, options: Dictionary,
		wheel: float) -> float:
	if target.get_status(BattleUnit.Status.SHOCK) > 0:
		damage *= sim.rules.shock_factor
	damage *= wheel
	damage *= 1.0 + target.mod_of("taken") / 100.0
	if source.team == BattleSim.Team.PLAYER:
		for relic in sim.relics:
			for effect in relic.effects:
				if effect != null:
					damage *= effect.damage_multiplier(element)
	if target.is_commander and source.team == BattleSim.Team.ENEMY:
		damage *= sim.damage_taken
	return damage


## The Mult on a hit: only your side's damage to enemies (uncredited damage counts as yours).
static func mult_factor(sim: BattleSim, source: BattleUnit, target: BattleUnit) -> float:
	if target.team != BattleSim.Team.ENEMY or (source != null and source.team != BattleSim.Team.PLAYER):
		return 1.0
	return sim.mult.hit_value() if sim._mult_override < 0.0 else sim._mult_override


## _scaled() for a hit, which is not rounded yet.
static func scaled_hit(sim: BattleSim, amount: float) -> float:
	if sim._repeat_factor != 1.0 and amount > 0.0:
		amount = maxf(amount * sim._repeat_factor, 1.0)
	if not sim._reacting or amount <= 0.0:
		return amount
	return maxf(amount * (1.0 if sim._full_reaction else sim.rules.reaction_power), 1.0)


## HP loss that ignores Block and Strength (Burn, Thorns). `amount` is before the Mult; pass
## `multiplied` false for damage by the target's max HP.
static func lose_hp(sim: BattleSim, target: BattleUnit, amount: int, cause: String, source: BattleUnit = null, multiplied: bool = true) -> void:
	if not target.is_alive() or target.companion or target.flags.has("wake") or sim.skill_rules.mirrors(sim, target):
		return
	if cause in ["Thorns", "Thorn Armor"] and UnitPassives.has(target, &"thornproof"):
		return
	if target.summoned:
		sim.wisp_cards.summons(sim).hurt_summon(sim, source, target, amount, cause)
		return
	if sim.fusion_rules != null:
		amount = sim.fusion_rules.reduced(target, amount)
		if cause != "Guard":
			amount = sim.fusion_rules.redirected(sim, source, target, amount)
	if sim.boss_rules != null:
		amount = sim.boss_rules.incoming(target, amount)
	var unmultiplied := amount
	if multiplied and not cause in BattleSim.NO_MULT_CAUSES:
		amount = int(round(amount * mult_factor(sim, source, target)))
	if sim.perk_rules != null and cause != "Guard" and sim.perk_rules.guard(sim, source, target, amount):
		amount = 0
	var hp_before := target.hp
	if amount > 0:
		# A curse card goes by its own name.
		var named: bool = sim._source.get("kind", &"") == &"curse" and cause in ["Curse", "Trap"]
		DeathRules.note_blow(target, source, sim._source["name"] if named else cause, amount)
	sim._drop_hp(target, amount)
	if cause == "Burn":
		sim.blows.note_turn(sim, source, target, amount)
	var removed := hp_before - target.hp
	var base_removed := mini(removed, unmultiplied)
	if sim.fusion_rules != null:
		sim.fusion_rules.note_taken(target, base_removed)
	if target == sim.commander:
		sim.counts.you_lost += removed
	sim._cheat_death(target)
	sim._record_damage(source, target, removed, BattleSim.CAUSE_TYPES.get(cause, &"other"), 1.0, base_removed)
	sim.counts.on_loss(source, target, removed, cause)
	sim.counts.last_element[target.id] = CardData.Element.NEUTRAL
	sim._emit("lose_hp", {"target": target.id, "amount": amount, "cause": cause, "hp": target.hp,
		"source": source.id if source != null else ""})
	sim._check_half_hp(target)
	if not target.is_alive():
		sim._on_died(target, source)
	if sim.fusion_rules != null and target.team == BattleSim.Team.ENEMY and (source == null or source.team == BattleSim.Team.PLAYER):
		sim.fusion_rules.moves.on_hp_lost(sim.fusion_rules, sim, source, target, removed)


## Damage by a relic on behalf of a hero: a fixed amount that leaves no mark.
static func relic_damage(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: int, element: int) -> void:
	if sim.finished or amount <= 0:
		return
	var previous := [sim._current_element, sim._magic, sim._reacting, sim._no_marks]
	sim._current_element = element
	sim._reacting = false
	sim._no_marks = true
	sim._deal_skill_damage(source, target, amount, element != CardData.Element.NEUTRAL)
	sim._current_element = previous[0]
	sim._magic = previous[1]
	sim._reacting = previous[2]
	sim._no_marks = previous[3]


## A hit of a fusion skill, apart from whatever is resolving. `reacted` says whether this cast
## already set off its reaction; returns that for the next hit. Without `marks` it leaves none.
static func isolated_hit(sim: BattleSim, source: BattleUnit, target: BattleUnit, amount: float, element: int, magic: bool,
		from: Dictionary, reacted: bool, marks: bool) -> bool:
	if sim.finished or not target.is_alive():
		return reacted
	var previous := [sim._current_element, sim._magic, sim._caster, sim._source, sim._reacting, sim._no_marks, sim._in_hero_skill, sim._skill_reacted,
		sim._spell, sim._aim, sim._trigger_mark, sim._amplify_mark]
	sim._current_element = element
	sim._caster = source
	sim._source = from
	sim._reacting = false
	sim._no_marks = not marks
	sim._in_hero_skill = true
	sim._skill_reacted = reacted
	sim._spell = {}
	sim._aim = BattleSim.NO_AIM
	sim._trigger_mark = false
	sim._amplify_mark = false
	sim._deal_skill_damage(source, target, amount, magic)
	var result := sim._skill_reacted
	sim._current_element = previous[0]
	sim._magic = previous[1]
	sim._caster = previous[2]
	sim._source = previous[3]
	sim._reacting = previous[4]
	sim._no_marks = previous[5]
	sim._in_hero_skill = previous[6]
	sim._skill_reacted = previous[7]
	sim._spell = previous[8]
	sim._aim = previous[9]
	sim._trigger_mark = previous[10]
	sim._amplify_mark = previous[11]
	return result


static func attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> void:
	sim._emit("attack", {"unit": unit.id, "target": foe.id})
	unit.attacks_made += 1
	if unit.team == BattleSim.Team.PLAYER:
		sim.counts.attacks += 1
	var attack_source := sim._unit_source(unit, &"attack", &"", "Basic attack")
	if not attack_source.is_empty():
		sim._row(attack_source)["uses"] += 1
	if misses(sim, unit, foe) \
			or (sim.perk_rules != null and sim.perk_rules.dodges(sim, unit, foe)):
		sim._emit("miss", {"source": unit.id, "target": foe.id})
		return
	sim.gold_rules.on_attack(unit) # Before the damage: the last hit of a fight still pays.
	var strength := unit.attack if sim.hero_rules == null else sim.hero_rules.swing(sim, unit)
	var previous_source := sim._source
	sim._source = attack_source
	deal_damage(sim, unit, foe, strength, true)
	_burn_hit(sim, unit, foe)
	if foe.is_alive() or foe.is_commander:
		sim._caster = unit
		for effect in unit.on_hit_effects:
			if effect != null:
				effect.apply(sim, unit, unit.level - 1, foe)
		for entry in unit.part_on_hit:
			sim._current_element = entry["element"]
			(entry["effect"] as Effect).apply(sim, unit, entry["level"] - 1, foe)
		sim._current_element = -1
		for entry in unit.item_on_hit:
			sim._current_element = entry["element"]
			sim._source = sim._gear_source(unit, entry["skill"], attack_source)
			(entry["effect"] as Effect).apply(sim, unit, entry["level"] - 1, foe)
			sim._current_element = -1
		sim._caster = null
	sim._source = attack_source
	count_attack(sim, unit, foe)
	if sim.perk_rules != null:
		sim.perk_rules.after_attack(sim, unit, foe, strength)
	if sim.fusion_rules != null:
		sim.fusion_rules.after_attack(sim, unit, foe, strength)
	if sim.hero_rules != null and not sim.finished:
		sim.hero_rules.after_attack(sim, unit, foe, strength)
	if sim.totem_rules != null:
		sim.totem_rules.after_attack(sim, unit, foe)
	sim._source = previous_source
	if unit.team == BattleSim.Team.PLAYER and foe.is_alive():
		sim._relic_hook(func(effect: RelicEffect) -> bool: return effect.on_attack(sim, unit, foe))


## The "burn_hits" stat: Burn on whoever a basic attack hits, credited to the attacker.
static func _burn_hit(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> void:
	var burn := int(unit.mod_of("burn_hits"))
	if burn <= 0 or not foe.is_alive():
		return
	var before := [sim._caster, sim._source]
	sim._caster = unit
	sim._source = sim._mod_source(unit, "burn_hits")
	sim.add_status(foe, BattleUnit.Status.BURN, burn)
	sim._caster = before[0]
	sim._source = before[1]


## "miss" and Blind of the attacker and "dodge" of the target. No rng roll when all are 0.
static func misses(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> bool:
	var miss := unit.mod_of("miss") / 100.0
	var dodge := foe.mod_of("dodge") / 100.0
	var blind := BattleUnit.BLIND_MISS if unit.get_status(BattleUnit.Status.BLIND) > 0 else 0.0
	var chance := 1.0 - (1.0 - miss) * (1.0 - dodge) * (1.0 - blind)
	if sim.forecasting and unit.team == BattleSim.Team.ENEMY:
		return false
	return chance > 0.0 and sim.rng.randf() < chance


## Hit-count passives: every Nth basic attack adds its bonus .
static func count_attack(sim: BattleSim, unit: BattleUnit, foe: BattleUnit) -> void:
	for passive in unit.nth_attacks:
		passive["count"] += 1
		if passive["count"] % int(passive["every"]) != 0 or not foe.is_alive():
			continue
		var previous_source := sim._source
		sim._source = sim._gear_source(unit, passive["skill"], sim._source)
		if passive["damage"] > 0:
			sim._current_element = passive["element"]
			deal_damage(sim, unit, foe, passive["damage"])
			sim._current_element = -1
		sim._source = previous_source
		if passive["stun_ticks"] > 0:
			sim.stun(foe, passive["stun_ticks"])
