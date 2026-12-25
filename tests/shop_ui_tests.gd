extends RefCounted
## The shop screen after every fight: where the reward screen leads, the lock and leaving.
## Part of tests/run_tests.gd.

const SHOP := "res://scenes/screens/shop.tscn"

var t ## The test run: check() and lib.
var state: Node
var db: Node
var bus: Node
var _went: Array[String] = []


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	db = t.root.get_node("CardDB")
	bus = t.root.get_node("EventBus")


func run() -> void:
	# main.gd is not in the tree here, so screen changes are only recorded.
	var listen := func(screen: String) -> void: _went.append(screen)
	bus.screen_requested.connect(listen)
	await _test_reward()
	await _test_lock()
	await _test_boss()
	await _test_curses()
	bus.screen_requested.disconnect(listen)
	state.end_run(false)


func _start() -> void:
	state.start_run(db.library.classes[&"warrior"], 31)
	state.pending_picks.clear()
	state.gold = 100000


func _open(path: String) -> Control:
	var screen: Control = load(path).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


func _node_of(type: MapNode.Type) -> int:
	for node: MapNode in state.map:
		if node.type == type:
			return node.index
	return -1


func _button(screen: Control, name: String) -> Button:
	return screen.find_child(name, true, false) as Button


func _test_reward() -> void:
	for case: Array in [[MapNode.Type.FIGHT, "shop"], [MapNode.Type.TREASURE, "map"]]:
		_start()
		state.current_node = _node_of(case[0])
		var screen := await _open("res://scenes/screens/reward.tscn")
		_went.clear()
		screen._finish()
		t.check(_went == [case[1]], "shop ui: reward leads to the %s (%s)" % [case[1], _went])
		await _close(screen)


func _test_lock() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.FIGHT)
	var screen := await _open(SHOP)
	_button(screen, "Lock").pressed.emit()
	await t.process_frame
	t.check(state.shop_locked and screen.find_child("LockMark", true, false) != null, "shop ui: locked and marked")
	_button(screen, "Lock").pressed.emit()
	await t.process_frame
	t.check(not state.shop_locked and screen.find_child("LockMark", true, false) == null, "shop ui: unlocked again")
	_button(screen, "Lock").pressed.emit()
	_button(screen, "Reroll").pressed.emit()
	await t.process_frame
	t.check(not state.shop_locked and _button(screen, "Lock").find_child("Word", true, false).text == "Lock",
		"shop ui: a reroll unlocks")
	_button(screen, "Lock").pressed.emit()
	var cards: Array = screen._offers["cards"].duplicate()
	var relics: Array = screen._relics.duplicate()
	screen._sold["cards0"] = true
	_button(screen, "Leave").pressed.emit()
	await _close(screen)
	screen = await _open(SHOP)
	t.check(screen._offers["cards"][0] == cards[1] and screen._offers["cards"].size() == cards.size()
		and screen._relics == relics, "shop ui: locked offers come back, the sold place fills up")
	await _close(screen)


func _test_boss() -> void:
	_start()
	state.current_node = _node_of(MapNode.Type.BOSS)
	state.pending_next_act = true
	var act: int = state.act
	var screen := await _open(SHOP)
	var leave := _button(screen, "Leave")
	t.check(leave.text == "Onward to %s" % state.rules.act_names[act], "shop ui: onward after a boss (%s)" % leave.text)
	_went.clear()
	leave.pressed.emit()
	t.check(state.act == act + 1 and not state.pending_next_act and _went == ["map"], "shop ui: leaving starts the next world")
	await _close(screen)


func _test_curses() -> void:
	_start()
	var curses: Array = db.library.afflictions.values()
	for i in 3:
		state.afflictions.append(curses[i])
	state.current_node = _node_of(MapNode.Type.BOSS)
	state.pending_next_act = true
	var screen := await _open(SHOP)
	await t.process_frame
	var last := 0.0
	var bar: Array = ["Reroll", "Lock", "Cleanse_0", "Cleanse_1", "Cleanse_2", "Leave"]
	for name: String in bar:
		var rect := _button(screen, name).get_global_rect()
		t.check(rect.position.x >= last and rect.end.x <= 1280.0 and rect.end.y <= 720.0, "shop ui: %s has room %s" % [name, rect])
		last = rect.end.x
	await _close(screen)
	state.pending_next_act = false
