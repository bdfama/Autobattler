class_name FightSetup
extends RefCounted
## Building the units of a fight: heroes with their gear and skills, You and the enemies.
## Static functions on the state of BattleSim; other scripts call them through it.

## Enemies with this attack range or more start in the first BACK_ROWS rows.
const FAR := 3
const BACK_ROWS := 2


## Everything a hero brings: merged-in half, gear, perks and skills.
static func _equip(sim: BattleSim, unit: BattleUnit, card: CardInstance) -> void:
	if card.part != null and card.part.unit != null:
		_apply_part(sim, unit, card.part.unit, card.part_level)
	for item in card.items:
		_apply_item(sim, unit, item)
		for perk in item.perks:
			perk.apply_to_unit(unit)
	for perk in card.perks:
		perk.apply_to_unit(unit)
	unit.own_statuses = unit.statuses.duplicate()
	_add_skills(sim, unit, card)
	_add_hero_skills(sim, unit, card)


static func _apply_hero_relics(sim: BattleSim, unit: BattleUnit) -> void:
	for relic in sim.relics:
		for effect in relic.effects:
			if effect != null:
				effect.apply_to_hero(unit, sim.world)


## Where a unit that was put on `cell` starts: elsewhere when that cell is missing.
static func _start_cell(sim: BattleSim, cell: Vector2i, taken: Dictionary, rows_from: int, rows_to: int) -> Vector2i:
	if not sim.layout.gone.has(cell):
		return cell
	var free := sim.layout.nearest_free(cell, taken, rows_from, rows_to)
	taken[free] = true
	return free


## The last row where an enemy may start: archers and mages stay at the back, away from your side (Davy).
static func last_row(data: UnitData) -> int:
	return BACK_ROWS - 1 if data.attack_range >= FAR else BattleSim.PLAYER_FIRST_ROW - 1


## The player as a fighter (with gear) and what relics give You (whenever `you` is given).
static func _setup_you(sim: BattleSim, floor_number: int, act: int) -> void:
	if sim._you == null:
		return
	var health := float(sim.commander.hp) / sim.commander.max_hp
	sim._you_fights = not sim._you.items.is_empty()
	if sim._you_fights:
		var floors := floor_number - 1 + sim.rules.map_floors * (act - 1)
		sim.commander.attack = int(round(sim.rules.you_attack * (1.0 + sim.rules.you_attack_per_floor * floors)))
		_set_attack_speed(sim, sim.commander, sim.rules.you_attack_interval)
		sim.commander.attack_range = BattleSim.BOARD_WIDTH + BattleSim.BOARD_HEIGHT
		for item in sim._you.items:
			if sim.commander.element == CardData.Element.NEUTRAL:
				sim.commander.element = item.data.element
			_apply_item(sim, sim.commander, item)
			for perk in item.perks:
				perk.apply_to_unit(sim.commander)
		sim.commander.own_statuses = sim.commander.statuses.duplicate()
		_add_skills(sim, sim.commander, sim._you)
	var strength := 0
	var more_hp := 0
	for relic in sim.relics:
		for effect in relic.effects:
			if effect != null:
				strength += effect.you_strength(sim._hero_count, sim.world)
				more_hp += effect.you_hp(sim.world)
	sim.commander.strength += strength
	sim.commander.max_hp += more_hp
	# The same fraction as in the run, so bonus HP never heals you between fights.
	sim.commander.hp = maxi(floori(sim.commander.max_hp * health), 1)


## Hybrid heroes: a share of the merged-in hero's stats, plus its on-hit effects and ability.
static func _apply_part(sim: BattleSim, unit: BattleUnit, part: UnitData, level: int) -> void:
	unit.merged = true
	unit.part_element = part.element
	if HeroMoveData.has_kit(part) and unit.card != null and unit.card.uses_kit():
		_take_best(sim, unit, part, level)
		return
	var share := sim.rules.hybrid_stat_share
	var mult := sim.rules.level_multiplier(level)
	unit.max_hp += int(round(part.hp_at(level, mult) * share))
	unit.hp = unit.max_hp
	unit.attack += int(round(part.attack_at(level, mult) * share))
	unit.crit_chance += int(round(part.crit_chance * share))
	unit.hp_regen += part.hp_regen * share
	unit.skill_magic += int(round(part.magic_power * share))
	unit.skill_armor += int(round(part.armor * share))
	unit.start_block += part.block * share
	for effect in part.on_hit_effects:
		if effect != null:
			unit.part_on_hit.append({"effect": effect, "level": level, "element": part.element})
	if part.hero_class != null:
		# The part's skills are as strong as that hero would be at the merged level.
		unit.part_power = part.skill_power_at(unit.level)
		unit.merge_bonus = sim.rules.pure_merge_bonus if part.element == unit.element else 0.0
		if unit.max_mana <= 0:
			unit.max_mana = part.ability_mana
	elif part.has_ability():
		unit.part_ability = {"name": part.ability_name, "effects": part.ability_effects, "level": level,
			"element": part.element}
		if unit.max_mana <= 0:
			unit.max_mana = part.ability_mana
			unit.ability_name = part.ability_name


## A merged hero of David: the higher of both for every stat, but the attack range of the kept hero.
static func _take_best(sim: BattleSim, unit: BattleUnit, part: UnitData, level: int) -> void:
	var other := _make_unit(sim, part, level, BattleSim.Team.PLAYER, unit.cell)
	unit.max_hp = maxi(unit.max_hp, other.max_hp)
	unit.hp = unit.max_hp
	unit.attack = maxi(unit.attack, other.attack)
	unit.skill_magic = maxi(unit.skill_magic, other.skill_magic)
	unit.skill_armor = maxi(unit.skill_armor, other.skill_armor)
	unit.crit_chance = maxi(unit.crit_chance, other.crit_chance)
	unit.attack_ticks = minf(unit.attack_ticks, other.attack_ticks)
	unit.hp_regen = maxf(unit.hp_regen, other.hp_regen)


## Active skills: every pair of different elements with a matching combo fuses into it.
## A fused skill card (`part`) only combines with its own other half.
## A unit without an ability of its own gets a mana bar for its skills.
static func _add_skills(sim: BattleSim, unit: BattleUnit, card: CardInstance) -> void:
	for skill in card.skills:
		for data: CardData in [skill.data, skill.part]:
			if data != null and data.is_passive():
				unit.skill_sources.append({"id": data.id, "name": data.display_name})
	var remaining: Array[CardInstance] = []
	var fused_cards: Array[CardInstance] = []
	for skill in card.skills:
		if skill.part != null:
			fused_cards.append(skill)
		elif not skill.data.is_passive():
			remaining.append(skill)
	var index := 0
	while index < remaining.size():
		var a := remaining[index]
		var fused := false
		for b: CardInstance in remaining.slice(index + 1):
			var combo := _combo_for(sim, a.data.element, b.data.element) if BattleSim.hero_pairs else null
			if combo == null:
				continue
			_add_combo_cast(sim, unit, combo, mini(a.level, b.level))
			remaining.erase(a)
			remaining.erase(b)
			fused = true
			break
		if not fused:
			index += 1
	for skill in remaining:
		_add_cast(sim, unit, skill.data, skill.level)
	for skill in fused_cards:
		var both_active := not skill.data.is_passive() and not skill.part.is_passive()
		var combo := _combo_for(sim, skill.data.element, skill.part.element) if both_active and BattleSim.hero_pairs else null
		if combo != null:
			_add_combo_cast(sim, unit, combo, mini(skill.level, skill.part_level))
			continue
		if not skill.data.is_passive():
			_add_cast(sim, unit, skill.data, skill.level)
		if not skill.part.is_passive():
			_add_cast(sim, unit, skill.part, skill.part_level)
	if unit.max_mana <= 0 and not unit.skill_casts.is_empty():
		var mana := 999
		for cast in unit.skill_casts:
			mana = mini(mana, cast["mana"])
		unit.max_mana = mana
		unit.ability_name = unit.skill_casts[0]["name"]


static func _add_cast(_sim: BattleSim, unit: BattleUnit, data: CardData, level: int) -> void:
	if unit.kit and data.gear_skill != &"":
		return # One of its SKILLs (_add_hero_skills).
	unit.skill_sources.append({"id": data.id, "name": data.display_name})
	unit.skill_casts.append({"id": data.id, "name": data.display_name, "effects": data.effects, "level": level,
		"element": data.element, "fx": String(CardData.Element.keys()[data.element]).to_lower(), "combo": false,
		"mana": data.skill_mana, "combo_type": data.combo_type})


static func _add_combo_cast(_sim: BattleSim, unit: BattleUnit, combo: SkillComboData, level: int) -> void:
	unit.skill_sources.append({"id": combo.id, "name": combo.display_name})
	unit.skill_casts.append({"id": combo.id, "name": combo.display_name, "effects": combo.effects, "level": level,
		"element": combo.element_a, "fx": _combo_fx(combo), "combo": true, "mana": combo.mana,
		"combo_type": CardData.ComboType.CHAIN})


static func _combo_fx(combo: SkillComboData) -> String:
	return String(SkillComboData.Fx.keys()[combo.fx]).to_lower()


static func _combo_for(_sim: BattleSim, a: int, b: int) -> SkillComboData:
	if a == b:
		return null
	for combo: SkillComboData in BattleSim.combos:
		if combo.matches(a, b):
			return combo
	return null


## Enemy HP factor of a floor (GameRules.enemy_hp_start / enemy_hp_end, Eternal eternal_hp_growth).
static func enemy_hp_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return _enemy_curve(p_rules, p_rules.enemy_hp_start, p_rules.enemy_hp_end, p_rules.eternal_hp_growth, floor_number, act)


static func enemy_attack_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return _enemy_curve(p_rules, p_rules.enemy_attack_start, p_rules.enemy_attack_end, p_rules.eternal_attack_growth,
		floor_number, act)


static func enemy_skill_curve(p_rules: GameRules, floor_number: int, act: int) -> float:
	return _enemy_curve(p_rules, p_rules.enemy_skill_start, p_rules.enemy_skill_end, p_rules.eternal_attack_growth,
		floor_number, act)


## A straight line from the start of a world to its boss floor; after the last world of the run it goes on
## from that world's end, per floor.
static func _enemy_curve(p_rules: GameRules, starts: Array[float], ends: Array[float], growth: float,
		floor_number: int, act: int) -> float:
	var floors_done := maxi(floor_number - 1, 0)
	var world := clampi(mini(act, p_rules.worlds_per_run), 1, starts.size())
	if act > p_rules.worlds_per_run:
		return ends[world - 1] * p_rules.eternal_start * pow(growth, (act - p_rules.worlds_per_run - 1) * p_rules.map_floors + floors_done + 1)
	var share := clampf(float(floors_done) / maxi(p_rules.map_floors - 1, 1), 0.0, 1.0)
	return lerpf(starts[world - 1], ends[world - 1], share)


## From act 2 on, normal and elite fights bring extra enemies (copies of the encounter's
## units) so the board fills up as the run goes on. The one that leads an Epic comes once.
static func _add_reinforcements(sim: BattleSim, encounter: EncounterData, act: int, taken: Dictionary) -> void:
	if encounter.kind == EncounterData.Kind.BOSS or act <= 1:
		return
	# A composed Eternal fight: Elites without their mobs stand alone, and are never copied.
	if not encounter.parts.is_empty() and not encounter.with_mobs \
			and encounter.enemies.any(func(s: EncounterSlot) -> bool: return s != null and s.elite):
		return
	var pool: Array[EncounterSlot] = []
	for slot in encounter.enemies:
		if slot != null and slot.unit != null and not slot.elite and not ((encounter.champion or encounter.trick != null) and slot == encounter.enemies[0]):
			pool.append(slot)
	if pool.is_empty():
		return
	var extra := mini(int(act * sim.rules.reinforcements_per_act), 8)
	for i in extra:
		var slot := pool[sim.rng.randi_range(0, pool.size() - 1)]
		var cell := Vector2i(-1, -1)
		for attempt in 30:
			var candidate := Vector2i(sim.rng.randi_range(0, BattleSim.BOARD_WIDTH - 1), sim.rng.randi_range(0, last_row(slot.unit)))
			if not taken.has(candidate) and sim.layout.has_cell(candidate):
				cell = candidate
				break
		if cell == Vector2i(-1, -1):
			return
		taken[cell] = true
		sim.units.append(_make_unit(sim, slot.unit, slot.level, BattleSim.Team.ENEMY, cell))


## The boss of a boss fight among `units`: with a rule the first enemy (the leader), also when a
## former boss beside it has more HP; else the toughest enemy type.
static func _mark_bosses(sim: BattleSim, encounter: EncounterData, units: Array[BattleUnit]) -> void:
	var toughest: UnitData = null
	for unit in units:
		if unit.team == BattleSim.Team.ENEMY and (toughest == null or unit.data.max_hp > toughest.max_hp):
			toughest = unit.data
	for unit in units:
		unit.is_boss = unit.team == BattleSim.Team.ENEMY \
				and (unit == sim.leader if encounter.rule != null else unit.data == toughest)


## The enemy of an encounter slot.
static func _make_enemy(sim: BattleSim, slot: EncounterSlot, level: int, cell: Vector2i) -> BattleUnit:
	var unit := _make_unit(sim, slot.unit, level, BattleSim.Team.ENEMY, cell)
	unit.is_elite = slot.elite
	return unit


static func _make_unit(sim: BattleSim, data: UnitData, level: int, team: BattleSim.Team, cell: Vector2i) -> BattleUnit:
	var unit := BattleUnit.new()
	unit.data = data
	unit.passives.assign(data.passives)
	unit.team = team
	unit.display_name = data.display_name
	unit.element = data.element
	unit.level = level
	unit.cell = cell
	var hp_mult := sim.rules.level_multiplier(level)
	var attack_mult := hp_mult
	if team == BattleSim.Team.ENEMY:
		hp_mult *= _enemy_hp_factor(sim) * enemy_hp_curve(sim.rules, sim._floor_number, sim.world) * sim._class_hp
		attack_mult *= _enemy_attack_factor(sim) * enemy_attack_curve(sim.rules, sim._floor_number, sim.world) * sim._class_attack
		unit.skill_factor = enemy_skill_curve(sim.rules, sim._floor_number, sim.world) * sim._class_attack
	if data.hero_class != null and team == BattleSim.Team.PLAYER:
		hp_mult = data.hp_at(level, 1.0) / data.max_hp
		attack_mult = data.attack_at(level, 1.0) / data.attack
	unit.max_hp = int(round(data.max_hp * hp_mult))
	unit.hp = unit.max_hp
	unit.attack = int(round(data.attack * attack_mult))
	_set_attack_speed(sim, unit, data.attack_interval)
	unit.move_ticks = maxi(int(round(data.move_interval * sim.rules.move_tempo * BattleSim.TICKS_PER_SECOND)), 1)
	unit.attack_range = data.attack_range
	unit.on_hit_effects = data.on_hit_effects.duplicate()
	unit.crit_chance = data.crit_chance
	unit.skill_magic = data.magic_power
	unit.skill_armor = data.armor
	unit.start_block = data.block
	if data.hero_class != null:
		_apply_class(sim, unit, data.hero_class, level)
	elif data.has_ability():
		unit.max_mana = data.ability_mana
		unit.ability_name = data.ability_name
		unit.ability_effects = data.ability_effects.duplicate()
		if not data.second_ability_effects.is_empty():
			unit.other_ability_name = data.second_ability_name
			unit.other_ability_effects = data.second_ability_effects.duplicate()
	return unit


## Class growth of a hero besides HP and attack.
static func _apply_class(_sim: BattleSim, unit: BattleUnit, hero_class: HeroClassData, level: int) -> void:
	var up := level - 1
	unit.crit_chance += hero_class.crit_growth * up
	unit.skill_magic += hero_class.magic_growth * up
	unit.skill_armor += hero_class.armor_growth * up
	unit.max_mana = hero_class.skill_mana
	# The old start mana as a share of a turn, so a one-turn skill is never ready in turn 1.
	var start := unit.data.start_mana + hero_class.start_mana_growth * up
	unit.mana = mini(roundi(start * float(GameRules.CHARGE_PER_TURN) / maxi(hero_class.skill_mana, 1)), GameRules.CHARGE_PER_TURN - 1)
	unit.hp_regen = unit.data.hp_regen + hero_class.hp_regen_growth * up


## The picked skills of a hero, own and merged-in ones in turns.
static func _add_hero_skills(_sim: BattleSim, unit: BattleUnit, card: CardInstance) -> void:
	if card.data.unit.hero_class == null:
		return
	unit.base_power = unit.skill_power(false)
	if card.uses_kit():
		for move: HeroMoveData in card.move_skills() + card.item_moves():
			unit.hero_skills.append({"unit": card.data.unit, "index": -1, "part": false, "fusion": move})
		# Two SKILLs share the bar and take turns, so it fills twice as fast.
		unit.charge_rate *= maxi(unit.hero_skills.size(), 1)
		if unit.hero_skills.is_empty() and unit.skill_casts.is_empty():
			unit.max_mana = 0
			unit.mana = 0
		return
	var own := card.active_skills(false)
	var part := card.active_skills(true)
	# A merged hero casts the fusion skill of the half it keeps first.
	if card.part != null and card.part.unit != null:
		var fusion := FusionSkillData.of(card.data.unit)
		if fusion != null:
			unit.hero_skills.append({"unit": card.data.unit, "index": -1, "part": false, "fusion": fusion})
	for i in maxi(own.size(), part.size()):
		if i < own.size():
			unit.hero_skills.append({"unit": card.data.unit, "index": own[i], "part": false})
		if i < part.size():
			unit.hero_skills.append({"unit": card.part.unit, "index": part[i], "part": true})


static func _enemy_hp_factor(sim: BattleSim) -> float:
	match sim._encounter_kind:
		EncounterData.Kind.ELITE:
			return sim.rules.elite_hp_factor
		EncounterData.Kind.BOSS:
			return sim.rules.boss_hp_factor
	return sim.rules.enemy_hp_factor


static func _enemy_attack_factor(sim: BattleSim) -> float:
	match sim._encounter_kind:
		EncounterData.Kind.ELITE:
			return sim.rules.elite_attack_factor
		EncounterData.Kind.BOSS:
			return sim.rules.boss_attack_factor
	return sim.rules.enemy_attack_factor


## The attack interval as a whole number of hits per turn.
static func _set_attack_speed(sim: BattleSim, unit: BattleUnit, interval: float) -> void:
	unit.turn_ticks = sim.turn_ticks()
	unit.attack_ticks = unit.turn_ticks / UnitData.hits_in_turn(interval, sim.rules.turn_seconds, sim.rules.attack_tempo)


## A gear piece; a fused skill (`part`) does the work of both, with their bonuses added up.
static func _apply_item(sim: BattleSim, unit: BattleUnit, item: CardInstance) -> void:
	_apply_gear(sim, unit, item.data, item.level)
	if item.part != null:
		_apply_gear(sim, unit, item.part, item.part_level)


static func _apply_gear(sim: BattleSim, unit: BattleUnit, data: CardData, level: int) -> void:
	unit.attack += data.bonus_attack * level
	unit.max_hp += data.bonus_hp * level
	unit.hp += data.bonus_hp * level
	GearStats.apply(sim, unit, data, level)
	unit.start_block += data.bonus_block
	if data.bonus_thorns != 0:
		unit.change_status(BattleUnit.Status.THORNS, data.bonus_thorns * level)
	unit.crit_chance += data.bonus_crit * level
	unit.bonus_hits += data.bonus_attacks * level
	unit.strength += data.bonus_strength * level
	var skill := {"id": data.id, "name": data.display_name} if data.kind == CardData.Kind.SKILL else {}
	if data.every_n_attacks > 0:
		var stun_turns := 0.0
		if data.nth_attack_stun > 0.0:
			stun_turns = data.nth_attack_stun + data.nth_attack_stun_per_level * (level - 1)
		unit.nth_attacks.append({"every": data.every_n_attacks, "damage": data.nth_attack_damage * level,
			"stun_ticks": sim.ticks(stun_turns), "element": data.element, "count": 0, "skill": skill})
	for effect in data.item_on_hit_effects:
		if effect != null:
			unit.item_on_hit.append({"effect": effect, "level": level, "element": data.element, "skill": skill})
