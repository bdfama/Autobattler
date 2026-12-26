class_name RelicSetup
extends RefCounted
## Before the fight of RelicRules: Forced Fusion and what relics do to units as they are built.
## State of the fight stays in RelicRules.


## Forced Fusion: the first Nature and Mech hero that are not merged fight as one.
static func fuse(relics: RelicRules, heroes: Array) -> Array:
	if not relics.has(&"forced_fusion"):
		return heroes
	var nature: Dictionary = {}
	var mech: Dictionary = {}
	for entry: Dictionary in heroes:
		var hero: CardInstance = entry["card"]
		if hero.origin == CardInstance.Origin.NATURE and nature.is_empty():
			nature = entry
		elif hero.origin == CardInstance.Origin.MECH and mech.is_empty():
			mech = entry
	if nature.is_empty() or mech.is_empty():
		return heroes
	var keep := nature
	var other := mech
	if (mech["card"] as CardInstance).level > (nature["card"] as CardInstance).level:
		keep = mech
		other = nature
	var hero: CardInstance = keep["card"]
	relics._fused_hero = hero
	var fused := CardInstance.new(hero.data, hero.level)
	fused.origin = CardInstance.Origin.HYBRID
	fused.items = hero.items
	fused.perks = hero.perks
	fused.wound = hero.wound
	fused.scars = hero.scars
	fused.skill_picks = hero.skill_picks.duplicate()
	fused.part = (other["card"] as CardInstance).data
	fused.part_level = (other["card"] as CardInstance).level
	var result: Array = []
	for entry: Dictionary in heroes:
		if entry == keep:
			result.append({"card": hero, "cell": entry["cell"], "build": fused})
		elif entry != other:
			result.append(entry)
	return result


## Units are built: remember their base values and apply everything that works all fight.
static func setup(relics: RelicRules, sim: BattleSim) -> void:
	for unit in sim.units:
		if unit.is_totem():
			unit.flags["zone"] = -1
	var team := relics._heroes(sim)
	for unit in team:
		var zone := BattleSim.zone_of_row(unit.cell.y)
		unit.flags["zone"] = zone
		unit.flags["alone"] = not team.any(func(u: BattleUnit) -> bool: return u != unit and sim.cells_apart(u.cell, unit.cell) <= 1)
		unit.flags["led"] = team.any(func(u: BattleUnit) -> bool: return u.cell == unit.cell + Vector2i(0, 1))
		unit.flags["column"] = team.any(func(u: BattleUnit) -> bool: return u != unit and u.cell.x == unit.cell.x)
	var mono := team.size() > 1 and RelicStats._one_element(relics, team)
	var merged := team.any(func(u: BattleUnit) -> bool: return u.is_merged())
	for unit in team:
		unit.flags["mono"] = mono
		unit.flags["purist"] = not merged
		_setup_hero(relics, sim, unit)
	if relics.has(&"rearguard"):
		var empty := 0
		for x in BattleSim.BOARD_WIDTH:
			empty += int(sim.layout.has_cell(Vector2i(x, BattleSim.PLAYER_FIRST_ROW)) and not team.any(func(u: BattleUnit) -> bool: return u.cell == Vector2i(x, BattleSim.PLAYER_FIRST_ROW)))
		for unit in team:
			if unit.flags["zone"] == UnitData.Zone.BACK:
				relics._timed.append({"unit": unit, "source": {}, "stat": "str", "amount": empty * relics.val(&"rearguard", "strength"), "until": RelicRules.NEVER})
				relics._timed.append({"unit": unit, "source": {}, "stat": "crit", "amount": empty * relics.val(&"rearguard", "crit"), "until": RelicRules.NEVER})
	relics.refresh(sim)
	for unit in team + ([sim.commander] as Array[BattleUnit]):
		var share := float(unit.hp) / unit.max_hp
		var more := RelicPoints.max_hp(unit)
		if more != unit.max_hp:
			unit.max_hp = more
			unit.hp = clampi(int(round(unit.max_hp * share)), 1, unit.max_hp)
		if unit.max_mana > 0:
			unit.charge_factor *= maxf(1.0 + unit.bonus_of("maxmana") / 100.0, 0.1)
			sim.set_bar(unit)
			unit.mana = clampi(unit.mana + GameRules.charge_share(int(unit.bonus_of("smana"))), 0, unit.max_mana - 1)
	if relics.has(&"domino"):
		for unit in team:
			if unit.flags["led"] and unit.max_mana > 0 and not sim.is_silenced(unit):
				for other in team:
					if other.cell == unit.cell + Vector2i(0, 1):
						unit.mana = mini(unit.mana + int(other.mana * relics.val(&"domino", "mana") / 100.0), unit.max_mana - 1)


## Companions stand nowhere, so no rule about places fits them. Their charge is not touched.
static func setup_companions(relics: RelicRules, sim: BattleSim) -> void:
	var team := sim.companions
	var mono := team.size() > 1 and RelicStats._one_element(relics, team)
	var merged := team.any(func(u: BattleUnit) -> bool: return u.is_merged())
	for unit in team:
		unit.flags.merge({"zone": -1, "alone": false, "led": false, "column": false, "mono": mono, "purist": not merged})
		_setup_hero(relics, sim, unit)
		RelicStats._refresh_unit(relics, sim, unit)
		# Some classes draw their skill power from HP.
		unit.max_hp = RelicPoints.max_hp(unit)
		unit.hp = unit.max_hp


static func _setup_hero(relics: RelicRules, _sim: BattleSim, unit: BattleUnit) -> void:
	if relics._fused_hero != null and unit.card == relics._fused_hero:
		for pair: Array in [["hp", "hp"], ["str", "power"]]:
			relics._timed.append({"unit": unit, "source": {}, "stat": pair[0], "amount": relics.val(&"forced_fusion", pair[1]), "until": RelicRules.NEVER})
	if relics.has(&"stat_swap"):
		unit.strength += int(round(unit.attack * relics.val(&"stat_swap", "share") / 100.0))
	if relics.has(&"zero_mana"):
		unit.max_mana = 0
		unit.mana = 0
		unit.hero_skills.clear()
		unit.skill_casts.clear()
		unit.part_ability = {}
		unit.ability_effects = []
	if relics.has(&"mirror_grid") and unit.flags["zone"] == UnitData.Zone.FRONT:
		unit.attack_range = maxi(unit.attack_range, int(relics.val(&"mirror_grid", "range")))
	if unit.kit:
		_kit_skills(relics, unit)
		return
	if relics.has(&"extra_skill") and unit.level >= 3 and unit.data.hero_class != null and not unit.hero_skills.is_empty():
		var used: Array = unit.hero_skills.filter(func(s: Dictionary) -> bool: return not s["part"]).map(func(s: Dictionary) -> int: return s["index"])
		for index in HeroSkill.choices(unit.level):
			if not used.has(index):
				unit.hero_skills.append({"unit": unit.data, "index": index, "part": false})
				break
	if relics.has(&"minimalist") and unit.hero_skills.size() > 1:
		# The hero's own first skill: not the fusion skill or one of the merged-in hero.
		unit.hero_skills.assign(unit.hero_skills.filter(
			func(s: Dictionary) -> bool: return not s["part"] and not s.has("fusion")).slice(0, 1))


## A hero with SKILLs of its own choice: one more of its class, or only the first.
static func _kit_skills(relics: RelicRules, unit: BattleUnit) -> void:
	if unit.hero_skills.is_empty():
		return
	unit.charge_rate /= unit.hero_skills.size()
	if relics.has(&"extra_skill") and unit.level >= HeroMoveData.LEVELS:
		for move: HeroMoveData in HeroMoveData.skills_of(unit.data.unit_class):
			if not unit.hero_skills.any(func(s: Dictionary) -> bool: return s["fusion"] == move):
				unit.hero_skills.append({"unit": unit.data, "index": -1, "part": false, "fusion": move})
				break
	if relics.has(&"minimalist"):
		unit.hero_skills.resize(1)
	unit.charge_rate *= unit.hero_skills.size()
