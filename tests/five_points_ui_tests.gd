extends RefCounted
## The fight screen's side of the five points of 26 Dec: one target casts at once, sealed cards carry
## a padlock, curses stay in the hand, the Bite text and the fallen hero's line and chip.
## Part of tests/run_tests.gd. UI scripts need the autoloads, so they are loaded, not named.

var t ## The test run: check(), card() and the battle screen helpers.
var _screen: Control
var _sim: BattleSim
var _hero: BattleUnit


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	await _test_one_target()
	await _test_sealed_and_curses()
	await _test_fallen()
	_test_bite()


func _open() -> void:
	_screen = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("mosswarden"))})
	_screen._start_fight()
	_screen.set_process(false)
	_sim = _screen.sim
	for unit: BattleUnit in _sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
	_hero = _sim.living(BattleSim.Team.PLAYER)[0]


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


func _give(data: CardData) -> CardInstance:
	var card := CardInstance.new(data)
	_screen.hand.clear()
	_screen.hand.append(card)
	_screen._refresh_hand()
	return card


func _test_one_target() -> void:
	await _open()
	var one: CardData = null
	var ids: Array = t.lib.cards.keys()
	ids.sort()
	for key: StringName in ids:
		var probe := CardInstance.new(t.lib.cards[key])
		if probe.data.kind == CardData.Kind.SPELL and probe.data.cost <= 3 and not probe.data.is_aimed() \
				and _sim.card_picks(probe).size() == 1 and _sim.card_refusal(probe) == "":
			one = probe.data
			break
	t.check(one != null, "a card with exactly one unit to pick exists")
	if one == null:
		_close()
		return
	var card := _give(one)
	_screen._aim.start(card, true)
	t.check(_screen._aim.active() and _screen.hand.has(card), "dragging it still aims")
	_screen._aim.cancel()
	_screen._on_card_clicked(card)
	t.check(not _screen._aim.active() and not _screen.hand.has(card), "a click casts it at once on its only target")
	_close()


func _test_sealed_and_curses() -> void:
	await _open()
	var fire := _give(t.card("fireball"))
	_sim.mult.sealed_element = CardData.Element.FIRE
	_screen._refresh_hand()
	_screen._mult_view.show_sealed(_sim.mult.sealed_element)
	var view = _screen._hand_view.card_of(fire)
	t.check(view.refusal == "Fire is sealed" and view.padlocked(), "a sealed card carries a padlock and says why")
	var seal: Control = _screen._mult_view.find_child("Sealed", true, false)
	t.check(seal != null and seal.tooltip_text.contains("can't be played") and seal.tooltip_text.contains("no Mult"),
		"the seal's tooltip says both")
	_sim.mult.sealed_element = CardData.Element.NEUTRAL
	_screen._refresh_hand()
	t.check(not _screen._hand_view.card_of(fire).padlocked(), "the padlock goes with the seal")
	var curse: CardData = null
	for data: CardData in t.lib.cards.values():
		if data.kind == CardData.Kind.CURSE:
			curse = data
			break
	var held := _give(curse)
	t.check(_screen.end_turn() and _screen.hand.has(held) and _screen._hand_view.card_of(held) != null, "End turn keeps a curse in the hand")
	_close()


func _test_fallen() -> void:
	await _open()
	var foe: BattleUnit = _sim.living(BattleSim.Team.ENEMY)[0]
	_hero.hp = 0
	var events: Array[Dictionary] = [{"type": "died", "unit": _hero.id, "by": foe.display_name, "cause": "Magma Breath"}]
	_screen._play._apply_events(events)
	var words := "Killed by %s: Magma Breath" % foe.display_name
	var line: Label = _screen.find_child("Line_%s" % _hero.id, true, false)
	t.check(line != null and line.text == words, "a line over the place says what felled the hero")
	t.check(_screen._log.get_parsed_text().contains(words), "the log has the same words")
	var shows: Control = _screen.find_child("Fallen", true, false)
	var said := func() -> String: return shows.words(_hero.id)
	_screen._process(0.0)
	var tile: Control = _screen._panels.allies.tile_of(_hero.id)
	t.check(said.call() == words and tile != null and tile.fallen == words, "its tile stays and says it too")
	_sim.turn += 1
	_sim.planning = true
	shows.sync()
	t.check(said.call() != "", "it stays through the next planning")
	_sim.planning = false
	shows.sync()
	t.check(said.call() == "", "and goes when that turn is fought")
	var event := {"type": "died", "unit": "x", "by": "", "cause": "Ember"}
	t.check(shows.line_of(event) == "Killed by Ember", "without a killer it names the cause")
	_close()
	await _open()
	var shooter: BattleUnit = _sim.living(BattleSim.Team.ENEMY)[0]
	var late: Array[Dictionary] = [{"type": "attack", "unit": shooter.id, "target": _hero.id},
		{"type": "lose_hp", "target": _hero.id, "amount": 1, "hp": 0, "cause": "Burn"},
		{"type": "died", "unit": _hero.id, "by": shooter.display_name, "cause": "Magma Breath"}]
	_hero.hp = 0
	_screen._play._apply_events(late)
	t.check(not _screen._shots.is_empty() and _screen.find_child("Line_%s" % _hero.id, true, false) == null, "a death waits for the projectile")
	for i in 100:
		if _screen._shots.is_empty():
			break
		await t.process_frame
	var landed: Label = _screen.find_child("Line_%s" % _hero.id, true, false)
	t.check(landed != null and landed.text == "Killed by %s: Magma Breath" % shooter.display_name, "and still says who and what")
	_close()


func _test_bite() -> void:
	var rule_panel: GDScript = load("res://scripts/ui/boss_rule_panel.gd")
	var boss: EncounterData = null
	for encounter: EncounterData in t.lib.encounters.values():
		if encounter.rule != null and encounter.rule.id == &"devour":
			boss = encounter
	var panel: Control = rule_panel.create(boss, 2, 380.0)
	t.root.add_child(panel)
	for row: Array in [[1, false, "Bite at the end of this turn"], [2, false, "Bite at the end of next turn"],
			[3, false, "Bite in 3 turns"], [1, true, "Bite at the end of this turn:\nhe will choke"]]:
		panel.show_status({"id": &"devour", "turns_left": row[0], "would_choke": row[1]})
		var labels := panel.find_child("State", true, false).find_children("*", "Label", true, false)
		t.check(labels.any(func(l: Node) -> bool: return (l as Label).text == row[2]), "the Bite text: %s" % row[2])
	panel.free()
