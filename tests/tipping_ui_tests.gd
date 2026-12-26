extends RefCounted
## Tipping Point and the growing Moth Empress on screen (TippingPreview, BossRulePanel, IntentTag).
## Part of tests/run_tests.gd. UI scripts need the autoloads, so they are loaded, not named by class.

var t ## The test run: check(), lib, card(), _fresh_run().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Tipping Point UI")
	t.root.size = Vector2i(1280, 720)
	_test_words()
	await _test_fight()


func _test_words() -> void:
	var preview: GDScript = load("res://scripts/ui/tipping_preview.gd")
	var foe := BattleUnit.new()
	foe.team = BattleSim.Team.ENEMY
	var theirs: Dictionary = preview.note_of({"unit": foe, "kind": &"thorns", "name": "Thorns", "amount": 12, "after": 24})
	t.check(theirs["text"].begins_with("Thorns 12 ") and theirs["text"].ends_with(" 24") and theirs["color"] == preview.HURTS,
		"tipping ui: an enemy's own number is red (%s)" % theirs["text"])
	var burn: Dictionary = preview.note_of({"unit": foe, "kind": &"burn", "name": "Burn", "amount": 9, "after": 18})
	t.check(burn["color"] == preview.HELPS, "tipping ui: their Burn is green")
	var capped: Dictionary = preview.note_of({"unit": foe, "kind": &"burn", "name": "Burn", "amount": 50, "after": 50})
	t.check(capped["text"].contains("cap"), "tipping ui: Burn at the cap says so")
	var panel: GDScript = load("res://scripts/ui/boss_rule_panel.gd")
	t.check(panel.gain_line({"thorns": 1, "regen": 2, "strength": 1}) == "Next turn: +1 Thorns, +2 Regen, +1 Strength"
		and panel.gain_line({}) == "" and panel.note_of({"step": &"grow"}) == "Grows!", "tipping ui: her gains in words")
	var tag: GDScript = load("res://scripts/ui/intent_tag.gd")
	var you := BattleUnit.new()
	var rows := [{"unit": you, "damage": 0, "stopped": false, "burn": 2}]
	var burning: int = tag.burn_on({"a": {"skills": [{"targets": rows}]}}, you)
	var parts: Array = tag.of_incoming({"count": 1, "damage": 0, "stopped": 0}, you, burning)
	t.check(burning == 2 and parts.back()["icon"] == "status/fire" and parts.back()["text"] == "2", "tipping ui: her Burn on you")


func _test_fight() -> void:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	run.map[run.current_node].encounter = t.lib.encounters[&"moth_empress"]
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen._start_fight()
	screen.set_process(false)
	screen._process(0.0)
	var sim: BattleSim = screen.sim
	var boss: BattleUnit = sim.boss_rules.boss
	boss.change_status(BattleUnit.Status.THORNS, 40)
	var card := CardInstance.new(t.lib.cards[&"tipping_point"])
	screen.deck.hand.append(card)
	screen.energy = 5
	screen._refresh_hand()
	screen._process(0.0)
	var preview: Control = screen.find_child("TippingPreview", true, false)
	t.check(preview != null and preview.text() == "", "tipping ui: nothing without the card")
	var view: Control = screen._hand_view.card_of(card)
	view.hovered.emit(true)
	preview.refresh()
	t.check(preview.text().begins_with("Thorns 40 ") and preview.lit() == boss.id,
		"tipping ui: hovering lights whose number doubles (%s)" % preview.text())
	view.hovered.emit(false)
	preview.refresh()
	t.check(preview.text() == "" and preview.lit() == "", "tipping ui: gone with the hover")
	sim.commander.change_status(BattleUnit.Status.REGEN, 90)
	view.hovered.emit(true)
	preview.refresh()
	t.check(preview.lit() == sim.commander.id and preview.color() == preview.HELPS, "tipping ui: your own number is green")
	view.hovered.emit(false)
	var gain: Label = screen.find_child("Gain", true, false)
	t.check(gain.visible and gain.text.begins_with("Next turn: +"), "tipping ui: her state line says what she gains")
	screen.queue_free()
	await t.process_frame
