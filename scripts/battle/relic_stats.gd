class_name RelicStats
extends RefCounted
## The stat bonuses of RelicRules: which units a relic means and what it adds to them.
## State of the fight stays in RelicRules.


static func _matches(relics: RelicRules, unit: BattleUnit, who: String) -> bool:
	if who == "enemies":
		return unit.team == BattleSim.Team.ENEMY
	if unit.team != BattleSim.Team.PLAYER:
		return false
	if who == "all":
		return true
	if who == "you":
		return unit.is_commander
	if unit.is_commander or unit.is_totem():
		return false
	for word in who.split("&", false):
		var number := int(word.get_slice(":", 1))
		var ok := true
		match word.get_slice(":", 0):
			"class":
				ok = unit.data.unit_class == number
			"element":
				ok = unit.defense_element() == number
			"type":
				ok = relics.is_type(unit, number)
			"front":
				ok = unit.flags["zone"] == UnitData.Zone.FRONT
			"back":
				ok = unit.flags["zone"] == UnitData.Zone.BACK
			"merged":
				ok = unit.is_merged()
			"pure":
				ok = not unit.is_merged()
			"alone", "mono", "purist", "led", "column":
				ok = unit.flags[word]
		if not ok:
			return false
	return true


## Every hero counts as one same element; merged heroes are neutral and have none.
static func _one_element(relics: RelicRules, team: Array) -> bool:
	return team.all(func(u: BattleUnit) -> bool: return u.defense_element() != CardData.Element.NEUTRAL \
		and u.defense_element() == team[0].defense_element())


static func _refresh_unit(relics: RelicRules, sim: BattleSim, unit: BattleUnit) -> void:
	if unit.summoned:
		return
	var total := {}
	var opening := relics.is_opening(sim)
	var opening_speed := 0.0
	for mod in relics._mods:
		if not _matches(relics, unit, mod["who"]):
			continue
		var amount: float = mod["amount"]
		if mod["when"] == "opening" and mod["stat"] == "speed" and amount > 0.0:
			opening_speed += amount
		match mod["when"]:
			"opening":
				if not opening:
					continue
			"late":
				if opening:
					continue
			"healthy":
				if unit.hp * 2 < unit.max_hp:
					continue
			"hurt":
				if unit.hp * 2 >= unit.max_hp:
					continue
			"grow":
				amount *= int(mod["stacks"])
			"stacked":
				if int(mod["stacks"]) == 0:
					continue
		_sum(relics, total, mod["stat"], amount)
	for entry in relics._timed:
		if entry["unit"] == unit and sim.tick < entry["until"]:
			_sum(relics, total, entry["stat"], entry["amount"])
	if unit.team == BattleSim.Team.PLAYER:
		_special_stats(relics, sim, unit, total, opening, opening_speed)
	unit.bonus = total
	for stat in RelicRules.FIELDS:
		var value := int(round(float(total.get(stat, 0.0))))
		var change := value - int(unit.bonus_applied.get(stat, 0))
		if change == 0:
			continue
		unit.bonus_applied[stat] = value
		match stat:
			"str":
				unit.strength += change
			"crit":
				unit.crit_chance += change
	_give_block(relics, sim, unit)


## "block" is Block (the whole part) that is handed out once, when it starts to count.
static func _give_block(relics: RelicRules, sim: BattleSim, unit: BattleUnit) -> void:
	if not relics._started or unit.companion:
		return
	var whole := int(float(unit.bonus.get("block", 0.0)) + 0.001)
	var more := whole - int(unit.bonus_applied.get("block", 0))
	if more <= 0:
		return
	unit.bonus_applied["block"] = whole
	var previous_source := sim._source
	var source := relics.stat_source(sim, unit, ["block"] as Array[String])
	if not source.is_empty():
		sim._source = source
	for i in more:
		sim.gain_block(unit)
	sim._source = previous_source


static func _sum(relics: RelicRules, total: Dictionary, stat: String, amount: float) -> void:
	total[stat] = float(total.get(stat, 0.0)) + amount


static func _special_stats(relics: RelicRules, sim: BattleSim, unit: BattleUnit, total: Dictionary, opening: bool, opening_speed: float) -> void:
	BuildRelics.stats(relics, unit, total)
	if relics.has(&"singularity") and not opening:
		_sum(relics, total, "block", 1.0 if opening_speed > 0.0 else 0.0)
		_sum(relics, total, "mregen", opening_speed * relics.val(&"singularity", "convert"))
	if relics.has(&"metronome"):
		if sim.turn % 2 == 0:
			_sum(relics, total, "str", relics.val(&"metronome", "strength"))
		else:
			_sum(relics, total, "hurt", -relics.val(&"metronome", "taken"))
	if relics.has(&"martyr"):
		_sum(relics, total, "str", relics._deaths * relics.val(&"martyr", "strength"))
		_sum(relics, total, "crit", relics._deaths * relics.val(&"martyr", "crit"))
	if relics.has(&"toxic_asset"):
		var count := 0
		for status in RelicRules.DEBUFFS:
			count += int(unit.get_status(status) > 0)
		_sum(relics, total, "str", count * relics.val(&"toxic_asset", "strength"))
		_sum(relics, total, "leech", count * relics.val(&"toxic_asset", "steal"))
	if relics.has(&"shield_sword") and unit.block > 0:
		_sum(relics, total, "str", unit.block * relics.val(&"shield_sword", "share"))
	if unit.card != null and unit.card.scars > 0 and relics.has(&"veteran"):
		_sum(relics, total, "block", relics.val(&"veteran", "block"))
		_sum(relics, total, "hp", unit.card.scars * relics.val(&"veteran", "hp"))
	if relics.has(&"sunset") and not opening and not unit.is_commander:
		var crit := unit.crit_chance - int(unit.bonus_applied.get("crit", 0)) + float(total.get("crit", 0.0))
		_sum(relics, total, "crit", -crit)
		_sum(relics, total, "str", floorf(crit / relics.val(&"sunset", "crit")) * relics.val(&"sunset", "strength"))
		_sum(relics, total, "block", relics.val(&"sunset", "block"))
