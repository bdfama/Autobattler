class_name RunMap
extends RefCounted
## The road of a run: worlds, the map line, bosses, bans, encounters and old maps of saves.
## `run` is always RunState, which forwards its public functions here. No state of its own.


## Starts the next act: new map, full heal. After the last world the run goes Eternal.
static func start_next_act(run: Node) -> void:
	run.floor_offset += run.act_floors()
	run.act += 1
	run.pending_next_act = false
	run.current_node = -1
	run.hp = run.max_hp
	run.unlock_gear()
	run._update_you_slots()
	run._fill_companions()
	run.boss_swaps = 0
	run.has_ban_breaker = false
	run.tutorial.next_world(run)
	generate_map(run)
	roll_bans(run)
	run.changed.emit()


## A world is one line of rules.map_floors places: fights, then the elite, then the boss.
static func generate_map(run: Node) -> void:
	run.map.clear()
	run.visited.clear()
	for f in run.rules.map_floors:
		var node := MapNode.new()
		node.index = f
		node.floor_index = f
		node.x = (f + 0.5) / run.rules.map_floors
		if f == run.rules.map_floors - 1:
			node.type = MapNode.Type.BOSS
		elif f == run.rules.map_floors - 2:
			node.type = MapNode.Type.ELITE
		if run.is_eternal():
			node.type = EternalPattern.node_type(run.rules, EternalPattern.block(run), f)
		if f < run.rules.map_floors - 1:
			node.next.append(f + 1)
		run.map.append(node)
	for node in run.map:
		if run.is_eternal():
			EternalPattern.fill(run, node)
		else:
			node.encounter = pick_encounter(run, node.type, run.floor_offset + node.floor_index + 1)
	place_boss(run)
	for node in run.map:
		add_opening(run, node, run.rng)
		RunPassives.draw(run, node)


## Round 1 of a node's fight: none at place 1; normal enemies (hunters too) before the Epic and
## before the boss of world 1; an Epic with another trick before later bosses. Eternal: EternalPattern.
static func add_opening(run: Node, node: MapNode, dice: RandomNumberGenerator) -> void:
	if run.is_eternal():
		EternalPattern.add_opening(run, node, dice)
		return
	var floor_no: int = run.floor_offset + node.floor_index + 1
	if node.type == MapNode.Type.ELITE or (node.type == MapNode.Type.BOSS and run.act == 1):
		node.opening = pick_encounter(run, MapNode.Type.FIGHT, floor_no, dice, true)
	elif node.type == MapNode.Type.BOSS:
		var taken: TrickData = null
		for other in run.map:
			if other.type == MapNode.Type.ELITE and other.encounter != null:
				taken = other.encounter.trick
		node.opening = pick_encounter(run, MapNode.Type.ELITE, floor_no, dice, true, taken)


## Openings for the unfought nodes of a save from before they existed, from the seed (not `rng`).
## `fighting`: the fight of the current node is still to be played. Unfought Eternal nodes of the
## old shape get the pattern.
static func ensure_openings(run: Node, fighting: bool) -> void:
	if run.pending_next_act:
		return
	var from: int = run.current_node if fighting else run.current_node + 1
	if run.is_eternal():
		EternalPattern.convert_old(run, from)
	for node in run.map:
		if node.index >= from and node.opening == null:
			var dice := RandomNumberGenerator.new()
			dice.seed = hash("openings:%d:%d:%d" % [run.seed_value, run.act, node.index])
			add_opening(run, node, dice)
	for node in run.map: # Saves from before passives.
		RunPassives.ensure(run, node)


## The last floor of a world before Eternal holds the run's boss of that world.
static func place_boss(run: Node) -> void:
	if run.is_eternal() or (run.act < run.rules.worlds_per_run and run.act > run.boss_ids.size()):
		return
	var encounter := CardDB.final_boss_encounter(run.final_boss_id if run.act == run.rules.worlds_per_run else run.boss_ids[run.act - 1])
	if encounter == null:
		return
	for node in run.map:
		if node.type == MapNode.Type.BOSS and node.floor_index == run.act_floors() - 1 and node.encounter != encounter:
			node.encounter = encounter
			RunPassives.draw(run, node)


## Gives this run another final boss (balance runs, old saves). False for an unknown id.
static func set_final_boss(run: Node, id: StringName) -> bool:
	if CardDB.final_boss_encounter(id) == null:
		return false
	run.final_boss_id = id
	draw_bosses(run)
	place_boss(run)
	return true


## Picks bosses if the run lacks one that exists.
static func ensure_final_boss(run: Node) -> void:
	if not set_final_boss(run, run.final_boss_id):
		set_final_boss(run, SaveManager.next_boss())


## The bosses of the worlds before the last: all different, and never the final boss. Drawn
## from the run's seed, apart from `rng`. Those a run already has stay, a longer run fills up.
static func draw_bosses(run: Node) -> void:
	var wanted: int = run.rules.worlds_per_run - 1
	var pool := CardDB.final_bosses().filter(func(id: StringName) -> bool: return id != run.final_boss_id)
	var kept: Array[StringName] = []
	for i in run.boss_ids.size():
		var id: StringName = run.boss_ids[i]
		# A beaten world keeps its boss, also when a swap in the last world made it the final one.
		var beaten: bool = i < run.act - 1 and CardDB.final_boss_encounter(id) != null
		if (id in pool or beaten) and kept.size() < wanted:
			kept.append(id)
			pool.erase(id)
	run.boss_ids.assign(kept)
	var dice := RandomNumberGenerator.new()
	dice.seed = run.seed_value
	while run.boss_ids.size() < wanted and not pool.is_empty():
		run.boss_ids.append(pool.pop_at(dice.randi_range(0, pool.size() - 1)))


## The boss at the end of this world, known from its start; in Eternal the next one ahead.
## Null without content.
static func boss_encounter(run: Node) -> EncounterData:
	for node in run.map:
		if node.type == MapNode.Type.BOSS and node.floor_index >= run.floor_number() - 1 \
				and not (node.index == run.current_node and run.pending_next_act):
			return node.encounter
	return null


## A normal or elite fight does not come back in a run while an unused fitting one is left. A normal
## fight fits its place in the world (EncounterData.fight), comes from the latest world there is one
## for, and differs in main element from the other one when possible. An Epic brings a trick not met
## yet while there is one. No Elite shares its lead unit or trick with one in `beside`. An `opening` (round 1) skips the gentle and element limits of a normal
## fight and, when possible, brings another trick than `other_trick`. `dice` null = run.rng.
static func pick_encounter(run: Node, type: MapNode.Type, floor_no: int, dice: RandomNumberGenerator = null,
		opening: bool = false, other_trick: TrickData = null, beside: Array[EncounterData] = []) -> EncounterData:
	if dice == null:
		dice = run.rng
	var kind := EncounterData.Kind.NORMAL
	if type == MapNode.Type.ELITE:
		kind = EncounterData.Kind.ELITE
	elif type == MapNode.Type.BOSS:
		kind = EncounterData.Kind.BOSS
	var world: int = run.rules.content_world(run.act, floor_no - run.floor_offset)
	var options := CardDB.encounters_for(kind, floor_no, world)
	if options.is_empty():
		options = CardDB.encounters_for(EncounterData.Kind.NORMAL, floor_no, world)
	if kind == EncounterData.Kind.BOSS:
		return options[dice.randi_range(0, options.size() - 1)]
	if kind == EncounterData.Kind.NORMAL:
		# World 1 keeps to the gentle fights; later both kinds (with hunters) can come.
		if run.act == 1 and not opening:
			narrow(options, func(e: EncounterData) -> bool: return e.fight <= 1)
	elif kind == EncounterData.Kind.ELITE:
		if not beside.is_empty():
			narrow(options, leads_unlike.bind(beside))
		HealerSpots.narrow(run, options, 0 if opening else 1, dice)
		if other_trick != null:
			narrow(options, func(e: EncounterData) -> bool: return e.trick != null and e.trick.id != other_trick.id)
		narrow(options, func(e: EncounterData) -> bool: return e.trick == null or not run.used_tricks.has(e.trick.id))
	narrow(options, func(e: EncounterData) -> bool: return not run.used_encounters.has(e.id))
	if kind == EncounterData.Kind.NORMAL:
		var latest := 1
		for e: EncounterData in options:
			latest = maxi(latest, e.min_act)
		narrow(options, func(e: EncounterData) -> bool: return e.min_act == latest)
		var taken: Array = []
		for node in run.map:
			if node.type == MapNode.Type.FIGHT and node.encounter != null and not opening:
				taken.append(node.encounter.main_element())
		narrow(options, func(e: EncounterData) -> bool: return not taken.has(e.main_element()))
	var picked := options[dice.randi_range(0, options.size() - 1)]
	run.used_encounters.append(picked.id)
	if picked.trick != null and not run.used_tricks.has(picked.trick.id):
		run.used_tricks.append(picked.trick.id)
	return picked


## An Elite whose lead unit and trick none of `others` has.
static func leads_unlike(elite: EncounterData, others: Array[EncounterData]) -> bool:
	for other in others:
		if elite.enemies[0].unit == other.enemies[0].unit \
				or (elite.trick != null and other.trick != null and elite.trick.id == other.trick.id):
			return false
	return true


## Keeps the options that pass, unless none does.
static func narrow(options: Array[EncounterData], passes: Callable) -> void:
	var left := options.filter(passes)
	if not left.is_empty():
		options.assign(left)


## Bans for a save from before they existed.
static func ensure_bans(run: Node) -> void:
	if run.bans.is_empty():
		roll_bans(run)


## The bans of this world, from the seed (not `rng`): all different, and never the set that was there
## before (the last world, or the boss swapped away).
static func roll_bans(run: Node) -> void:
	var before := ban_set(run.bans)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("bans:%d:%d:%d" % [run.seed_value, run.act, run.boss_swaps])
	var rolled: Array[Dictionary] = []
	for attempt in 20:
		rolled = draw_bans(run, dice)
		if ban_set(rolled) != before:
			break
	run.bans.assign(rolled)


static func draw_bans(run: Node, dice: RandomNumberGenerator) -> Array[Dictionary]:
	var elements := deck_elements(run)
	var ids: Array = CardDB.library.bans.keys()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	var pool := ids.filter(func(id: StringName) -> bool:
		var ban: BanData = CardDB.library.bans[id]
		return (ban.mild or run.act > 1) and (run.places_heroes() or not ban.needs_heroes) \
				and (not ban.needs_element or not elements.is_empty()))
	var drawn: Array[Dictionary] = []
	var count: int = 0 if run.rules.bans_per_world.is_empty() else run.rules.bans_per_world[mini(run.act, run.rules.bans_per_world.size()) - 1]
	while drawn.size() < count and not pool.is_empty():
		var id: StringName = pool.pop_at(dice.randi_range(0, pool.size() - 1))
		var element := 0
		if (CardDB.library.bans[id] as BanData).needs_element:
			element = elements[dice.randi_range(0, elements.size() - 1)]
		drawn.append({"id": id, "element": element})
	return drawn


## The elements your combat cards and heroes really have; a merged hero has none of its own.
static func deck_elements(run: Node) -> Array[int]:
	var elements: Array[int] = []
	for card in run.deck:
		var element: int = card.defense_element() if run._is_hero(card.data) else int(card.data.element)
		if (card.data.is_castable() or run._is_hero(card.data)) and element != CardData.Element.NEUTRAL \
				and not elements.has(element):
			elements.append(element)
	elements.sort()
	return elements


static func ban_set(list: Array[Dictionary]) -> Array:
	var keys := list.map(func(ban: Dictionary) -> String: return "%s:%d" % [ban["id"], ban["element"]])
	keys.sort()
	return keys


## The boss of this world is still to be fought, and you are between fights.
static func boss_ahead(run: Node) -> bool:
	return run.active and run.current_node >= 0 and run.current_node < run.map.size() and not run.pending_next_act \
			and run.map[run.current_node].type != MapNode.Type.BOSS and boss_encounter(run) != null


static func can_swap_boss(run: Node) -> bool:
	return boss_ahead(run) and CardDB.final_bosses().size() > 1 and not run.tutorial.fixes(run)


static func boss_swap_price(run: Node) -> int:
	return run.rules.boss_swap_price + run.rules.boss_swap_price_step * run.boss_swaps


## Another boss and other bans for this world, never a boss you beat in this run (Eternal: any). The
## boss of a later world trades places with it.
static func swap_boss(run: Node) -> bool:
	if not can_swap_boss(run):
		return false
	var old := boss_encounter(run).id
	var others := CardDB.final_bosses().filter(func(id: StringName) -> bool: return id != old)
	var fresh := others.filter(func(id: StringName) -> bool: return run.is_eternal() or id not in run.boss_ids.slice(0, run.act - 1))
	others = others if fresh.is_empty() else fresh
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("swap:%d:%d:%d" % [run.seed_value, run.act, run.boss_swaps])
	var new_id: StringName = others[dice.randi_range(0, others.size() - 1)]
	if not run.spend_gold(boss_swap_price(run)):
		return false
	run.boss_swaps += 1
	if run.act == run.rules.worlds_per_run:
		run.final_boss_id = new_id
	elif not run.is_eternal() and run.act <= run.boss_ids.size():
		var later: int = run.boss_ids.find(new_id, run.act)
		if later >= 0:
			run.boss_ids[later] = old
		elif new_id == run.final_boss_id:
			run.final_boss_id = old
		run.boss_ids[run.act - 1] = new_id
	for node in run.map:
		if node.type == MapNode.Type.BOSS:
			var boss := CardDB.final_boss_encounter(new_id)
			node.encounter = EternalPattern.with_boss(node.encounter, boss) if run.is_eternal() else boss
			if run.is_eternal():
				EternalPattern.draw_passives(run, node)
			else:
				RunPassives.draw(run, node)
	roll_bans(run)
	run.changed.emit()
	return true


## Once per world, for its boss fight. False when short of gold, already bought or no boss is ahead.
static func buy_ban_breaker(run: Node) -> bool:
	if run.has_ban_breaker or not boss_ahead(run) or not run.spend_gold(run.rules.ban_breaker_price):
		return false
	run.has_ban_breaker = true
	run.changed.emit()
	return true


static func first_encounter(run: Node) -> EncounterData:
	if run.current_node < 0:
		return null
	var opening: EncounterData = run.map[run.current_node].opening
	return opening if opening != null else run.current_encounter()


## Call on the sim of the current fight (built with first_encounter()) before start(): the second
## round, the enemies' passives, the bans (boss fights), the Ban Breaker and your purse. finish_battle() takes what that
## fight cost.
static func prepare_sim(run: Node, sim: BattleSim) -> void:
	run._fight_sim = sim
	var last: EncounterData = run.current_encounter()
	if run.map[run.current_node].opening != null:
		sim.use_next_round(last, run.player_class.marks_in(last.kind))
	RunPassives.hand_to(run, sim)
	if run.map[run.current_node].type == MapNode.Type.BOSS:
		sim.use_bans(run.bans.duplicate(true), run.rules.ban_breaker_turns if run.has_ban_breaker else 0)
	sim.use_purse(run.gold)
	sim.surges.active = run.places_heroes()
	sim.wisp_cards.pool.assign(CardDB.library.active_cards().filter(func(c: CardData) -> bool:
		return c.is_castable() and c.in_reward_pool and c.fits_class(run.player_class.id)))
	sim.wisp_cards.has_doubles = has_double_spells(run.deck)
	var kind: int = run.first_encounter().kind
	sim.use_marks(run.player_class.marks_in(kind), run.rules.mark_boss_share if kind == EncounterData.Kind.BOSS else 1.0)


## Whether a spell is in the deck twice (Saint HaloWisp); the class's own cards don't count.
static func has_double_spells(deck: Array) -> bool:
	var seen := {}
	for card: CardInstance in deck:
		if card.data.is_castable() and not card.own_card:
			if seen.has(card.data.id):
				return true
			seen[card.data.id] = true
	return false


static func available_nodes(run: Node) -> Array[int]:
	var result: Array[int] = []
	if run.current_node < 0:
		for node in run.map:
			if node.floor_index == 0:
				result.append(node.index)
	else:
		result.assign(run.map[run.current_node].next)
	return result


## The choices the map still holds, so it can announce them: node index -> Array of
## {"id": StringName} for every node still reachable (from `from` if that is one of
## available_nodes()); nodes without choices are left out. Ids, in this order: &"slot" or &"spells",
## &"totem", &"relic", &"reward" (also "count": picks).
## Changes nothing, no rng.
static func choices_ahead(run: Node, from: int = -1) -> Dictionary:
	var result := {}
	if run.is_eternal(): # A win there gives only gold.
		return result
	var start := available_nodes(run)
	if start.has(from):
		start = [from]
	var open := {} ## Node index -> true: can still be reached.
	for index in start:
		open[index] = true
	for node in run.map: # In floor order.
		if not open.has(node.index):
			continue
		var elite: bool = node.type == MapNode.Type.ELITE
		var boss: bool = node.type == MapNode.Type.BOSS
		var list: Array[Dictionary] = []
		var add := func(id: StringName) -> void: list.append({"id": id})
		if boss:
			if slot_ahead(run):
				add.call(&"slot")
			if spells_ahead(run):
				add.call(&"spells")
			if not run.places_heroes() and run.bosses_beaten < run.TOTEM_BOSSES \
					and run._offer_pool().any(func(c: CardData) -> bool: return c.is_totem()):
				add.call(&"totem")
		if boss:
			add.call(&"relic")
		# After a boss, classes that place heroes get no card.
		if node.is_battle() and not elite and not (boss and run.places_heroes()):
			add.call(&"reward")
			list.back()["count"] = 1
		if not list.is_empty():
			result[node.index] = list
		for next in node.next:
			open[next] = true
	return result


## The boss of this world will give a slot.
static func slot_ahead(run: Node) -> bool:
	return run.places_heroes() and not run.pending_next_act \
			and run.rules.slots_after(run.worlds_beaten() + 1) > run.board_limit()


## The boss of this world will give a spell and room for another merged one.
static func spells_ahead(run: Node) -> bool:
	return run.player_class != null and run.player_class.merges_spells and not run.pending_next_act \
			and not run.is_eternal()


## Fights to the next slot (or spell and merge room), this world's boss included; 0 = nothing comes.
static func places_to_hero_pick(run: Node) -> int:
	if not (slot_ahead(run) or spells_ahead(run)):
		return 0
	var done: int = run.map[run.current_node].floor_index + 1 if run.current_node >= 0 else 0
	return maxi(run.act_floors() - done, 0)


## A saved map from older rules (branches, shops, more floors) is left: the world starts again on
## a new line, the next one if its boss was beaten already. Everything else stays. True if so.
static func settle_route(run: Node) -> bool:
	if is_line(run):
		return false
	if run.pending_next_act:
		run.floor_offset = run.act * run.rules.map_floors - run.act_floors() # start_next_act() adds the old map's floors.
		start_next_act(run)
	else:
		run.floor_offset = (run.act - 1) * run.rules.map_floors
		run.current_node = -1
		generate_map(run)
	return true


static func is_line(run: Node) -> bool:
	if run.map.size() != run.rules.map_floors:
		return false
	for i in run.map.size():
		var type := MapNode.Type.BOSS if i == run.map.size() - 1 \
				else (MapNode.Type.ELITE if i == run.map.size() - 2 else MapNode.Type.FIGHT)
		var next: Array[int] = []
		if i < run.map.size() - 1:
			next.append(i + 1)
		# An Eternal map of an old save keeps the types of the nodes already fought.
		var fits: bool = run.map[i].type == type \
				or (run.is_eternal() and run.map[i].type == EternalPattern.node_type(run.rules, EternalPattern.block(run), i))
		if run.map[i].floor_index != i or not fits or run.map[i].next != next:
			return false
	return true


## Moves to a map node. Returns the screen to open.
static func enter_node(run: Node, index: int) -> String:
	run.current_node = index
	run.visited.append(index)
	run.last_curse_text = ""
	run.shop_rerolls = 0
	run.retrained = false
	run._fight_sim = null
	if run.tracks_bosses() and run.is_final_boss():
		SaveManager.meet_boss(run.final_boss_id)
	run.changed.emit()
	match run.map[index].type:
		MapNode.Type.SHOP:
			return "shop"
		MapNode.Type.REST, MapNode.Type.WELL: # Only on maps of old saves, which settle_route() replaces.
			return "map"
		MapNode.Type.TREASURE:
			run.pending_relic_choice = true
			return "reward"
	return "battle"


## A save of a run with another number of worlds. A run that was won keeps its Eternal
## number and score. One with more worlds than a run has now keeps the boss it shows for the last
## world, and is won and goes on as Eternal if it is past that world. True if it is won by this. An
## unfinished shorter run goes on into the added world: its final boss is now that of its old last world.
static func settle_worlds(run: Node) -> bool:
	var worlds: int = run.rules.worlds_per_run
	var gone: int = run.boss_ids.size() + 1 - worlds # Worlds the run of that save had more (fewer: below 0).
	# A save without bosses of earlier worlds does not tell how long its run was.
	var grown: bool = gone < 0 and not run.boss_ids.is_empty()
	if run.boss_ids.size() >= worlds:
		if run.act == worlds:
			run.final_boss_id = run.boss_ids[worlds - 1]
		run.boss_ids.resize(worlds - 1)
	if run.cleared_all_acts:
		if gone > 0 or grown:
			run.act -= gone
			run.floor_offset -= gone * run.rules.map_floors
		# Won in a shorter game: Eternal starts after the worlds of now.
		if run.act < worlds or (run.act == worlds and not run.pending_next_act):
			run.act = worlds + 1
			run.pending_next_act = false
			run.current_node = -1
			run.map.clear() # settle_route() makes the new one.
		return false
	if grown:
		run.boss_ids.append(run.final_boss_id)
		var others := CardDB.final_bosses().filter(func(id: StringName) -> bool: return not id in run.boss_ids)
		run.final_boss_id = others[posmod(hash("worlds:%d" % run.seed_value), others.size())]
	if not (run.is_eternal() or (run.act == worlds and run.pending_next_act)):
		return false
	RunRewards.clear_all_acts(run)
	return true
