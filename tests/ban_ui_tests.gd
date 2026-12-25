extends RefCounted
## Bans, tricks and hunters on the map, and the boss corner of the shop.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	await t.process_frame
	await _test_map_panels()
	await _test_full_cards()
	await _test_shop_corner()
	state.active = false


## A run in `act`, after `at` + 1 fights of that world.
func _start(act: int = 1, at: int = -1) -> void:
	state.start_run(t.lib.classes[&"warrior"], 9)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()
	if act > 1:
		state.act = act
		state.floor_offset = 4 * (act - 1)
		state._generate_map()
		state._roll_bans()
	for i in at + 1:
		state.current_node = i
		state.visited.append(i)


func _open(scene: String) -> Control:
	var screen: Control = load("res://scenes/screens/%s.tscn" % scene).instantiate()
	t.root.add_child(screen)
	for i in 3:
		await t.process_frame
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


func _fits(card: Control, what: String) -> void:
	var column: Control = card.get_node("Column")
	var room: float = (card as DestinationCard).room()
	t.check(column.get_combined_minimum_size().y <= room,
			"%s fits (%s in %s)" % [what, column.get_combined_minimum_size().y, room])


func _test_map_panels() -> void:
	_start()
	var screen := await _open("map")
	var boss := screen.get_node("Card_3")
	t.check(state.bans.size() == 1 and boss.find_child("Ban_0", true, false) != null, "the boss card shows the ban")
	var title := (boss.find_child("Ban_0", true, false).find_child("Title", true, false) as Label).text
	t.check(title == ThreatPanel.ban_data(state.bans[0]).title(state.bans[0]["element"]), "with its title: %s" % title)
	t.check(boss.find_child("Breaker", true, false) == null, "no breaker line without one")
	var epic := screen.get_node("Card_2")
	t.check(epic.find_child("Trick", true, false) != null, "the Epic card shows its trick")
	t.check(epic.find_child("Choice_relic", true, false) == null, "no relic on the Epic")
	var encounter: EncounterData = state.map[2].encounter
	var least: int = encounter.gold_min + state.perk_bonus(&"gold_per_win") + state.rules.epic_bonus_gold
	t.check((epic as DestinationCard).gold_text().begins_with("%d-" % least), "Epic gold with its bonus")
	for i in 4:
		_fits(screen.get_node("Card_%d" % i), "card %d" % i)
	await _close(screen)
	state.skip_bonus = {"id": &"boss_swap"}
	t.check(DestinationCard.skip_words() == "a free boss swap", "the skip text of a boss swap")
	var goblins: EncounterData = state.map[0].encounter.duplicate(true)
	var hunter: UnitData = goblins.enemies[0].unit.duplicate()
	hunter.hunt = UnitData.Hunt.BACKLINE
	goblins.enemies[0].unit = hunter
	state.map[0].encounter = goblins
	screen = await _open("map")
	var line := screen.get_node("Card_0").find_child("Hunter_%s" % hunter.id, true, false) as Label
	t.check(line != null and line.text == "%s: jumps to your back row." % hunter.display_name, "a fight card names its hunters")
	await _close(screen)


## World 4: two bans, the Ban Breaker and every boss's rule must fit.
func _test_full_cards() -> void:
	var ids: Array = t.lib.bans.keys()
	for boss_id: StringName in t.root.get_node("CardDB").final_bosses():
		_start(4, 1)
		state.has_ban_breaker = true
		state.map[3].encounter = t.root.get_node("CardDB").final_boss_encounter(boss_id)
		# The longest bans there are.
		ids.sort_custom(func(a: StringName, b: StringName) -> bool:
			return t.lib.bans[a].describe(1).length() > t.lib.bans[b].describe(1).length())
		state.bans.assign([{"id": ids[0], "element": 1}, {"id": ids[1], "element": 1}])
		var screen := await _open("map")
		var boss := screen.get_node("Card_3")
		_fits(boss, "boss card of %s with two bans" % boss_id)
		for i in 2:
			var ban := boss.find_child("Ban_%d" % i, true, false) as Control
			t.check(ban != null and (ban.find_child("Text", true, false) as Control).is_visible_in_tree(), "ban %d is readable" % i)
		t.check((boss.find_child("Breaker", true, false) as Label).text == "Ban Breaker: off for 2 turns", "the breaker line")
		for i in 3:
			_fits(screen.get_node("Card_%d" % i), "card %d of world 4" % i)
		await _close(screen)


func _test_shop_corner() -> void:
	_start(1, 0)
	state.gold = 500
	var screen := await _open("shop")
	var corner := screen.find_child("BossCorner", true, false) as Control
	t.check(corner != null, "the shop has a boss corner")
	t.check(corner.get_global_rect().end.x <= 1280 and corner.get_global_rect().end.y <= 136, "above the shelves: %s" % corner.get_global_rect())
	var old: StringName = state.boss_encounter().id
	var price: int = state.boss_swap_price()
	(screen.find_child("SwapBoss", true, false) as Button).pressed.emit()
	await t.process_frame
	t.check(state.boss_encounter().id != old and state.gold == 500 - price, "swap changes the boss and pays")
	t.check((screen.find_child("BossName", true, false) as Label).text == state.boss_encounter().display_name, "the corner shows the new one")
	var said := (screen.find_child("Ban_0", true, false).find_child("Title", true, false) as Label).text
	t.check(said == ThreatPanel.ban_data(state.bans[0]).title(state.bans[0]["element"]), "and its bans")
	state.free_boss_swaps = 1
	screen._build()
	var swap := screen.find_child("SwapBoss", true, false) as Button
	t.check((swap.find_child("Value", true, false) as Label).text == "Free", "a free swap says so")
	var before: int = state.gold
	(screen.find_child("BanBreaker", true, false) as Button).pressed.emit()
	await t.process_frame
	var breaker := screen.find_child("BanBreaker", true, false) as Button
	t.check(state.has_ban_breaker and state.gold == before - state.rules.ban_breaker_price, "the breaker is bought")
	t.check(breaker.disabled and (breaker.find_child("Value", true, false) as Label).text == "Ready", "and says Ready")
	state.gold = 0
	state.free_boss_swaps = 0
	state.has_ban_breaker = false
	screen._build()
	t.check((screen.find_child("SwapBoss", true, false) as Button).disabled
			and (screen.find_child("BanBreaker", true, false) as Button).disabled, "greyed without gold")
	await _close(screen)
	_start(1, 3)
	state.pending_next_act = true
	screen = await _open("shop")
	t.check(screen.find_child("BossCorner", true, false) == null, "no corner after the boss")
	await _close(screen)
