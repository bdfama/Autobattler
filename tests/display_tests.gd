extends RefCounted
## Display settings, the card size in the hand and the large card on hover.
## Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	var save: Node = t.root.get_node("SaveManager")
	var size: int = save.card_size
	var full: bool = save.fullscreen
	await _test_control_and_hand(save)
	await _test_large_card()
	save.set_card_size(size)
	save.set_fullscreen(full)


func _items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var card := CardInstance.new(t.lib.cards[&"fireball"], 1)
	for i in 10:
		items.append({"key": "c:%d" % i, "card": card, "element": int(card.data.element), "type": -1,
			"info": FightCards.card_face(card)})
	return items


func _test_control_and_hand(save: Node) -> void:
	save.set_card_size(0)
	var hand: Control = load("res://scripts/ui/fight_hand.gd").new()
	var control: Control = load("res://scripts/ui/display_control.gd").new()
	t.root.add_child(hand)
	t.root.add_child(control)
	hand.set_items(_items())
	t.check(hand.cards()[0].size == Vector2(120, 180), "normal cards are 120x180")
	for i in [1, 2]:
		(control.find_child("Cards_%s" % ["Normal", "Large", "Extra"][i], true, false) as Button).pressed.emit()
		var cards: Array = hand.cards()
		t.check(save.card_size == i and cards.size() == 10 and cards[0].size.x > 120 + 20 * (i - 1), "size %d applies at once" % i)
		var last: Control = cards[-1]
		t.check(cards[0].position.x >= 340.0 and last.position.x + last.size.x <= 1121.0 and last.position.y >= 590.0,
			"ten cards of size %d stay between your plate and End turn, under the recipe slot" % i)
		hand._on_hovered(true, last)
		await t.process_frame
		t.check(last.position.y + last.size.y * last.scale.y <= 720.0, "a raised card of size %d is whole" % i)
		hand._on_hovered(false, last)
	var before: bool = save.fullscreen
	(control.find_child("Fullscreen", true, false) as Button).pressed.emit()
	t.check(save.fullscreen != before, "Fullscreen toggles and is saved")
	hand.queue_free()
	control.queue_free()


func _test_large_card() -> void:
	var readout: GDScript = load("res://scripts/ui/card_readout.gd")
	var hand: Control = load("res://scripts/ui/fight_hand.gd").new()
	t.root.add_child(hand)
	hand.set_items(_items())
	var view: Control = hand.cards()[9]
	hand._on_hovered(true, view)
	await t.process_frame
	t.check(readout.shown_card() == null, "not at once")
	readout._instance.advance(0.35)
	var big: Control = readout.shown_card()
	t.check(big != null and big.mouse_filter == Control.MOUSE_FILTER_IGNORE, "after a rest the large card, click through")
	if big != null:
		t.check(Rect2(0, 0, 1280, 720).encloses(Rect2(big.position, big.size)), "on screen")
	hand.set_sunk(true)
	t.check(readout.shown_card() == null, "gone while aiming")
	hand._on_hovered(true, view)
	readout._instance.advance(0.35)
	t.check(readout.shown_card() == null, "and none while aiming")
	hand.queue_free()
	await t.process_frame
