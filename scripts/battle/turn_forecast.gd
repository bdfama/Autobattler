class_name TurnForecast
extends RefCounted
## What each of your units can lose in the turn that is being planned, for the player to see: the turn is run
## for real on the sim without crits, misses of enemies or new cards, and then everything is put back
## (SimSnapshot). Call it when the plan changes, not every frame.

## Rolls of the dry run come from here, so it never tells what the real dice will do.
const DICE := 1


## Unit id (heroes, totems and "player") -> {"total": int, "falls": bool, "sources": [{"unit" (enemy id or ""),
## "name", "kind" (&"attack", &"skill", &"status", &"world_end"), "hits", "damage" (all hits together)}]}.
## Damage is HP past Block, Shield and DEFENSE, in sim points; stopped hits don't count. {} unless planning.
static func of(sim: BattleSim) -> Dictionary:
	var result := {}
	if sim == null or sim.finished or not sim.planning:
		return result
	for unit in sim.everyone():
		result[unit.id] = {"total": 0, "falls": false, "sources": [] as Array[Dictionary]}
	var names := {}
	for unit in sim.units:
		if unit.team == BattleSim.Team.ENEMY:
			names[unit.id] = unit.display_name
	var snapshot := SimSnapshot.take(sim)
	sim.forecasting = true
	sim.rng.seed = DICE + sim.turn
	var events := _run(sim)
	snapshot.restore() # First, so nothing below can leave the fight in the dry run.
	sim.forecasting = false
	for event in events:
		match event["type"]:
			"damage":
				var kind := &"attack" if event.get("basic", false) else &"skill"
				_add(result, names, event["target"], event["source"], event.get("cause", ""), kind, event["amount"])
			"lose_hp":
				var cause: String = event.get("cause", "")
				var kind := &"status"
				if cause == WisphaloRules.CAUSE:
					kind = &"world_end"
				elif cause == "Bomb":
					kind = &"skill"
				_add(result, names, event["target"], event.get("source", ""), cause, kind, event["amount"])
			"died":
				if result.has(event["unit"]):
					result[event["unit"]]["falls"] = true
	return result


## The events of this turn, up to its end.
static func _run(sim: BattleSim) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	sim.take_events()
	if not sim.end_turn():
		return events
	while not sim.finished and not sim.planning:
		for event in sim.step():
			events.append(event)
			if event["type"] == "turn_end":
				return events
	return events


static func _add(result: Dictionary, names: Dictionary, target: String, source: String, name: String, kind: StringName,
		amount: int) -> void:
	if not result.has(target) or amount <= 0:
		return
	var enemy := source if names.has(source) else ""
	var row: Dictionary = result[target]
	row["total"] += amount
	for entry: Dictionary in row["sources"]:
		if entry["unit"] == enemy and entry["name"] == name and entry["kind"] == kind:
			entry["hits"] += 1
			entry["damage"] += amount
			return
	row["sources"].append({"unit": enemy, "name": name, "kind": kind, "hits": 1, "damage": amount})
