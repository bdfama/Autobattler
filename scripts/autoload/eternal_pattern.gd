class_name EternalPattern
extends RefCounted
## The shape of Eternal: blocks of three fights (a block is one Eternal world, a shop after each).
## Which node types, squads and passive counts each fight has. `run` is always RunState.
##   block 1: mobs | mobs, Elite | 2 Elites, boss + Elite
##   later:   Elite | Elite + mobs, 2 Elites + mobs | 2 Elites + boss
## The last entry of a place is the node's `encounter`, the one before it its `opening`.


## 1 for the first Eternal world; 0 or less before Eternal.
static func block(run: Node) -> int:
	return run.act - run.rules.worlds_per_run


## The Eternal fight number of a place in the current world: eternal_score() + 1 on that node.
static func fight_number(run: Node, floor_index: int) -> int:
	return run.floor_offset + floor_index + 1 - run.rules.worlds_per_run * run.rules.map_floors


static func node_type(rules: GameRules, p_block: int, place: int) -> MapNode.Type:
	if place == rules.map_floors - 1:
		return MapNode.Type.BOSS
	if place == rules.map_floors - 2 or p_block > 1:
		return MapNode.Type.ELITE
	return MapNode.Type.FIGHT


## Passives of every Elite of this fight (0 = no Elite there).
static func elite_passives(p_block: int, place: int) -> int:
	if p_block > 1:
		return p_block
	return [0, 2, 1][clampi(place, 0, 2)]


## Passives the boss gets beside its fixed one.
static func boss_passives(p_block: int) -> int:
	return maxi(p_block, 0)


## The last round of a node. `boss`: keep this one instead of drawing a boss.
static func fill(run: Node, node: MapNode, dice: RandomNumberGenerator = null, boss: EncounterData = null) -> void:
	var floor_no: int = run.floor_offset + node.floor_index + 1
	var later := block(run) > 1
	var parts: Array[EncounterData] = []
	var with_mobs := false
	match node.type:
		MapNode.Type.FIGHT:
			parts.append(RunMap.pick_encounter(run, MapNode.Type.FIGHT, floor_no, dice))
		MapNode.Type.ELITE:
			# The first place of a later block is one Elite alone, the second two with their mobs.
			with_mobs = later and node.floor_index > 0
			parts = elites(run, floor_no, 2 if with_mobs else 1, dice)
		MapNode.Type.BOSS:
			parts.append(boss if boss != null else RunMap.pick_encounter(run, MapNode.Type.BOSS, floor_no, dice))
			parts.append_array(elites(run, floor_no, 2 if later else 1, dice))
	node.encounter = EternalSquad.compose(parts, with_mobs)


## Round 1 of a node, if its fight has two.
static func add_opening(run: Node, node: MapNode, dice: RandomNumberGenerator) -> void:
	var floor_no: int = run.floor_offset + node.floor_index + 1
	var later := block(run) > 1
	var parts: Array[EncounterData] = []
	if node.type == MapNode.Type.ELITE and not later:
		parts.append(RunMap.pick_encounter(run, MapNode.Type.FIGHT, floor_no, dice, true))
	elif node.type == MapNode.Type.ELITE and node.floor_index > 0:
		parts = elites(run, floor_no, 1, dice)
	elif node.type == MapNode.Type.BOSS and not later:
		parts = elites(run, floor_no, 2, dice)
	if not parts.is_empty():
		node.opening = EternalSquad.compose(parts, later)
	draw_passives(run, node)


## The random passives of every Elite and the boss of a node, both rounds. From the seed, per enemy, so
## the Elites keep theirs when another boss comes.
static func draw_passives(run: Node, node: MapNode) -> void:
	node.passives = {}
	for part: String in ["opening", "main"]:
		var squad: EncounterData = node.opening if part == "opening" else node.encounter
		var given := {}
		for i in (squad.enemies.size() if squad != null else 0):
			var slot: EncounterSlot = squad.enemies[i]
			var count := 0
			if slot.elite:
				count = elite_passives(block(run), node.floor_index)
			elif i == 0 and squad.kind == EncounterData.Kind.BOSS:
				count = boss_passives(block(run))
			if count > 0:
				var dice := RandomNumberGenerator.new()
				dice.seed = hash("passives:%d:%d:%d:%s:%d:%s" % [run.seed_value, run.act, node.index, part, i, slot.unit.id])
				given[i] = UnitPassives.draw(slot.unit, count, dice)
		if not given.is_empty():
			node.passives[part] = given


## `count` Elite encounters, all led by different units with different tricks.
static func elites(run: Node, floor_no: int, count: int, dice: RandomNumberGenerator) -> Array[EncounterData]:
	var picked: Array[EncounterData] = []
	for i in count:
		picked.append(RunMap.pick_encounter(run, MapNode.Type.ELITE, floor_no, dice, true, null, picked))
	return picked


## The same squad led by another boss.
static func with_boss(squad: EncounterData, boss: EncounterData) -> EncounterData:
	var parts: Array[EncounterData] = [boss]
	parts.append_array(squad.parts.filter(func(p: EncounterData) -> bool: return p.kind != EncounterData.Kind.BOSS))
	return EternalSquad.compose(parts, squad.with_mobs)


## Nodes from `from` on that still have the old shape (a data file) get the new pattern in place,
## from the seed. A boss the map showed stays.
static func convert_old(run: Node, from: int) -> void:
	for node: MapNode in run.map:
		if node.index < from or node.encounter == null:
			continue
		if not node.encounter.parts.is_empty():
			if node.passives.is_empty(): # From before Elites had passives.
				draw_passives(run, node)
			continue
		var dice := RandomNumberGenerator.new()
		dice.seed = hash("eternal:%d:%d:%d" % [run.seed_value, run.act, node.index])
		var boss: EncounterData = node.encounter if node.encounter.kind == EncounterData.Kind.BOSS else null
		node.type = node_type(run.rules, block(run), node.floor_index)
		node.opening = null
		fill(run, node, dice, boss)
		add_opening(run, node, dice)
