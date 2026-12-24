extends RefCounted
## The timed charms on screen: charge times, the charging seat, going off, passing, badges.
## Part of tests/run_tests.gd. Uses its own charms, so content numbers may change.

var t ## The test run: check(), card() and lib.
var state: Node
var bar_script: GDScript ## Loaded late: it needs the autoloads.
var popup_script: GDScript


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	var had_charms_enabled: bool = t.lib.rules.charms_enabled
	t.lib.rules.charms_enabled = true
	bar_script = load("res://scripts/ui/charm_bar.gd")
	popup_script = load("res://scripts/ui/offer_popup.gd")
	var before: Array = state.charms.duplicate()
	_test_texts()
	await _test_fight()
	await _test_popups()
	_test_mult_after_jump()
	state.charms.assign(before)
	t.lib.rules.charms_enabled = had_charms_enabled


func _charm(seconds: float, fields: Dictionary = {}) -> CharmData:
	var charm := CharmData.new()
	charm.id = &"test_%d" % randi()
	charm.art = t.lib.charms.values()[0].art
	charm.charge_seconds = seconds
	for key: String in fields:
		charm.set(key, fields[key])
	return charm


func _test_texts() -> void:
	t.check(bar_script.pace_of(_charm(2.0)) == "Rush" and bar_script.pace_of(_charm(3.0)) == "Build-up"
			and bar_script.pace_of(_charm(5.0)) == "Stall", "pace words")
	var charm := _charm(5.0)
	var tip: String = bar_script.tooltip_of(charm)
	t.check(tip.contains("5s · Stall") and tip.contains(bar_script.ORDER_TEXT), "the tooltip has time, pace and order")
	state.charms.assign([charm])
	var bar: Control = bar_script.new().setup(false)
	t.check((bar.get_node("Charm_0/Time/Seconds") as Label).text == "5s", "a seat shows its charge time")
	bar.free()


## Steps the fight until `type` happens and hands the charm and mult events to the bar.
func _until_charm(sim: BattleSim, bar: Control) -> Dictionary:
	for i in 200:
		var events: Array[Dictionary] = t.step(sim)
		var found := {}
		for event in events:
			if event["type"] in ["charm", "mult"]:
				bar.on_event(event)
			if event["type"] == "charm":
				found = event
		bar.advance(0.0)
		if not found.is_empty():
			return found
	return {}


func _seat(bar: Control, index: int) -> Control:
	return bar.get_node("Charm_%d" % index)


func _test_fight() -> void:
	state.charms.assign([
		_charm(2.0, {"add": 0.4, "window": &"link", "window_seconds": 8.0, "elements": [1, 2] as Array[int],
			"guard": &"soften", "guard_amount": 0.5}),
		_charm(3.0, {"add": 1.0, "condition": &"cards", "need": 9}),
		_charm(2.0, {"special": &"repeat"}),
	])
	var sim: BattleSim = t._spell_sim()
	sim.use_charms(state.charms, {})
	var bar: Control = bar_script.new().setup(true)
	t.root.add_child(bar)
	bar.set_fight(sim.charm_rules)
	sim.start()
	sim.take_events()
	var first: Control = bar.get_node("Charm_0")
	t.check(first.get_meta(&"state") == &"charging" and bar.get_node("Charm_1").get_meta(&"state") == &"next"
			and bar.get_node("Charm_2").get_meta(&"state") == &"calm" and first.find_child("Time", true, false) == null,
			"the first seat charges, the second is next")
	for i in 5:
		t.step(sim)
	bar.advance(0.0)
	var fill: float = first.get_meta(&"fill")
	bar.advance(0.5)
	t.check(fill > 0.0 and first.get_meta(&"fill") > fill, "it fills, also between ticks")

	var event := _until_charm(sim, bar)
	var texts := bar.find_children("Float*", "HBoxContainer", true, false)
	t.check(event["index"] == 0 and texts.size() == 1 and texts[0].find_children("*", "Label", true, false)[0].text == "+0.4",
			"going off floats what it gave")
	t.check(_seat(bar, 1).get_node("Left").visible and _seat(bar, 1).get_node("Left/Text").text == "3"
			and _seat(bar, 2).get_node("Next").visible, "seconds left on the charging seat, next on the one after")
	var badge: Control = first.get_node("Badge")
	t.check(badge.visible and badge.get_meta(&"left") > 0.0 and first.get_node("Guard").visible, "window badge and guard shield")
	var second: Control = bar.get_node("Charm_1")
	t.check(second.get_meta(&"state") == &"charging" and second.get_meta(&"passes")
			and second.get_node("Art").material != null, "a seat that will pass is grey while it charges")
	event = _until_charm(sim, bar)
	t.check(event["index"] == 1 and not event["worked"] and second.self_modulate == bar_script.PASSED
			and bar.find_children("Float*", "HBoxContainer", true, false).size() == 1, "passing only shakes grey")
	event = _until_charm(sim, bar)
	t.check(event["index"] == 2 and event["repeats"] == 1, "the Mirror says what it repeats")
	t.check(bar.get_node("Rest").visible and first.get_meta(&"state") == &"calm", "the rest shows after the lap")
	var share: float = bar.get_node("Rest").get_meta(&"share")
	for i in 10:
		t.step(sim)
	bar.advance(0.0)
	t.check(bar.get_node("Rest").get_meta(&"share") < share, "and runs out")
	await t.process_frame
	bar.free()


func _test_popups() -> void:
	for charm: CharmData in t.lib.charms.values():
		var popup: Control = popup_script.new().setup(popup_script.charm_info(charm))
		t.root.add_child(popup)
		await t.process_frame
		var texts := popup.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		t.check(popup.fits() and texts.has(bar_script.time_text(charm)) and texts.has(bar_script.pace_of(charm)),
				"popup of %s fits and names its pace" % charm.id)
		popup.free()


func _test_mult_after_jump() -> void:
	var sim: BattleSim = t._spell_sim()
	var view: Control = load("res://scripts/ui/mult_view.gd").new()
	t.root.add_child(view)
	sim.mult.count_card(CardData.Element.FIRE, 1)
	view.refresh(sim.mult)
	sim.mult.multiply(2.0, t.lib.charms.keys()[0])
	sim.mult.jump(CardData.Element.EARTH)
	view.refresh(sim.mult)
	t.check(view.find_child("Element_Earth", true, false).get_meta(&"fits") and not view.find_child("Element_Fire", true, false).get_meta(&"fits")
			and view.tooltip_text.contains(t.lib.charms.values()[0].display_name + " x2.0"),
			"after a jump the order follows, and the breakdown names the x charm")
	view.on_charm({"worked": true, "element": CardData.Element.EARTH})
	t.check(view.trail.back() == [CardData.Element.EARTH, view.JUMP] and view.find_child("Jump", true, false) != null,
			"the trail marks a jump")
	sim.mult.set_guard(&"forgive", 0, &"test")
	view.refresh(sim.mult)
	t.check((view.find_child("Gain_Fire", true, false) as Label).text == "+0", "a guard shows that a wrong element is safe")
	view.free()
