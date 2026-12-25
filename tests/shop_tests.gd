extends RefCounted
## The shop after every fight: maps without shops, screen order, locking offers, gear only in shops.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var state: Node
var db: Node
var save: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")
	save = t.root.get_node("SaveManager")


func run() -> void:
	var decks: Dictionary = save.saved_decks.duplicate()
	save.saved_decks.clear()
	_test_screen_order()
	_test_lock()
	_test_lock_save()
	_test_rewards()
	_test_free()
	_test_free_gone()
	_test_free_save()
	_test_never_twice()
	_test_refresh()
	_test_refresh_empty()
	_test_reward_once()
	_test_own_gear()
	_test_packs()
	_test_pack_kinds()
	_test_legendary_pack()
	_test_service()
	save.saved_decks = decks
	state.end_run(false)


func _start(class_id: StringName = &"warrior", seed_value: int = 31) -> void:
	state.start_run(db.library.classes[class_id], seed_value)
	state.gold = 100000


func _test_screen_order() -> void:
	_start()
	var node: MapNode = state.map[state.available_nodes()[0]]
	for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
		_start()
		node = state.map[state.available_nodes()[0]]
		state.enter_node(node.index)
		node.type = type
		t.check(state.finish_battle("player", PlayerHp.to_points(state.hp)) == "rewards" and not state.rewards_done,
				"shop: after %s" % MapNode.Type.keys()[type])
	node.type = MapNode.Type.TREASURE
	t.check(state.enter_node(node.index) == "reward", "shop: treasure keeps the reward screen")
	node.type = MapNode.Type.SHOP
	t.check(state.enter_node(node.index) == "shop", "shop: an old save's shop node still opens")
	node.type = MapNode.Type.BOSS
	state.pending_next_act = true
	var act: int = state.act
	state.shop_locked = true
	state.leave_shop({"cards": [t.card("fireball")]})
	t.check(state.act == act + 1 and not state.pending_next_act and state.current_node == -1,
			"shop: leaving starts the next world")
	t.check(state.shop_kept["cards"] == [t.card("fireball")], "shop: a lock survives the new world")


## The first node of this type on the line.
func _node(type: MapNode.Type) -> MapNode:
	return state.map.filter(func(n: MapNode) -> bool: return n.type == type)[0]


## A won fight of `type`, with the run on it.
func _win(class_id: StringName, type: MapNode.Type, seed_value: int = 31) -> void:
	_start(class_id, seed_value)
	var node := _node(type)
	state.enter_node(node.index)
	state.finish_battle("player", PlayerHp.to_points(state.hp))


func _by_kind(free: Array) -> Dictionary:
	var result := {}
	for offer: Dictionary in free:
		result[offer["kind"]] = offer
	return result


func _test_free() -> void:
	var rules: GameRules = state.rules
	var order: Array[StringName] = [&"totem", &"relic", &"card", &"charm"]
	for class_id: StringName in [&"warrior", &"mage"]:
		for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
			_win(class_id, type)
			var label := "shop: %s %s free" % [class_id, MapNode.Type.keys()[type]]
			var rewards: Array[Dictionary] = state.open_rewards()
			var free := _by_kind(rewards)
			var kinds: Array = rewards.map(func(o: Dictionary) -> int: return order.find(o["kind"]))
			var sorted := kinds.duplicate()
			sorted.sort()
			t.check(kinds == sorted and free.size() == kinds.size(), "%s: order" % label)
			var elite := type == MapNode.Type.ELITE
			var boss := type == MapNode.Type.BOSS
			# A boss without noted pace is a class C chest.
			var count: int = rules.chest_card_options[0] if boss else rules.reward_options
			var picks: int = rules.chest_card_picks[0] if boss else 1
			if elite or (boss and class_id == &"warrior"): # David's boss gives the Card raise instead.
				t.check(not free.has(&"card"), "%s: no cards" % label)
			else:
				t.check(free[&"card"]["options"].size() == count and free[&"card"]["picks"] == picks, "%s: cards" % label)
			t.check(free.has(&"relic") == boss, "%s: relic" % label)
			if free.has(&"relic"):
				t.check(free[&"relic"]["picks"] == 1 and not free[&"relic"]["options"].is_empty(), "%s: one relic" % label)
			t.check(free.has(&"totem") == (boss and class_id == &"mage"), "%s: totem" % label)

	_start(&"mage")
	var node := _node(MapNode.Type.BOSS)
	state.enter_node(node.index)
	state.chest_turns = 1
	state.chest_seconds = 1.0
	state.chest_par_turns = 100
	state.finish_battle("player", PlayerHp.to_points(state.hp))
	var chest: Dictionary = state.boss_chest
	var free := _by_kind(state.open_rewards())
	var s_class := ChestRating.Grade.S
	t.check(chest["grade"] == s_class and free[&"card"]["options"].size() == rules.chest_card_options[s_class]
			and free[&"card"]["picks"] == rules.chest_card_picks[s_class]
			and free[&"relic"]["options"].size() == rules.chest_relic_options[s_class], "shop: a class S chest")

	_start()
	node = state.map[state.available_nodes()[0]]
	node.type = MapNode.Type.SHOP
	state.enter_node(node.index)
	t.check(state.open_rewards().is_empty() and not state.open_shop().has("free"), "shop: nothing free on an old shop node")


func _test_free_gone() -> void:
	_win(&"mage", MapNode.Type.BOSS)
	state.pending_next_act = false
	var picks: int = state.pending_picks.size()
	var free := _by_kind(state.open_rewards())
	var card: CardData = free[&"card"]["options"][0]
	state.acquire(card)
	t.check(free[&"card"]["options"].has(card), "shop: taking a free offer leaves the screen's options")
	_win(&"mage", MapNode.Type.BOSS)
	state.pending_next_act = false
	picks = state.pending_picks.size()
	state.open_rewards()
	state.leave_rewards()
	t.check(state.rewards_done and state.totem_offer.is_empty()
			and state.charm_offer.is_empty() and not state.pending_relic_choice and state.pending_picks.size() == picks,
			"shop: unclaimed free offers are gone, picks stay")


func _test_free_save() -> void:
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_shop_run.json"
	for class_id: StringName in [&"warrior", &"mage"]:
		_win(class_id, MapNode.Type.BOSS)
		saver.checkpoint("rewards")
		var rewards: Array[Dictionary] = state.open_rewards()
		t.check(saver.resume() == "rewards" and state.open_rewards() == rewards,
				"shop: %s the same free offers after resume" % class_id)
		for old: String in ["shop", "reward"]:
			saver.resume()
			saver.checkpoint(old)
			t.check(saver.resume() == "rewards" and state.open_rewards() == rewards,
					"shop: %s an old %s save resumes at the rewards" % [class_id, old])
		state.leave_rewards()
		saver.checkpoint("shop")
		var offers: Dictionary = state.open_shop()
		t.check(saver.resume() == "shop" and state.rewards_done and state.open_shop() == offers,
				"shop: %s the same stock after the rewards" % class_id)
	saver.clear()
	saver.file_path = file


## Every card offer of the three sections.
func _cards_of(offers: Dictionary) -> Array:
	return offers["heroes"] + offers["gear"] + offers["cards"]


## No card twice, and none that would do nothing.
func _sound(offers: Dictionary, sold: Dictionary = {}) -> bool:
	var all := _cards_of(offers)
	if not all.all(func(c: CardData) -> bool: return all.count(c) == 1):
		return false
	for key: String in ["heroes", "gear", "cards"]:
		for i in offers[key].size():
			if not sold.has("%s%d" % [key, i]) and state.level_after_acquire(offers[key][i]) > state.max_level_of(offers[key][i]):
				return false
	return true


func _max_some(share: int) -> void:
	for i in state.deck.size():
		if i % share == 0:
			state.deck[i].level = state.max_level_of(state.deck[i].data)


func _test_never_twice() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var sound := true
		var packs_sound := true
		for seed_value in range(1, 41):
			_start(class_id, seed_value)
			_max_some(2)
			var offers: Dictionary = state.open_shop()
			for i in 4:
				sound = sound and _sound(offers)
				state.reroll_shop()
				offers = state.shop_offers(_typed(_cards_of(offers)))
				sound = sound and _sound(offers)
				# A locked shop, a save that holds a card twice included.
				var kept := {"heroes": offers["heroes"], "gear": offers["gear"], "cards": offers["cards"] + offers["cards"]}
				state.shop_locked = true
				state.leave_shop(kept)
				offers = state.open_shop()
			for kind: StringName in [&"heroes", &"cards", &"gear", PackRules.LEGENDARY]:
				var cards: Array[CardData] = state.open_pack(kind)
				packs_sound = packs_sound and cards.all(func(c: CardData) -> bool:
					return cards.count(c) == 1 and state.level_after_acquire(c) <= state.max_level_of(c))
		t.check(sound, "shop: %s never a card twice or at its highest level" % class_id)
		t.check(packs_sound, "packs: %s never a card twice or at its highest level" % class_id)


func _typed(cards: Array) -> Array[CardData]:
	var list: Array[CardData] = []
	list.assign(cards)
	return list


func _test_refresh() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		var sound := true
		var quiet := true
		for seed_value in range(1, 61):
			_start(class_id, seed_value)
			var offers: Dictionary = state.open_shop()
			var none: Array = []
			quiet = quiet and not state.refresh_stock(offers, offers["relics"], {})
			# Every offer you own reaches its highest level; the first card offer is sold.
			var sold := {"cards0": true}
			var before := offers.duplicate(true)
			for card: CardData in _cards_of(offers):
				for i in 3:
					if state.level_after_acquire(card) <= state.max_level_of(card) and state.can_acquire(card):
						state.acquire(card)
			var stale := _cards_of(offers).filter(func(c: CardData) -> bool: return not state._can_grow(c))
			var changed: bool = state.refresh_stock(offers, none, sold)
			sound = sound and changed == not stale.is_empty() and offers["cards"][0] == before["cards"][0]
			for key: String in ["heroes", "gear", "cards"]:
				sound = sound and offers[key].size() == before[key].size()
			sound = sound and _sound(offers, sold)
		t.check(quiet, "shop: %s nothing changes while every offer can grow" % class_id)
		t.check(sound, "shop: %s an offer that can't grow is replaced in place" % class_id)
	# A full roster is no reason.
	_start()
	var offers: Dictionary = state.open_shop()
	var heroes: Array = offers["heroes"].duplicate()
	for card: CardData in db.reward_pool():
		if card.kind == CardData.Kind.HERO and not heroes.has(card) and state.heroes().size() < state.roster_limit():
			state.acquire(card)
	state.refresh_stock(offers, [], {})
	t.check(state.heroes().size() >= state.roster_limit() and offers["heroes"] == heroes, "shop: a full roster replaces nothing")


func _test_refresh_empty() -> void:
	_start()
	var offers: Dictionary = state.open_shop()
	var gear: Array = offers["gear"].duplicate()
	for card: CardData in db.reward_pool() + state.reserve:
		if card.is_gear() and state.can_acquire(card):
			state.acquire(card)
	var sold := {}
	t.check(state.refresh_stock(offers, [], sold) and sold.has("gear0") and sold.has("gear1") and offers["gear"] == gear,
			"shop: with nothing left to offer the place is sold")


## A copy waiting in your own deck and the upgrade of the one you have are one offer.
func _test_reward_once() -> void:
	var once := true
	for seed_value in range(1, 101):
		_start(&"warrior", seed_value)
		var spell: CardData = state.upgradable_spells()[0].data
		state.reserve.clear()
		state.reserve.append(spell)
		var cards: Array[CardData] = state.reward_cards(4)
		once = once and cards.all(func(c: CardData) -> bool: return cards.count(c) == 1)
	t.check(once, "shop: a reward never shows a card twice")


## What is left of `offers` after buying the first of every section.
func _unsold(offers: Dictionary) -> Dictionary:
	var rest := {"packs": offers["packs"].slice(1)}
	for key: String in ["heroes", "gear", "cards", "relics"]:
		rest[key] = offers[key].slice(1)
	return rest


func _full(offers: Dictionary) -> bool:
	var rules: GameRules = state.rules
	var all: Array = offers["heroes"] + offers["gear"] + offers["cards"] + offers["relics"]
	return offers["heroes"].size() == rules.shop_heroes and offers["gear"].size() == rules.shop_gear \
			and offers["cards"].size() == rules.shop_cards and offers["relics"].size() == rules.shop_relics \
			and all.all(func(o: Resource) -> bool: return all.count(o) == 1)


func _test_lock() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		_start(class_id)
		var kept := true
		var full := true
		for i in 30:
			var offers: Dictionary = state.open_shop()
			var unsold := _unsold(offers)
			state.shop_locked = true
			state.leave_shop(unsold)
			var next: Dictionary = state.open_shop()
			for key: String in ["heroes", "gear", "cards", "relics"]:
				kept = kept and unsold[key].all(func(o: Resource) -> bool: return next[key].has(o))
			kept = kept and unsold["packs"].all(func(k: StringName) -> bool: return next["packs"].has(k)) \
					and next["packs"].size() == state.rules.shop_packs and not state.shop_locked and state.shop_kept.is_empty()
			full = full and next["cards"].size() == state.rules.shop_cards and next["relics"].size() == state.rules.shop_relics \
					and (class_id == &"mage" or _full(next))
			state.leave_shop(_unsold(next))
			full = full and state.shop_kept.is_empty()
		t.check(kept, "shop: %s a lock keeps what is unsold, once" % class_id)
		t.check(full, "shop: %s sold places are filled with other offers, no lock keeps nothing" % class_id)

	_start()
	var first: Dictionary = state.open_shop()
	state.leave_shop(first)
	var changed := false
	for i in 5:
		changed = changed or state.open_shop()["cards"] != first["cards"]
	t.check(changed, "shop: without a lock the offers are new")
	state.shop_locked = true
	t.check(state.reroll_shop() and not state.shop_locked, "shop: a reroll unlocks")
	state.gold = 0
	state.shop_locked = true
	t.check(not state.reroll_shop() and state.shop_locked, "shop: a refused reroll does not")
	state.end_run(false)
	t.check(not state.shop_locked and state.shop_kept.is_empty(), "shop: the lock ends with the run")


func _test_lock_save() -> void:
	_start()
	var unsold := _unsold(state.open_shop())
	state.shop_locked = true
	state.leave_shop(unsold)
	state.shop_locked = true
	state.enter_node(state.available_nodes()[0])
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_shop_run.json"
	state.rewards_done = true
	saver.checkpoint("shop")
	var kept: Dictionary = state.shop_kept.duplicate(true)
	var offers: Dictionary = state.open_shop()
	state.shop_locked = false
	t.check(saver.resume() == "shop" and state.shop_locked and state.shop_kept == kept, "shop: the lock survives a save")
	t.check(state.open_shop() == offers, "shop: the same offers after resume")
	saver.clear()
	saver.file_path = file


func _test_rewards() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		_start(class_id)
		var node: MapNode = state.map[state.available_nodes()[0]]
		state.enter_node(node.index)
		var gear := 0
		var short := 0
		for type: MapNode.Type in [MapNode.Type.FIGHT, MapNode.Type.ELITE, MapNode.Type.BOSS]:
			node.type = type
			for i in 40:
				var cards: Array[CardData] = state.reward_cards(4)
				short += int(cards.size() != 4)
				gear += cards.filter(func(c: CardData) -> bool: return not (c.is_castable() or c.is_totem())).size()
		t.check(gear == 0 and short == 0, "shop: %s rewards hold deck cards only (%d, %d short)" % [class_id, gear, short])


func _test_own_gear() -> void:
	_start()
	state.reserve.append_array([t.card("iron_body"), t.card("swift_strikes")]) # David's own item is already in the bag.
	var own: Array = state.reserve.filter(func(c: CardData) -> bool: return c.is_gear())
	t.check(not own.is_empty() and state.rules.shop_gear == 2, "shop: items wait in the reserve")
	var sound := true
	for i in 30:
		var gear: Array = state.shop_offers()["gear"]
		sound = sound and gear.size() == 2 and own.has(gear[0]) and gear[0] != gear[1]
	t.check(sound, "shop: one of your own skills first")
	var bought: CardData = state.shop_offers()["gear"][0]
	state.acquire(bought)
	t.check(not state.reserve.has(bought), "shop: buying it takes it out of the reserve")


func _test_packs() -> void:
	for class_id: StringName in [&"warrior", &"mage"]:
		_start(class_id)
		var two := true
		for i in 30:
			var packs: Array[StringName] = state.open_shop()["packs"]
			two = two and packs.size() == 2 and packs[0] != packs[1]
		t.check(two, "shop: %s two different packs" % class_id)
	_start()
	state.shop_kept = {"pack": &"cards"} # A save from when a shop had one pack.
	var packs: Array[StringName] = state.open_shop()["packs"]
	t.check(packs.size() == 2 and packs[0] == &"cards" and packs[1] != &"cards", "shop: the locked pack of an old save stays")
	state.shop_locked = true
	state.leave_shop({"packs": [] as Array[StringName]})
	t.check(state.open_shop()["packs"].size() == 2, "shop: sold packs are filled up")


func _test_pack_kinds() -> void:
	_start()
	var mine: Array = state.build_elements()
	var fitting := 0
	for i in 200:
		if not state.shop_packs().has(&"element"):
			continue
		var element: CardData.Element = state.pack_state.element
		fitting += int(mine.has(element))
		state.gold = 1000
		var cards: Array[CardData] = state.open_pack(&"element")
		t.check(cards.size() == 3 and cards.all(func(c: CardData) -> bool: return c.is_castable() and c.element == element),
				"packs: the element pack holds one element")
		state.shop_packs([&"element"])
		t.check(state.pack_state.element == element, "packs: a kept element pack keeps its element")
	t.check(fitting > 40, "packs: the element pack leans on the build (%d)" % fitting)
	for i in 30:
		state.gold = state.rules.pack_price * 2
		t.check(state.open_pack(&"combo").all(func(c: CardData) -> bool:
			return c.is_castable() and c.combo_type != CardData.ComboType.CHAIN), "packs: combo")
		t.check(state.open_pack(&"gear").all(func(c: CardData) -> bool: return c.is_gear()) and state.gold == 0, "packs: gear")


## Moves a fresh run to the shop after fight number `fight` and returns its packs.
func _packs_at(fight: int) -> Array[StringName]:
	state.floor_offset = fight - state.floor_number()
	return state.shop_packs()


func _fits_legendary_pack(c: CardData, cards: Array[CardData]) -> bool:
	return c.rarity in [CardData.Rarity.RARE, CardData.Rarity.EPIC, CardData.Rarity.LEGENDARY] \
			and cards.count(c) == 1 and not UnlockRules.is_deed(c, db.unlock_goals) and c.fits_class(&"warrior")


func _test_legendary_pack() -> void:
	var rules: GameRules = state.rules
	var floors := {}
	var with_legend := 0
	var opened := 0
	for seed_value in range(1, 121):
		_start(&"warrior", seed_value)
		var at := PackRules.legendary_floor(state)
		floors[at] = true
		var seen := 0
		for fight in range(1, rules.legendary_pack_last + 3):
			var sold := _packs_at(fight).count(PackRules.LEGENDARY)
			seen += sold
			if sold > 0:
				t.check(fight == at, "packs: the Legendary pack comes in its own shop")
				var gold: int = state.gold
				var cards: Array[CardData] = state.open_pack(PackRules.LEGENDARY)
				var legends := cards.filter(func(c: CardData) -> bool: return c.rarity == CardData.Rarity.LEGENDARY).size()
				opened += 1
				with_legend += legends
				var fine := cards.all(_fits_legendary_pack.bind(cards))
				var epic := cards.any(func(c: CardData) -> bool: return c.rarity == CardData.Rarity.EPIC)
				t.check(state.gold == gold - rules.legendary_pack_price and cards.size() == rules.pack_options
						and legends <= 1 and fine and (legends == 1 or epic), "packs: what the Legendary pack holds")
		t.check(seen == 1, "packs: one Legendary pack per run (%d)" % seen)
	t.check(floors.size() == rules.legendary_pack_last - rules.legendary_pack_first + 1, "packs: any shop of the window")
	t.check(with_legend > opened / 6 and with_legend < opened / 2, "packs: 1 in 3 has a Legendary (%d of %d)" % [with_legend, opened])
	_start(&"warrior", 7)
	var at := PackRules.legendary_floor(state)
	state.floor_offset = at - state.floor_number()
	var packs: Array[StringName] = state.open_shop()["packs"]
	state.shop_locked = true
	state.leave_shop({"packs": packs})
	t.check(state.open_shop()["packs"].has(PackRules.LEGENDARY), "packs: a locked shop keeps the Legendary pack")
	state.leave_shop({})
	t.check(not state.open_shop()["packs"].has(PackRules.LEGENDARY), "packs: passed by, it is gone")
	_start(&"warrior", 7)
	var saver: GDScript = load("res://scripts/autoload/run_save.gd")
	var file: String = saver.file_path
	saver.file_path = "user://test_shop_run.json"
	state.floor_offset = at - state.floor_number()
	state.current_node = 0
	state.rewards_done = true
	saver.checkpoint("shop")
	var first: Array[StringName] = state.open_shop()["packs"]
	var element: CardData.Element = state.pack_state.element
	t.check(saver.resume() == "shop" and state.open_shop()["packs"] == first and state.pack_state.element == element,
			"packs: the same after a resume")
	saver.clear()
	saver.file_path = file


func _test_service() -> void:
	_start()
	state.hp = state.max_hp - 1
	var seen := {}
	for i in 60:
		seen[state.open_shop()["service"]] = true
	t.check(seen.size() == 3 and seen.has(&"remove") and seen.has(&"upgrade") and seen.has(&"heal"), "shop: the service varies")
	state.hp = state.max_hp
	for card: CardInstance in state.deck:
		card.level = state.rules.max_level
		card.wound = 0.0
	var only := true
	for i in 20:
		only = only and state.open_shop()["service"] == &"remove"
	t.check(only, "shop: only a service of use")
	state.deck.resize(1)
	t.check(state.open_shop()["service"] == &"", "shop: no service when none is of use")
