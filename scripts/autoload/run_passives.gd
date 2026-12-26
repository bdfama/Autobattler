class_name RunPassives
extends RefCounted
## Random passives of bosses and Elites, kept on their MapNode (MapNode.passives). Only the lead gets
## them, not its company. Eternal nodes are left alone: they are filled through set_for().
## `run` is always RunState.


## Draws a node again, for the enemies it holds now.
static func draw(run: Node, node: MapNode) -> void:
	if run.is_eternal():
		return
	node.passives = {}
	ensure(run, node)


## Draws the parts of a node that have none yet (new maps, old saves).
static func ensure(run: Node, node: MapNode) -> void:
	if run.is_eternal():
		return
	_part(run, node, "main", node.encounter)
	_part(run, node, "opening", node.opening)


## Gives the enemy in `slot_index` of round `key` ("main" or "opening") these passives.
static func set_for(node: MapNode, key: String, slot_index: int, ids: Array) -> void:
	var list: Array[StringName] = []
	list.assign(ids)
	var slots: Dictionary = node.passives.get_or_add(key, {})
	slots[slot_index] = list


## Passes the current node's passives to the sim of its fight, before start().
static func hand_to(run: Node, sim: BattleSim) -> void:
	var node: MapNode = run.map[run.current_node]
	if node.opening == null:
		sim.use_passives(node.passives.get("main", {}))
		return
	sim.use_passives(node.passives.get("opening", {}))
	sim.use_passives(node.passives.get("main", {}), 2)


## How many the lead of this encounter gets.
static func count(run: Node, encounter: EncounterData) -> int:
	if encounter.kind == EncounterData.Kind.BOSS:
		return 2 if run.act >= run.rules.worlds_per_run else 1
	return 1 if encounter.kind == EncounterData.Kind.ELITE else 0


## The slot of the boss or Elite itself (BattleSim.leader); -1 without enemies.
static func lead_slot(encounter: EncounterData) -> int:
	for i in encounter.enemies.size():
		if encounter.enemies[i] != null and encounter.enemies[i].unit != null:
			return i
	return -1


static func _part(run: Node, node: MapNode, key: String, encounter: EncounterData) -> void:
	if node.passives.has(key) or encounter == null or count(run, encounter) == 0:
		return
	var slot := lead_slot(encounter)
	if slot < 0:
		return
	if run.tutorial.fixes(run):
		var fixed: StringName = TutorialPlan.PASSIVES[node.floor_index].get(key, &"")
		if fixed != &"":
			set_for(node, key, slot, [fixed])
		return
	var unit: UnitData = encounter.enemies[slot].unit
	# Its own dice, so the rest of what the seed gives stays the same.
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("passives:%d:%d:%d:%s:%s" % [run.seed_value, run.act, node.index, key, unit.id])
	set_for(node, key, slot, UnitPassives.draw(unit, count(run, encounter), dice))
