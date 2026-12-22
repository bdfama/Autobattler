class_name FightSources
extends RefCounted
## What every attack, skill, spell, reaction and relic of the player's side did in one fight.
## A "source" names one of them: {"kind", "id", "name", "owner" (unit id)}; {} = not traced.
## It holds no unit references, so units can remember it (statuses, stat changes).

var _rows: Array[Dictionary] = []
var _index: Dictionary = {} ## Key -> row.


static func source(kind: StringName, id: StringName, name: String, owner: BattleUnit) -> Dictionary:
	return {"kind": kind, "id": id, "name": name, "owner": owner.id}


## The row of a source, made with zeros the first time. `unit` must be its owner.
func row(from: Dictionary, unit: BattleUnit) -> Dictionary:
	var key := "%s|%s|%s" % [from["kind"], from["id"], unit.id]
	if not _index.has(key):
		var made := {"kind": from["kind"], "id": from["id"], "name": from["name"], "unit": unit, "damage": 0,
			"healing": 0, "shield": 0, "uses": 0, "strong": 0, "weak": 0, "by_type": {}}
		_index[key] = made
		_rows.append(made)
	return _index[key]


## Copies of all rows, the most damage + healing + shield first; ties keep their order.
func rows() -> Array[Dictionary]:
	var order := range(_rows.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first := _total(_rows[a])
		var second := _total(_rows[b])
		return first > second or (first == second and a < b))
	var result: Array[Dictionary] = []
	for i: int in order:
		var copy := _rows[i].duplicate()
		copy["by_type"] = copy["by_type"].duplicate()
		result.append(copy)
	return result


static func _total(from: Dictionary) -> int:
	return from["damage"] + from["healing"] + from["shield"]
