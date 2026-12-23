class_name RunLog
extends RefCounted
## The stats of one fight as it is kept in RunState.fight_log, shape of tests/fixtures/run_log.json.
## A source is [unit id, kind, id, name, {damage type: amount}, healing, shield, uses].

const UNIT_KEYS: Array[String] = ["taken", "blocked", "shield", "healing", "kills", "damage"]
## The only numbers of an entry that stay float.
const FLOAT_KEYS: Array[String] = ["seconds", "mult"]
const KEYS: Array[String] = ["act", "floor", "name", "kind", "won", "seconds", "mult", "breaks", "biggest", "cards",
	"gold", "units", "sources"]
const SOURCE_SIZE := 8


static func entry(sim: BattleSim, encounter: EncounterData, act: int, floor_number: int, gold: int, won: bool) -> Dictionary:
	var units: Array = []
	for row in sim.team_stats():
		var unit: BattleUnit = row["unit"]
		var made := {"id": _unit_id(unit), "name": row["name"], "level": unit.level}
		for key in UNIT_KEYS:
			made[key] = row[key]
		units.append(made)
	var sources: Array = []
	for row in sim.source_stats():
		var typed := {}
		for type: StringName in row["by_type"]:
			if row["by_type"][type] != 0:
				typed[String(type)] = row["by_type"][type]
		if typed.is_empty() and row["healing"] == 0 and row["shield"] == 0 and row["uses"] == 0:
			continue
		sources.append([_unit_id(row["unit"]), String(row["kind"]), String(row["id"]), row["name"], typed,
			row["healing"], row["shield"], row["uses"]])
	return {"act": act, "floor": floor_number, "name": encounter.display_name, "kind": int(encounter.kind), "won": won,
		"seconds": snappedf(sim.tick / float(BattleSim.TICKS_PER_SECOND), 0.1), "mult": snappedf(sim.mult.best, 0.01),
		"breaks": sim.mult.broken_combos, "biggest": sim.biggest_hit, "cards": sim.cards_played, "gold": gold,
		"units": units, "sources": sources}


static func pack(fight: Dictionary) -> String:
	return JSON.stringify(fight, "", false)


## {} when the text is not a whole entry.
static func unpack(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if not data.has_all(KEYS) or not data["units"] is Array or not data["sources"] is Array:
		return {}
	for unit: Variant in data["units"]:
		if not unit is Dictionary or not unit.has_all(["id", "name", "level"]) or not unit.has_all(UNIT_KEYS):
			return {}
	for source: Variant in data["sources"]:
		if not source is Array or source.size() != SOURCE_SIZE or not source[4] is Dictionary:
			return {}
	# Rounded like in entry(): reading JSON can be off in the last digit.
	data["seconds"] = snappedf(data["seconds"], 0.1)
	data["mult"] = snappedf(data["mult"], 0.01)
	return _whole(data)


static func _unit_id(unit: BattleUnit) -> String:
	if unit.is_commander:
		return "you"
	return String(unit.data.id if unit.data != null else unit.card.data.id)


## JSON reads every number as float.
static func _whole(value: Variant) -> Variant:
	if value is float:
		return int(value) if value == floorf(value) else value
	if value is Array:
		return value.map(_whole)
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[key] = value[key] if key in FLOAT_KEYS else _whole(value[key])
		return out
	return value
