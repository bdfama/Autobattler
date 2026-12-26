class_name RunStats
extends RefCounted
## The numbers of a finished run (RunState.fights(), shape of tests/fixtures/run_log.json),
## filtered and summed for RunEndView. Pure: no nodes and no autoloads.
## The damage type filter changes damage only.

const TYPES: Array[StringName] = [&"physical", &"magic", &"fire", &"water", &"earth", &"light",
	&"dark", &"lightning", &"other"]
## Source groups in chip order; "" is everything. A kind that is not listed counts as Other.
const GROUPS: Array[StringName] = [&"", &"spell", &"hero_skill", &"recipe", &"attack", &"reaction", &"skill", &"relic", &"other"]
const GROUP_NAMES := {&"": "All", &"spell": "Cards", &"hero_skill": "Hero skills", &"recipe": "Recipes",
	&"attack": "Attacks", &"reaction": "Combos", &"skill": "Gear", &"relic": "Relics", &"other": "Other"}

var fights: Array = []
var world: int = 0 ## 0 = all, 1 to worlds(), or eternal().
var kinds: Dictionary = {} ## Fight kind (0 normal, 1 elite, 2 boss) -> true
var types: Dictionary = {} ## Damage type -> true
var owner: StringName = &"" ## Only the sources of this hero.
var group: StringName = &"" ## Only the sources of this group.


func _init(p_fights: Array = []) -> void:
	fights = p_fights
	reset()


## Worlds in a run (GameRules.worlds_per_run).
static func worlds() -> int:
	return BossRuleData.worlds


## `world` value for every act after the last world.
static func eternal() -> int:
	return worlds() + 1


## The filters on the left.
func reset() -> void:
	world = 0
	kinds = {0: true, 1: true, 2: true}
	types = {}
	for type in TYPES:
		types[type] = true


func is_default() -> bool:
	return world == 0 and kinds.size() == 3 and types.size() == TYPES.size()


func toggle_kind(kind: int) -> void:
	if not kinds.erase(kind):
		kinds[kind] = true


func toggle_type(type: StringName) -> void:
	if not types.erase(type):
		types[type] = true


static func world_of(fight: Dictionary) -> int:
	return mini(int(fight["act"]), eternal())


static func kind_of(fight: Dictionary) -> int:
	return clampi(int(fight["kind"]), 0, 2)


func has_eternal() -> bool:
	return fights.any(func(f: Dictionary) -> bool: return world_of(f) == eternal())


## Indices of the fights that pass the world and kind filters.
func shown() -> Array[int]:
	var result: Array[int] = []
	for i in fights.size():
		var fight: Dictionary = fights[i]
		if (world == 0 or world_of(fight) == world) and kinds.has(kind_of(fight)):
			result.append(i)
	return result


## Every hero of the run, in order of appearance: id -> {id, name, level}. Not filtered.
func roster() -> Dictionary:
	var result := {}
	for fight: Dictionary in fights:
		for unit: Dictionary in fight["units"]:
			var id := StringName(unit["id"])
			if not result.has(id):
				result[id] = {"id": id, "name": String(unit["name"]), "level": 1}
			result[id]["level"] = maxi(result[id]["level"], int(unit["level"]))
	return result


static func group_of(kind: StringName) -> StringName:
	return kind if kind != &"" and GROUPS.has(kind) else &"other"


func has_group(which: StringName) -> bool:
	for fight: Dictionary in fights:
		for source: Array in fight["sources"]:
			if group_of(StringName(source[1])) == which:
				return true
	return false


func _damage(by_type: Dictionary) -> int:
	var sum := 0
	for type: String in by_type:
		if types.has(_type_of(type)):
			sum += int(by_type[type])
	return sum


## A type of an old log that is gone counts as "other".
func _type_of(type: String) -> StringName:
	return StringName(type) if TYPES.has(StringName(type)) else &"other"


func _add_types(into: Dictionary, by_type: Dictionary) -> void:
	for type: String in by_type:
		var key := _type_of(type)
		if types.has(key):
			into[key] = int(into.get(key, 0)) + int(by_type[type])


## One row per hero that fought in a shown fight, the highest `sort` first. "best" holds the
## hero's best single fight per number.
func hero_rows(sort: StringName = &"damage") -> Array[Dictionary]:
	var names := roster()
	var rows := {}
	for i in shown():
		var fight: Dictionary = fights[i]
		var here := {} # This fight, per hero.
		for unit: Dictionary in fight["units"]:
			var id := StringName(unit["id"])
			if not rows.has(id):
				rows[id] = {"id": id, "name": names[id]["name"], "level": names[id]["level"], "by_type": {},
					"damage": 0, "taken": 0, "shield": 0, "healing": 0, "kills": 0, "seconds": 0.0,
					"fights": 0, "best": {}}
			var row: Dictionary = rows[id]
			row["taken"] += int(unit["taken"])
			row["kills"] += int(unit["kills"])
			row["seconds"] += float(fight["seconds"])
			row["fights"] += 1
			here[id] = {"damage": 0, "taken": int(unit["taken"]), "shield": 0, "healing": 0, "kills": int(unit["kills"])}
		for source: Array in fight["sources"]:
			var id := StringName(source[0])
			if not here.has(id):
				continue
			var damage := _damage(source[4])
			var row: Dictionary = rows[id]
			row["damage"] += damage
			row["healing"] += int(source[5])
			row["shield"] += int(source[6])
			here[id]["damage"] += damage
			here[id]["healing"] += int(source[5])
			here[id]["shield"] += int(source[6])
			_add_types(row["by_type"], source[4])
		for id: StringName in here:
			var now: Dictionary = here[id]
			now["per_second"] = now["damage"] / maxf(float(fight["seconds"]), 0.1)
			var best: Dictionary = rows[id]["best"]
			for key: String in now:
				best[key] = maxf(float(best.get(key, 0)), float(now[key]))
	var result: Array[Dictionary] = []
	for row: Dictionary in rows.values():
		row["per_second"] = row["damage"] / float(row["seconds"]) if row["seconds"] > 0.0 else 0.0
		result.append(row)
	_sort(result, sort)
	return result


## One row per source and hero with damage, healing or shield in the shown fights.
## Without `narrow` the hero and group filters are ignored.
func source_rows(sort: StringName = &"damage", narrow: bool = true) -> Array[Dictionary]:
	var rows := {}
	for i in shown():
		for source: Array in fights[i]["sources"]:
			var hero := StringName(source[0])
			var kind := StringName(source[1])
			if narrow and ((owner != &"" and hero != owner) or (group != &"" and group_of(kind) != group)):
				continue
			var id := StringName(source[2])
			# All basic attacks of a hero are one source.
			var key := "%s|%s|%s" % [hero, kind, "" if kind == &"attack" else String(id)]
			if not rows.has(key):
				rows[key] = {"hero": hero, "kind": kind, "id": id,
					"name": "Basic attack" if kind == &"attack" else String(source[3]),
					"by_type": {}, "damage": 0, "healing": 0, "shield": 0, "uses": 0}
			var row: Dictionary = rows[key]
			row["damage"] += _damage(source[4])
			row["healing"] += int(source[5])
			row["shield"] += int(source[6])
			row["uses"] += int(source[7])
			_add_types(row["by_type"], source[4])
	var result: Array[Dictionary] = []
	for row: Dictionary in rows.values():
		if row["damage"] > 0 or row["healing"] > 0 or row["shield"] > 0:
			row["per_use"] = row["damage"] / float(row["uses"]) if row["uses"] > 0 else 0.0
			result.append(row)
	_sort(result, sort)
	return result


## Highest first; equal rows keep a fixed order.
static func _sort(rows: Array[Dictionary], key: StringName) -> void:
	var order := {}
	for i in rows.size():
		order[rows[i]] = i
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a[String(key)] > b[String(key)] if a[String(key)] != b[String(key)] else order[a] < order[b])


## Damage per type in the shown fights, also of the types that are switched off.
func type_totals() -> Dictionary:
	var result := {}
	for i in shown():
		for source: Array in fights[i]["sources"]:
			for type: String in source[4]:
				result[StringName(type)] = int(result.get(StringName(type), 0)) + int(source[4][type])
	return result


## The damage of one fight: {"damage", "heroes": {id: n}, "types": {type: n}}.
func fight_parts(index: int) -> Dictionary:
	var result := {"damage": 0, "heroes": {}, "types": {}}
	for source: Array in fights[index]["sources"]:
		var hero := StringName(source[0])
		var damage := _damage(source[4])
		result["damage"] += damage
		if damage > 0:
			result["heroes"][hero] = int(result["heroes"].get(hero, 0)) + damage
		_add_types(result["types"], source[4])
	return result


func overview() -> Dictionary:
	var result := {"damage": 0, "biggest": 0, "mult": 0.0, "won": 0, "fights": 0, "seconds": 0.0, "cards": 0}
	for i in shown():
		var fight: Dictionary = fights[i]
		result["damage"] += fight_parts(i)["damage"]
		result["biggest"] = maxi(result["biggest"], int(fight["biggest"]))
		result["mult"] = maxf(result["mult"], float(fight["mult"]))
		result["won"] += 1 if fight["won"] else 0
		result["fights"] += 1
		result["seconds"] += float(fight["seconds"])
		result["cards"] += int(fight["cards"])
	return result


## Short numbers: 9,377 / 712K / 8.46M / 20.8M.
static func short(value: float) -> String:
	if value >= 1.0e7:
		return "%.1fM" % (value / 1.0e6)
	if value >= 999500.0:
		return "%.2fM" % (value / 1.0e6)
	if value >= 1.0e4:
		return "%dK" % roundi(value / 1000.0)
	var digits := str(roundi(value))
	if digits.length() > 3:
		digits = digits.insert(digits.length() - 3, ",")
	return digits


## Minutes and seconds: 15:55.
static func clock(seconds: float) -> String:
	var whole := roundi(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]
