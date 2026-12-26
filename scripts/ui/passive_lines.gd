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


## {"unit": UnitData, "elite", "rows"} per enemy of round `key` ("main" or "opening") that has passives.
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
		var found := rows(ids)
		if slot.elite and breaks_here(node, key, i):
			found.append_array(off_rows())
		if not found.is_empty():
			result.append({"unit": slot.unit, "elite": slot.elite, "rows": found})
	return result


## Eternal: what the last win switched off, as a passive of the first Elite of the fight after it.
static func off_rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if RunState.is_eternal() and not RunState.last_off.is_empty():
		var things := ", ".join(RunState.last_off)
		result.append({"id": &"breaker", "name": "Breaks %s" % things, "text": "%s: switched off for good." % things})
	return result


## Whether the enemy in this slot is the first Elite of the next fight (or the one being fought).
static func breaks_here(node: MapNode, key: String, slot_index: int) -> bool:
	if node.index != (RunState.current_node if _fighting() else RunState.current_node + 1):
		return false
	var first: EncounterData = node.opening if node.opening != null and node.opening.enemies.any(_is_elite) else node.encounter
	return first == (node.opening if key == "opening" else node.encounter) \
			and first.enemies.find_custom(_is_elite) == slot_index


static func _is_elite(slot: EncounterSlot) -> bool:
	return slot != null and slot.elite


static func _fighting() -> bool:
	return RunState._fight_sim != null


## The same in the fight: `unit` is the first Elite of the whole fight.
static func off_rows_of(sim: BattleSim, unit: BattleUnit) -> Array[Dictionary]:
	var at := sim.units.find_custom(func(u: BattleUnit) -> bool: return u.is_elite)
	return off_rows() if at >= 0 and sim.units[at] == unit else ([] as Array[Dictionary])


## The passives of the boss of this node; empty without.
static func of_boss(node: MapNode) -> Array[Dictionary]:
	var found := of_round(node, "main")
	return found[0]["rows"] if not found.is_empty() else ([] as Array[Dictionary])


static func names(list: Array[Dictionary]) -> String:
	return ", ".join(PackedStringArray(list.map(func(row: Dictionary) -> String: return row["name"])))


## The first `limit` names and "+n" for the rest; all of them with a limit of 0. What a win switched off
## goes first, so it stays in sight.
static func short_names(list: Array[Dictionary], limit: int) -> String:
	if limit <= 0 or list.size() <= limit:
		return names(list)
	var order := list.filter(func(row: Dictionary) -> bool: return row["id"] == &"breaker")
	order.append_array(list.filter(func(row: Dictionary) -> bool: return row["id"] != &"breaker"))
	return "%s, +%d" % [names(order.slice(0, limit)), list.size() - limit]


## "Name: text" per passive.
static func texts(list: Array[Dictionary]) -> String:
	return "\n".join(PackedStringArray(list.map(func(row: Dictionary) -> String: return "%s: %s" % [row["name"], row["text"]])))
