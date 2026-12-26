extends RefCounted
## Eternal in the run: the six fights and their repeat, composed encounters in saves, passive counts,
## relics and items that switch off, and old Eternal saves. Part of tests/run_tests.gd.

const BOSS := EncounterData.Kind.BOSS
const ELITE := EncounterData.Kind.ELITE

var t ## The test run: check() and lib.
var state: Node
var db: Node
var saver: GDScript


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")


func run() -> void:
	print("Eternal in the run")
	saver = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_eternal_run.json"
	var data := _data_shape()
	_test_pattern()
	_test_passives()
	_test_drawn_passives()
	_test_saves()
	_test_swap_boss()
	_test_relics_off()
	_test_items_off()
	_test_old_save()
	t.check(_data_shape() == data, "eternal: the data files are unchanged")
	saver.clear()
	saver.file_path = file
	state.owns_save = false


## On the map of Eternal world `block`.
func _start(p_seed: int, block := 1) -> void:
	state.start_run(db.library.classes[&"warrior"], p_seed)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()
	for i in state.rules.worlds_per_run + block - 1:
		state.start_next_act()


func _shape(encounter: EncounterData) -> String:
	if encounter == null:
		return "-"
	return "%s %d %s %s" % [encounter.id, encounter.kind, encounter.with_mobs, encounter.enemies.map(
			func(s: EncounterSlot) -> String: return "%s:%d:%s:%s" % [s.unit.resource_path, s.level, s.cell, s.elite])]


func _map_shape() -> Array:
	return state.map.map(func(n: MapNode) -> String: return "%d | %s | %s" % [n.type, _shape(n.opening), _shape(n.encounter)])


func _data_shape() -> Array:
	return db.library.encounters.values().map(_shape)


## "2E", "BEm"...: boss, Elites, and m for mobs.
func _code(encounter: EncounterData) -> String:
	if encounter == null:
		return "-"
	var elites := encounter.enemies.filter(func(s: EncounterSlot) -> bool: return s.elite).size()
	var bosses := 1 if encounter.kind == BOSS else 0
	var mobs := encounter.enemies.size() - elites - bosses
	return "%s%s%s" % ["B" if bosses else "", "%dE" % elites if elites else "", "m" if mobs else ""]


## What is wrong with a composed fight, "" if nothing.
func _wrong(encounter: EncounterData) -> String:
	if encounter == null:
		return ""
	var leads: Array[EncounterSlot] = []
	var cells := {}
	for i in encounter.enemies.size():
		var slot := encounter.enemies[i]
		var lead := slot.elite or (i == 0 and encounter.kind == BOSS)
		if cells.has(slot.cell) or slot.cell.x < 0 or slot.cell.x > 6 or slot.cell.y < 0 or slot.cell.y > 4:
			return "cell"
		cells[slot.cell] = true
		if lead:
			for other in leads:
				if maxi(absi(other.cell.x - slot.cell.x), absi(other.cell.y - slot.cell.y)) < 2:
					return "leads too close"
			leads.append(slot)
		elif slot.level != 3:
			return "mob level"
	var elites := encounter.parts.filter(func(p: EncounterData) -> bool: return p.kind == ELITE)
	for a: EncounterData in elites:
		for b: EncounterData in elites:
			if a != b and (a.enemies[0].unit == b.enemies[0].unit or (a.trick != null and b.trick != null and a.trick.id == b.trick.id)):
				return "same Elite or trick"
	if encounter.kind == BOSS and (encounter.rule == null or encounter.trick != null or not encounter.final_boss):
		return "boss fields"
	return ""


func _test_pattern() -> void:
	var f := MapNode.Type.FIGHT
	var e := MapNode.Type.ELITE
	var b := MapNode.Type.BOSS
	var first := [[f, "-", "m"], [e, "m", "1E"], [b, "2E", "B1E"]]
	var later := [[e, "-", "1E"], [e, "1Em", "2Em"], [b, "-", "B2E"]]
	var bad := {}
	for p_seed in range(1, 21):
		_start(p_seed)
		for block in range(1, 6):
			var wanted: Array = first if block == 1 else later
			for node: MapNode in state.map:
				var got := [node.type, _code(node.opening), _code(node.encounter)]
				if got != wanted[node.index]:
					bad["shape %d/%d" % [block, node.index]] = [p_seed, got]
				for squad: EncounterData in [node.opening, node.encounter]:
					if _wrong(squad) != "":
						bad[_wrong(squad)] = [p_seed, block, node.index, _shape(squad)]
			t.check(state.boss_encounter() == state.map[2].encounter, "eternal: the boss of the world is known")
			state.start_next_act()
	t.check(bad.is_empty(), "eternal: six fights and the repeat over 5 blocks: %s" % bad)


func _test_passives() -> void:
	t.check([0, 1, 2].map(func(p: int) -> int: return EternalPattern.elite_passives(1, p)) == [0, 2, 1]
			and EternalPattern.boss_passives(1) == 1, "eternal: passives of the first block")
	for block in range(2, 6):
		var counts := [EternalPattern.elite_passives(block, 0), EternalPattern.elite_passives(block, 2), EternalPattern.boss_passives(block)]
		t.check(counts == [block, block, block], "eternal: block %d gives %d passives" % [block, block])
	_start(3, 2)
	t.check(EternalPattern.block(state) == 2 and EternalPattern.fight_number(state, 0) == 4, "eternal: fight 4 opens block 2")
	state.current_node = 1
	t.check(state.eternal_score() + 1 == 5, "eternal: the fight number is the score plus one")


## Every Elite and boss of the map has its drawn passives, nobody else; they survive a save and a boss swap.
func _test_drawn_passives() -> void:
	var bad: Array = []
	for p_seed in range(1, 13):
		_start(p_seed)
		for p_block in range(1, 6):
			for node: MapNode in state.map:
				for part: String in ["opening", "main"]:
					var squad: EncounterData = node.opening if part == "opening" else node.encounter
					var given: Dictionary = node.passives.get(part, {})
					for i in (squad.enemies.size() if squad != null else 0):
						var slot: EncounterSlot = squad.enemies[i]
						var wanted := EternalPattern.elite_passives(p_block, node.floor_index) if slot.elite \
								else (EternalPattern.boss_passives(p_block) if i == 0 and squad.kind == EncounterData.Kind.BOSS else 0)
						var ids: Array = given.get(i, [])
						var unique := {}
						for id: StringName in ids:
							unique[id] = true
							if slot.unit.passives.has(id):
								bad.append([p_seed, p_block, node.index, "fixed", id])
						if ids.size() != wanted or unique.size() != wanted:
							bad.append([p_seed, p_block, node.index, part, i, ids.size(), wanted])
			state.start_next_act()
	t.check(bad.is_empty(), "eternal: drawn passives: %s" % [bad.slice(0, 5)])
	_start(3)
	var made: Array = state.map.map(func(n: MapNode) -> Dictionary: return n.passives.duplicate(true))
	saver.checkpoint("map")
	saver.resume()
	t.check(state.map.map(func(n: MapNode) -> Dictionary: return n.passives) == made, "eternal: passives survive a save")
	for node: MapNode in state.map:
		node.passives = {}
	saver.checkpoint("map")
	saver.resume()
	t.check(state.map.map(func(n: MapNode) -> Dictionary: return n.passives) == made, "eternal: a save without passives gets them")


func _test_saves() -> void:
	for block in [1, 2]:
		_start(8, block)
		var made := _map_shape()
		saver.checkpoint("map")
		state.map.clear()
		t.check(saver.resume() == "map" and _map_shape() == made, "eternal: composed fights survive a save, block %d" % block)


func _test_swap_boss() -> void:
	_start(9, 2)
	state.current_node = 0
	state.gold = 999
	var before: EncounterData = state.map[2].encounter
	var swapped: bool = state.swap_boss()
	var after: EncounterData = state.map[2].encounter
	t.check(swapped and after.id != before.id and after.parts.slice(1) == before.parts.slice(1)
			and _wrong(after) == "" and _code(after) == "B2E", "eternal: a swapped boss keeps the Elites")


## Wins the fights of Eternal up to fight `last`; `seen` is called with the next fight after each.
func _play(last: int, seen: Callable) -> void:
	for fight in range(1, last):
		var place := (fight - 1) % 3
		state.current_node = place
		state.hp = state.max_hp
		state.finish_battle("player", PlayerHp.to_points(state.hp))
		seen.call(fight + 1)
		if place == 2:
			state.leave_shop()


func _test_relics_off() -> void:
	# Owned relics -> relics off at fights 11..20.
	var table := {
		3: [1, 1, 1, 2, 2, 2, 3, 3, 3, 3],
		10: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
		15: [2, 3, 5, 6, 8, 9, 11, 12, 14, 15],
	}
	for owned: int in table:
		_start(11)
		state.relics.clear()
		state.deck.assign(state.deck.filter(func(c: CardInstance) -> bool: return not c.data.is_gear())) # Items go off from 21.
		state.add_relic(db.library.relics[&"spare_belt"])
		for relic: RelicData in db.all_relics():
			if state.relics.size() < owned:
				state.add_relic(relic)
		var bad: Array = []
		var lost: Array = []
		_play(22, func(fight: int) -> void:
			var wanted: int = 0 if fight <= 10 else table[owned][mini(fight - 11, 9)]
			var kept: int = state.relics.size()
			if state.relics_off.size() != wanted or kept != owned - wanted or state.you.items.size() > state.you.slots:
				bad.append([fight, state.relics_off.size()])
			lost.append_array(Array(state.last_off))
			if state.random_relics(500).any(func(r: RelicData) -> bool: return state.relics_off.has(r)):
				bad.append([fight, "offered"])
			var sold: Array = state.open_shop()["relics"]
			if sold.any(func(r: RelicData) -> bool: return state.relics_off.has(r)) or sold.is_empty() != (fight >= 20):
				bad.append([fight, "shop", sold.size()]))
		t.check(bad.is_empty() and lost.size() == owned, "eternal: %d relics switch off: %s" % [owned, bad])
		t.check(not state.add_relic(state.relics_off[0]), "eternal: a relic that is off stays off")
	var off: Array = state.relics_off.duplicate()
	saver.checkpoint("map")
	state.relics_off.clear()
	saver.resume()
	t.check(state.relics_off == off, "eternal: the relics that are off are saved")


func _test_items_off() -> void:
	_start(12)
	var names: Array[StringName] = [&"flame_edge", &"frost_edge", &"iron_body", &"stone_skin", &"deadly_eye",
			&"steady_aim", &"venom_edge", &"life_leech", &"storm_coil", &"concussion"]
	state.deck.assign(state.deck.filter(func(c: CardInstance) -> bool: return not c.data.is_gear()))
	var data: CardData = db.library.cards[names[0]]
	state.acquire(db.library.cards[&"briarwyn"])
	var hero: CardInstance = state.heroes()[0]
	hero.level = 3
	for i in 10:
		var item := CardInstance.new(db.library.cards[names[i]], 1)
		state.deck.append(item)
		if i < 3:
			state.equip(item, hero)
	state.reserve.assign([data])
	t.check(hero.items.size() == 3, "eternal: the hero wears its items")
	var bad: Array = []
	_play(33, func(fight: int) -> void:
		var wanted := clampi(fight - 20, 0, 10)
		if state.items_off.size() != wanted:
			bad.append([fight, state.items_off.size()])
		for item: CardInstance in state.items_off:
			if state.deck.has(item) or hero.items.has(item) or state.can_acquire(data):
				bad.append([fight, "still there", item.data.id])
		var gear: Array = state.open_shop()["gear"]
		var sold: bool = not gear.is_empty()
		if fight >= 30 and (sold or state.can_acquire(data)):
			bad.append([fight, "for sale"]))
	t.check(bad.is_empty() and hero.items.is_empty() and state.preview_unit(hero) != null,
			"eternal: items switch off, all at fight 30: %s" % [bad])
	saver.checkpoint("map")
	state.items_off.clear()
	saver.resume()
	t.check(state.items_off.size() == 10, "eternal: the items that are off are saved")


## The map as it was before Eternal had its own pattern: one data encounter per node.
func _make_old() -> StringName:
	var types := [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]
	var ids := [&"goblins", &"shade_knight", &"worldeater"]
	for node: MapNode in state.map:
		node.type = types[node.index]
		node.encounter = db.library.encounters[ids[node.index]]
		node.opening = null if node.index == 0 else db.library.encounters[&"slimes"]
	return &"worldeater"


func _test_old_save() -> void:
	_start(13, 2)
	var boss := _make_old()
	state.current_node = 0
	saver.checkpoint("map")
	saver.resume()
	var made := _map_shape()
	t.check(state.map.size() == 3 and state.current_node == 0 and state.map[0].type == MapNode.Type.FIGHT
			and state.map[0].encounter.id == &"goblins", "eternal: an old save keeps its fought node and place")
	t.check(_code(state.map[1].opening) == "1Em" and _code(state.map[1].encounter) == "2Em"
			and _code(state.map[2].encounter) == "B2E" and state.map[2].opening == null
			and state.map[2].encounter.id == boss, "eternal: unfought nodes get the pattern, the boss stays")
	saver.resume()
	t.check(_map_shape() == made, "eternal: the same every time")
	_start(13, 2)
	_make_old()
	state.current_node = 0
	saver.checkpoint("battle")
	t.check(saver.resume() == "battle" and state.map[0].type == MapNode.Type.ELITE and _code(state.map[0].encounter) == "1E",
			"eternal: a fight still to play gets the pattern")
