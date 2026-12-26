class_name FightBooking
extends RefCounted
## Fight stats: who is credited with damage, healing, Block and statuses (FightSources rows).
## Static functions on the state of BattleSim; other scripts call them through it.


## Totals per unit of one side, highest damage first; the player's side includes "You".
## Valid at any tick, also after the fight.
static func team_stats(sim: BattleSim, team: BattleSim.Team = BattleSim.Team.PLAYER) -> Array[Dictionary]:
	var side: Array[BattleUnit] = []
	for unit in sim.units:
		if unit.team == team and not unit.summoned:
			side.append(unit)
	if team == BattleSim.Team.PLAYER:
		side.append_array(sim.companions)
		side.append(sim.commander)
	var order := range(side.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first: int = side[a].stats["damage"]
		var second: int = side[b].stats["damage"]
		return first > second or (first == second and a < b))
	var rows: Array[Dictionary] = []
	for i: int in order:
		var unit := side[i]
		rows.append({"unit": unit, "name": unit.display_name, "damage": unit.stats["damage"], "taken": unit.stats["taken"],
			"healing": unit.stats["healing"], "blocked": unit.stats["blocked"], "shield": unit.stats["shield"],
			"kills": unit.stats["kills"], "by_type": unit.stats["by_type"].duplicate(), "alive": unit.is_alive()})
	return rows


## Totals per attack, skill, hero ability, spell, reaction and relic of the player's side, the
## most damage + healing + shield first. "damage" is counted like in team_stats(); "strong" and
## "weak" are its parts from hits the element wheel raised or lowered. Valid at any tick.
static func source_stats(sim: BattleSim) -> Array[Dictionary]:
	return sim._sources.rows()


## Books what follows on this relic; returns the source to hand back to restore_source().
static func use_relic(sim: BattleSim, relic: RelicData) -> Dictionary:
	var previous := sim._source
	sim._source = _relic_source(sim, relic) if relic != null else {}
	return previous


static func restore_source(sim: BattleSim, previous: Dictionary) -> void:
	sim._source = previous


static func current_source(sim: BattleSim) -> Dictionary:
	return sim._source


static func _relic_source(sim: BattleSim, relic: RelicData) -> Dictionary:
	return FightSources.source(&"relic", relic.id, relic.display_name, sim.commander)


## Empty for enemies: only the player's side is tracked.
static func _unit_source(_sim: BattleSim, unit: BattleUnit, kind: StringName, id: StringName, source_name: String) -> Dictionary:
	return FightSources.source(kind, id, source_name, unit) if unit.team == BattleSim.Team.PLAYER else {}


## Like _unit_source, and counts one use.
static func _cast_source(sim: BattleSim, unit: BattleUnit, kind: StringName, id: StringName, source_name: String) -> Dictionary:
	var from := _unit_source(sim, unit, kind, id, source_name)
	if not from.is_empty():
		_row(sim, from)["uses"] += 1
	return from


## On-hit and hit-count effects: a skill card has its own row, other gear counts as the attack.
static func _gear_source(sim: BattleSim, unit: BattleUnit, skill: Dictionary, otherwise: Dictionary) -> Dictionary:
	return otherwise if skill.is_empty() else _cast_source(sim, unit, &"skill", skill["id"], skill["name"])


## The source of the latest stat change that holds this stat.
static func _mod_source(_sim: BattleSim, unit: BattleUnit, stat: String) -> Dictionary:
	for i in range(unit.mods.size() - 1, -1, -1):
		if unit.mods[i]["stats"].has(stat):
			return unit.mods[i]["source"]
	return {}


static func _skill_id(data: UnitData, index: int) -> StringName:
	return StringName("%s_%d" % [data.id, index])


static func _row(sim: BattleSim, from: Dictionary) -> Dictionary:
	return sim._sources.row(from, sim.find_unit(from["owner"]))


## The row to book on: the current source, else "other" of the unit that gets the credit.
static func _booked(sim: BattleSim, unit: BattleUnit) -> Dictionary:
	return _row(sim, sim._source if not sim._source.is_empty() else FightSources.source(&"other", &"", "Other", unit))


## Runs a relic's start-of-fight hook; one that did something counts as used once.
static func _start_relic(sim: BattleSim, relic: RelicData, effect: RelicEffect) -> void:
	var previous := use_relic(sim, relic)
	effect.on_battle_start(sim)
	sim._source = previous
	for row in sim._sources.rows():
		if row["kind"] == &"relic" and row["id"] == relic.id and row["uses"] == 0:
			_row(sim, _relic_source(sim, relic))["uses"] = 1


## Every skill and ability gets a row up front, so the ones that did nothing show too.
static func _register_sources(sim: BattleSim) -> void:
	for unit in sim.units + ([sim.commander] as Array[BattleUnit]):
		if unit.team == BattleSim.Team.PLAYER:
			_register_unit(sim, unit)


static func _register_unit(sim: BattleSim, unit: BattleUnit) -> void:
	for skill in unit.skill_sources:
		_row(sim, FightSources.source(&"skill", skill["id"], skill["name"], unit))
	if not unit.ability_effects.is_empty():
		_row(sim, FightSources.source(&"hero_skill", &"ability", unit.ability_name, unit))
	if not unit.part_ability.is_empty():
		_row(sim, FightSources.source(&"hero_skill", &"part_ability", unit.part_ability["name"], unit))
	for entry in unit.hero_skills:
		if entry.has("fusion"):
			_row(sim, FightSources.source(&"fusion", entry["fusion"].id, entry["fusion"].display_name, unit))
			continue
		var data: UnitData = entry["unit"]
		_row(sim, FightSources.source(&"hero_skill", _skill_id(data, entry["index"]), data.skill_names[entry["index"]], unit))


## Who applied a status; null when nobody did (relics, perks).
static func _status_source(sim: BattleSim, unit: BattleUnit, status: BattleUnit.Status) -> BattleUnit:
	return sim.find_unit(unit.status_sources.get(status, ""))


## Type of a hit for the damage monitor: attacks are physical, magic goes by its element.
static func damage_type(element: int, magic: bool) -> StringName:
	return BattleSim.ELEMENT_TYPES.get(element, &"magic") if magic else &"physical"


## Books removed HP + block, also per damage type (DAMAGE_TYPES). Uncredited damage to enemies counts for the player.
static func _record_damage(sim: BattleSim, source: BattleUnit, target: BattleUnit, removed: int,
		type: StringName, wheel: float = 1.0, base: int = -1) -> void:
	target.stats["taken"] += removed
	if source == null and target.team == BattleSim.Team.ENEMY:
		source = sim.commander
	if source == null or source.team == target.team:
		return
	source.stats["damage"] += removed
	if removed > 0:
		var by_type: Dictionary = source.stats["by_type"]
		by_type[type] = int(by_type.get(type, 0)) + removed
	if source.team == BattleSim.Team.PLAYER:
		sim.counts.damage += removed
		var booked := _booked(sim, source)
		booked["damage"] += removed
		if removed > 0:
			var typed: Dictionary = booked["by_type"]
			typed[type] = int(typed.get(type, 0)) + removed
		if wheel > 1.0:
			booked["strong"] += removed
		elif wheel < 1.0:
			booked["weak"] += removed
	if removed > 0 and not target.is_alive():
		source.stats["kills"] += 1
	# Healing from damage works with the amount before the Mult.
	var dealt := removed if base < 0 else base
	if source == sim.commander and dealt > 0:
		RelicPoints.you_leech(sim)
