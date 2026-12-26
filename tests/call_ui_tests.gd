extends RefCounted
## Called enemies on the battle screen (BattleRounds.on_called). Part of tests/run_tests.gd. The units are
## made here. UI scripts need the autoloads, so they are not named by class here.

var t ## The test run: check(), lib, _fresh_run().


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Call UI")
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
	var node: MapNode = run.map[run.current_node]
	node.encounter = _encounter()
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	(screen.find_child("Main", true, false) as Button).pressed.emit()
	await t.process_frame
	screen.set_process(false)

	var sim: BattleSim = screen.sim
	var caller: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	sim.cast_all(caller)
	screen._process(0.0)
	var called := sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.flags.has(CallRules.CALLED))
	t.check(called.size() == 1, "call ui: one enemy is called")
	if called.size() == 1:
		var unit: BattleUnit = called[0]
		var board: BoardView = screen.find_children("*", "BoardView", true, false)[0]
		var token := board.token_on(unit.cell)
		t.check(token != null and token.unit_id == unit.id, "call ui: it has a token on its cell")
		var log_text := "".join(screen.find_children("*", "RichTextLabel", true, false).map(
			func(l: RichTextLabel) -> String: return l.get_parsed_text()))
		t.check(log_text.contains("%s calls %s." % [caller.display_name, unit.display_name]), "call ui: the log says so")
		if token != null:
			await _aim(screen, sim, token, unit)
			token.clicked.emit()
			await t.process_frame
			t.check(screen.find_child("ThisTurn", true, false) != null, "call ui: a click shows its info")
	screen.queue_free()
	await t.process_frame


## A card for enemies, aimed at the middle of the token, goes to the called one.
func _aim(screen: Control, sim: BattleSim, token: Control, unit: BattleUnit) -> void:
	await t.create_timer(0.6).timeout # It has faded in: only then can it be pointed at.
	var aim: Node = screen.find_children("*", "SpellAim", true, false)[0]
	for card: CardInstance in screen.deck.hand:
		if not card.data.aims_at_enemies():
			continue
		aim.start(card, false)
		if not aim.active():
			continue
		var motion := InputEventMouseMotion.new()
		motion.global_position = token.get_global_transform_with_canvas() * (token.size / 2.0)
		aim.handle(motion)
		t.check(aim.focus() == unit, "call ui: a card can be aimed at it")
		aim.cancel()
		return
	t.check(false, "call ui: a card for enemies is in hand")


func _encounter() -> EncounterData:
	var bone := UnitData.new()
	bone.id = &"test_bone"
	bone.display_name = "Test Bone"
	bone.max_hp = 30
	var call := CallEffect.new()
	call.unit = bone
	var data := UnitData.new()
	data.id = &"test_caller"
	data.display_name = "Test Caller"
	data.max_hp = 200
	data.attack_range = 4
	data.ability_mana = 90
	data.ability_name = "Rise"
	data.ability_effects.assign([call])
	var slot := EncounterSlot.new()
	slot.unit = data
	slot.cell = Vector2i(3, 0)
	var encounter := EncounterData.new()
	encounter.display_name = "Test Call"
	encounter.enemies.append(slot)
	return encounter
