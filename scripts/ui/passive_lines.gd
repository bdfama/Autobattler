class_name PassiveLines
extends RefCounted
## Enemy passives (PassiveData) as words: before a fight from UnitData and MapNode.passives, in one
## from UnitPassives.rows().


## {"name", "text"} of these ids; unknown ones are left out.
static func rows(ids: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: StringName in ids:
		var data: PassiveData = CardDB.library.passives.get(id)
		if data != null:
			result.append({"id": id, "name": data.display_name, "text": data.text()})
	return result


## {"unit": UnitData, "rows"} per enemy of round `key` ("main" or "opening") that has passives.
static func of_round(node: MapNode, key: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var encounter: EncounterData = node.encounter if key == "main" else node.opening
	if encounter == null:
		return result
	var given: Dictionary = node.passives.get(key, {})
	for i in encounter.enemies.size():
		var slot := encounter.enemies[i]
		if slot == null or slot.unit == null:
			continue
		var ids: Array = slot.unit.passives.duplicate()
		for id: StringName in given.get(i, []):
			if not ids.has(id):
				ids.append(id)
		if not ids.is_empty():
			result.append({"unit": slot.unit, "rows": rows(ids)})
	return result


## The passives of the boss of this node; empty without.
static func of_boss(node: MapNode) -> Array[Dictionary]:
	var found := of_round(node, "main")
	return found[0]["rows"] if not found.is_empty() else ([] as Array[Dictionary])


static func names(list: Array[Dictionary]) -> String:
	return ", ".join(PackedStringArray(list.map(func(row: Dictionary) -> String: return row["name"])))


## "Name: text" per passive.
static func texts(list: Array[Dictionary]) -> String:
	return "\n".join(PackedStringArray(list.map(func(row: Dictionary) -> String: return "%s: %s" % [row["name"], row["text"]])))
