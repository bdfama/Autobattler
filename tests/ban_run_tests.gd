extends RefCounted
## Boss bans, the boss swap, the Ban Breaker, Epic pay and tricks, and the encounter of each place.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var db: Node
var saver: GDScript


## Stands in for BattleSim: what prepare_sim() hands over and finish_battle() takes back.
class FakeSim extends BattleSim:
	var lost := 0

	func gold_lost() -> int:
		return lost


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")


func run() -> void:
	saver = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_ban_run.json"
	_test_rolls()
	_test_encounters()
	_test_healer()
	_test_swap()
	_test_swap_last_world()
	_test_swap_never_beaten()
	_test_breaker()
	_test_epic()
	_test_saves()
	_test_ultimate()
	saver.clear()
	saver.file_path = file


func _start(class_id: StringName = &"warrior", p_seed: int = 5) -> void:
	state.start_run(db.library.classes[class_id], p_seed)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()


## Stands in the shop after fight `place` of the world.
func _shop(place: int = 1) -> void:
	state.current_node = place - 1
	state.gold = 1000
	state.rewards_done = true


func _ids(list: Array[Dictionary]) -> Array:
	return list.map(func(ban: Dictionary) -> StringName: return ban["id"])


func _test_rolls() -> void:
	var rules: GameRules = state.rules
	var bad := {}
	for class_id: StringName in [&"warrior", &"mage"]:
		for p_seed in range(1, 21):
			_start(class_id, p_seed)
			var before: Array = []
			for world in range(1, 6):
				var ids := _ids(state.bans)
				if state.bans.size() != rules.bans_per_world[mini(world, rules.bans_per_world.size()) - 1] or (ids.size() == 2 and ids[0] == ids[1]):
					bad["count"] = [p_seed, world, ids]
				for ban: Dictionary in state.bans:
					var data: BanData = db.library.bans[ban["id"]]
					if world == 1 and not data.mild:
						bad["mild"] = [p_seed, ids]
					if class_id == &"mage" and data.needs_heroes:
						bad["heroes"] = [p_seed, ids]
					var fits: bool = state._deck_elements().has(ban["element"]) if data.needs_element else ban["element"] == 0
					if not fits and world == 1:
						bad["element"] = [p_seed, ban]
				if state._ban_set(state.bans) == before:
					bad["twice"] = [p_seed, world]
				before = state._ban_set(state.bans)
				state.start_next_act()
	t.check(bad.is_empty(), "bans: rolled by the rules: %s" % bad)
	_start()
	var first: Array = state.bans.duplicate(true)
	_start()
	t.check(state.bans == first, "bans: the same seed, the same bans")


func _test_encounters() -> void:
	var bad := {}
	for p_seed in range(1, 21):
		_start(&"warrior", p_seed)
		var tricks := {}
		for world in range(1, 3): # Eternal has several Elites a world: eternal_run_tests.gd.
			if world == 1 and state.map[0].encounter.fight > 1:
				bad["place"] = [p_seed, world]
			var trick: TrickData = state.map[1].encounter.trick
			if trick != null:
				if tricks.has(trick.id):
					bad["trick"] = [p_seed, world, trick.id]
				tricks[trick.id] = true
				if not state.used_tricks.has(trick.id):
					bad["noted"] = [p_seed, world]
			state.start_next_act()
	t.check(bad.is_empty(), "encounters: by place, a new trick every world: %s" % bad)


## The Elite Healer: always in world 2, sometimes in world 1, once per world.
func _test_healer() -> void:
	var early := 0
	var places := {}
	var bad: Array[String] = []
	for p_seed in range(1, 201):
		_start(&"warrior", p_seed)
		for world in [1, 2]:
			if world == 2:
				state.gold = 1000
				state.swap_boss() # Another boss does not take the healer away.
			var found := 0
			for node: MapNode in state.map:
				for encounter: EncounterData in [node.encounter, node.opening]:
					if HealerSpots.is_healer(encounter):
						found += 1
						if world == 2:
							places[node.floor_index] = places.get(node.floor_index, 0) + 1
			if world == 1:
				early += found
				state.start_next_act()
			elif found != 1:
				bad.append("seed %d: %d" % [p_seed, found])
	t.check(bad.is_empty(), "a healer in every world 2: %s" % [bad])
	t.check(places.get(1, 0) > 40 and places.get(2, 0) > 40, "a healer at both places of world 2: %s" % places)
	t.check(early > 5 and early < 100, "a healer in world 1 now and then: %d of 200" % early)


func _test_swap() -> void:
	_start()
	t.check(not state.can_swap_boss() and not state.swap_boss(), "swap: not before the first fight")
	_shop()
	var old: StringName = state.boss_encounter().id
	var bans: Array = state._ban_set(state.bans)
	var later: Array = state.boss_ids.duplicate()
	var final: StringName = state.final_boss_id
	t.check(state.can_swap_boss() and state.boss_swap_price() == 50 and state.swap_boss() and state.gold == 950,
		"swap: costs 50")
	var new_id: StringName = state.boss_encounter().id
	var all: Array = state.boss_ids.duplicate()
	all.append(state.final_boss_id)
	var different := {}
	for id: StringName in all:
		different[id] = true
	t.check(new_id != old and state.boss_ids[0] == new_id and different.size() == state.rules.worlds_per_run
		and (state.boss_ids.has(old) or state.final_boss_id == old) == (later.has(new_id) or final == new_id),
		"swap: a later boss trades places")
	t.check(state._ban_set(state.bans) != bans, "swap: other bans")
	t.check(state.boss_swap_price() == 75, "swap: dearer the next time")
	state.gold = 10
	old = state.boss_encounter().id
	t.check(not state.swap_boss() and state.boss_encounter().id == old and state.gold == 10, "swap: short of gold")
	state.start_next_act()
	_shop()
	t.check(state.boss_swap_price() == 50, "swap: the price starts again in the next world")
	_shop(4)
	t.check(not state.can_swap_boss(), "swap: not on the boss")


func _test_swap_last_world() -> void:
	var last: int = state.rules.worlds_per_run
	for world: int in [last, last + 1]: # The finale and the first Eternal world.
		_start()
		for i in world - 1:
			state.start_next_act()
		_shop()
		var old: StringName = state.boss_encounter().id
		var beaten: Array = state.boss_ids.duplicate()
		t.check(state.swap_boss(), "swap: in world %d" % world)
		var new_id: StringName = state.boss_encounter().id
		t.check(new_id != old and state.boss_ids == beaten, "swap: world %d keeps the beaten bosses" % world)
		if world == last:
			t.check(state.final_boss_id == new_id, "swap: the final boss is the one you meet")
		saver.checkpoint("shop")
		var final: StringName = state.final_boss_id
		t.check(saver.resume() == "shop" and state.boss_encounter().id == new_id and state.final_boss_id == final
			and state.boss_ids == beaten, "swap: world %d saved" % world)


func _test_swap_never_beaten() -> void:
	var bad := []
	var back := 0
	var last: int = state.rules.worlds_per_run
	for p_seed in range(1, 9):
		_start(&"warrior", p_seed)
		for world in range(1, last + 3):
			_shop()
			var beaten: Array = state.boss_ids.slice(0, world - 1) # Then two Eternal worlds.
			for i in 4:
				state.gold = 1000
				state.swap_boss()
				var id: StringName = state.boss_encounter().id
				if world <= last and id in beaten:
					bad.append([p_seed, world, id])
				back += int(world > last and id in state.boss_ids)
			state.start_next_act()
	t.check(bad.is_empty(), "swap: never a beaten boss: %s" % [bad])
	t.check(back > 0, "swap: any boss in Eternal")


func _test_breaker() -> void:
	_start()
	_shop()
	state.gold = 50
	t.check(not state.buy_ban_breaker() and not state.has_ban_breaker, "breaker: short of gold")
	state.gold = 100
	t.check(state.buy_ban_breaker() and state.gold == 40 and state.has_ban_breaker, "breaker: bought")
	state.gold = 100
	t.check(not state.buy_ban_breaker() and state.gold == 100, "breaker: once per world")
	state.start_next_act()
	t.check(not state.has_ban_breaker, "breaker: gone in the next world")


func _test_epic() -> void:
	_start()
	var rules: GameRules = state.rules
	var list: Array = state.choices_ahead().get(1, []).map(func(c: Dictionary) -> StringName: return c["id"])
	t.check(not list.has(&"relic"), "epic: no relic announced")
	state.current_node = 1
	state.gold = 30
	var encounter: EncounterData = state.current_encounter()
	var won: int = state.roll_battle_gold()
	t.check(won >= encounter.gold_min + rules.epic_bonus_gold, "epic: bonus gold")
	var sim := FakeSim.new(rules, 100, 100, [], encounter, 1, [] as Array[RelicData], 1)
	sim.lost = 500
	state.prepare_sim(sim)
	state.finish_battle("player", PlayerHp.to_points(state.hp))
	t.check(state.last_gold_lost == 30 and state.gold == won and not state.pending_relic_choice,
		"epic: the loss never goes below 0, no relic (%d, %d)" % [state.gold, won])
	state.current_node = 0
	state.gold = 100
	sim.lost = 12
	state.prepare_sim(sim)
	state.spend_gold(20)
	state.finish_battle("enemy", 0)
	t.check(state.last_gold_lost == 12 and state.gold == 68, "epic: a lost fight costs it too")


func _test_saves() -> void:
	_start()
	_shop()
	state.buy_ban_breaker()
	state.swap_boss()
	var bans: Array = state.bans.duplicate(true)
	var tricks: Array = state.used_tricks.duplicate()
	saver.checkpoint("shop")
	t.check(saver.resume() == "shop" and state.bans == bans and state.used_tricks == tricks and state.has_ban_breaker
		and state.boss_swaps == 1, "bans: saved")
	state.bans.clear()
	saver.checkpoint("shop")
	var text := FileAccess.get_file_as_string(saver.file_path)
	var data: Dictionary = JSON.parse_string(text)
	for key: String in ["bans", "used_tricks", "boss_swaps", "has_ban_breaker", "last_gold_lost"]:
		data["state"].erase(key)
	FileAccess.open(saver.file_path, FileAccess.WRITE).store_string(JSON.stringify(data))
	t.check(saver.resume() == "shop" and state.bans.size() == 1 and state.boss_swaps == 0, "bans: an old save rolls them")


## The meter of the ultimate goes from fight to fight, and it wakes up once per beaten boss.
func _test_ultimate() -> void:
	_start()
	state.current_node = 0
	t.check(state.ultimate_charge == 0.0 and state.ultimate() != null and state.take_awakening() == 0,
		"a run starts with an empty, sleeping ultimate")
	var sim := FakeSim.new(state.rules, 100, 100, [], state.boss_encounter(), 1, [], 0)
	sim.use_player_skills(state.player_skills, state.ultimate_charge)
	sim.ultimates.fill(sim, 60.0)
	state.prepare_sim(sim)
	state.finish_battle("player", 100)
	t.check(is_equal_approx(state.ultimate_charge, 60.0), "the meter stays after the fight")
	state.act = 2
	t.check(state.take_awakening() == 1 and state.take_awakening() == 0, "a beaten boss is told once")
	state.player_skills[1] = db.library.player_skills[&"lone_wolf_dark"]
	saver.checkpoint("map")
	state.ultimate_charge = 0.0
	state.awakening_seen = 0
	saver.resume()
	t.check(is_equal_approx(state.ultimate_charge, 60.0) and state.awakening_seen == 1, "meter and awakening are saved")
	t.check(state.player_skills[1].id == &"eclipse_form", "a replaced skill of an old save becomes the new one")
	state.act = 7
	t.check(state.awakening() == 3, "Eternal stays at the last awakening")
	state.end_run(false)
