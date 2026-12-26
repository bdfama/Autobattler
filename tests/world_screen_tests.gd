extends RefCounted
## The world screen (fight cards, run bar), the Heal service and the Mage's merge room.
## Part of tests/run_tests.gd.

var t ## The test run: check() and lib.
var state: Node
var bus: Node
var _went: Array[String] = []


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	bus = t.root.get_node("EventBus")


func run() -> void:
	await t.process_frame
	var heard := func(screen: String) -> void: _went.append(screen)
	bus.screen_requested.connect(heard)
	await _test_cards()
	await _test_run_bar()
	await _test_eternal_elites()
	await _test_switched_off()
	await _test_heal()
	await _test_merge_room()
	bus.screen_requested.disconnect(heard)
	state.active = false


func _start(class_id: StringName = &"warrior", at: int = -1) -> void:
	state.start_run(t.lib.classes[class_id], 9)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()
	for i in at + 1:
		state.current_node = i
		state.visited.append(i)
	_went.clear()


func _open(scene: String = "map") -> Control:
	var screen: Control = load("res://scenes/screens/%s.tscn" % scene).instantiate()
	t.root.add_child(screen)
	await t.process_frame
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await t.process_frame


func _text(node: Node, child: String) -> String:
	return (node.find_child(child, true, false) as Label).text


func _press(node: Node, child: String) -> void:
	(node.find_child(child, true, false) as Button).pressed.emit()


func _test_cards() -> void:
	_start(&"warrior", 0)
	var screen := await _open()
	var roles: Array = []
	var states: Array = []
	for i in 3:
		var card: DestinationCard = screen.get_node("Card_%d" % i)
		roles.append(_text(card, "Role"))
		states.append(card.state)
		t.check(card.position.x >= 0 and card.position.x + card.size.x <= 1280 and card.position.y + card.size.y <= 576,
				"card %d on screen" % i)
		var column: Control = card.get_node("Column")
		t.check(column.get_combined_minimum_size().y <= card.room(), "card %d: the text fits (%s)" % [i, column.get_combined_minimum_size()])
	t.check(roles == ["Fight", "Epic", "Boss"], "roles: %s" % [roles])
	t.check(states == [&"won", &"next", &"later"], "states: %s" % [states])
	t.check(_text(screen.get_node("Card_0"), "State") == "Won", "a won fight says so")
	t.check(screen.find_children("Fight", "Button", true, false).size() == 1, "one Fight button")
	t.check(screen.get_node("Card_2").find_child("BossRule", true, false) != null, "the boss card has the rule")
	t.check(screen.get_node("Card_2").find_child("Extras", true, false) != null, "room for one more line")
	t.check(screen.find_child("Minimap", true, false) == null, "no minimap")
	(screen.get_node("Card_2") as Button).pressed.emit()
	t.check(_went.is_empty(), "a later card can't be fought")
	(screen.get_node("Card_1") as Button).pressed.emit()
	t.check(_went == ["battle"] and state.current_node == 1, "a click on the next card fights")
	await _close(screen)


func _test_run_bar() -> void:
	_start()
	var screen := await _open()
	var bar: Control = screen.get_node("WorldBar")
	t.check(bar.get_child_count() == 2, "two worlds")
	t.check(bar.get_node("World_1/Dots").get_meta("states") == [&"now", &"ahead", &"ahead"], "world 1 dots")
	t.check(bar.get_node("World_1").has_node("Boss") and bar.get_node("World_2").has_node("Unknown"), "only this boss is known")
	t.check(_text(bar.get_node("World_1"), "Gives") == "Room for 3 heroes", "what the first boss gives")
	await _close(screen)
	_start()
	state.act = 2
	state._generate_map()
	screen = await _open()
	bar = screen.get_node("WorldBar")
	t.check(bar.get_node("World_1/Dots").get_meta("states") == [&"done", &"done", &"done"], "a past world is done")
	t.check(range(1, 3).all(func(w: int) -> bool: return bar.get_node("World_%d" % w).has_node("Boss")), "beaten bosses show")
	t.check(_text(bar.get_node("World_2"), "Gives") == "A chest", "the finale gives no slot")
	await _close(screen)
	state.act = 3
	state._generate_map()
	screen = await _open()
	t.check(screen.get_node("WorldBar").get_child_count() == 1, "Eternal shows this world only")
	await _close(screen)
	var card: CardData = t.lib.cards.values()[0]
	state.new_unlocks.assign([card.id])
	state.chest_par_turns = 10
	screen = await _open()
	var countdown: Control = screen.get_node("HeroCountdown")
	var said := countdown.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.check(countdown.visible and "Shop after the boss" in said, "Eternal says when the shop comes: %s" % [said])
	t.check(screen.find_child("ChestHint", true, false) == null and screen.find_child("ChestSoFar", true, false) == null
			and screen.find_child("Choice_*", true, false) == null, "Eternal promises no reward")
	t.check(not WorldInfo.tooltip(state.map[2]).contains("chest"), "no chest in the boss tooltip")
	var line := screen.find_child("Unlocks", true, false) as Label
	t.check(line != null and card.display_name in line.text and state.new_unlocks.is_empty(), "Eternal names unlocks on the map")
	await t.process_frame
	t.check(line != null and line.get_global_rect().end.y <= 100.0, "the unlock line stays above the cards: %s" % [line.get_global_rect()])
	await _close(screen)


## A map of an Eternal block, `done` fights of it won.
func _eternal(block: int, done: int) -> void:
	_start()
	state.act = state.rules.worlds_per_run + block
	state.floor_offset = (state.act - 1) * state.rules.map_floors
	state._generate_map()
	for i in done:
		state.current_node = i
		state.visited.append(i)


func _test_eternal_elites() -> void:
	for block: int in [1, 2]:
		_eternal(block, block)
		var screen := await _open()
		for _i in 2:
			await t.process_frame
		for i in 3:
			var card: DestinationCard = screen.get_node("Card_%d" % i)
			var column: Control = card.get_node("Column")
			t.check(column.get_combined_minimum_size().y <= card.room(), "Eternal %d card %d: the text fits (%s)" % [block, i, column.get_combined_minimum_size()])
			var node: MapNode = state.map[i]
			var lines := card.find_child("Enemies", true, false) as Label
			if WorldInfo.elite_count(node.encounter) > 0:
				t.check(lines.visible and "Elite" in lines.text, "Eternal %d card %d names its Elites: %s" % [block, i, lines.text])
			if node.opening != null:
				t.check("Round 1: " in lines.text and "Round 2: " in lines.text, "Eternal %d card %d: both rounds" % [block, i])
		var two: EncounterData = state.map[2].encounter if block > 1 else state.map[2].opening
		t.check(WorldInfo.enemies_text(two).contains("2 Elites: "), "two Elites are named as Elites: %s" % WorldInfo.enemies_text(two))
		t.check((screen.find_child("EternalFight", true, false) as Label).text == "Eternal fight %d" % (3 * block - 3 + block + 1), "the Eternal fight number")
		await _close(screen)


func _test_switched_off() -> void:
	_eternal(1, 0)
	var screen := await _open()
	t.check(screen.find_child("EternalOff", true, false) == null, "nothing to warn about early")
	await _close(screen)
	_eternal(3, 2)
	screen = await _open()
	t.check(_text(screen.get_node("EternalOff"), "Text") == "From fight 11 relics switch off", "a warning before relics go")
	await _close(screen)
	_eternal(4, 1)
	var relics: Array = t.lib.relics.values()
	state.relics.assign([relics[0]])
	state.relics_off.assign([relics[1]])
	state.last_off = PackedStringArray([relics[1].display_name])
	screen = await _open()
	await t.process_frame
	t.check(_text(screen.get_node("EternalOff"), "Text") == "Switched off for good: %s" % relics[1].display_name, "the map says what went off")
	var off := screen.find_child("Relic_%s" % relics[1].id, true, false) as Button
	t.check(off != null and off.tooltip_text.contains("Switched off for good") and off.modulate != Color.WHITE, "the relic bar greys it")
	t.check((screen.find_child("Relic_%s" % relics[0].id, true, false) as Button).modulate == Color.WHITE, "a working relic is not greyed")
	await _close(screen)
	state.relics_off.clear()
	state.last_off = PackedStringArray()


func _test_heal() -> void:
	_start(&"warrior", 0)
	state.gold = 500
	state.hp = state.max_hp
	var screen := await _heal_shop()
	var heal := screen.find_child("Heal", true, false) as Button
	t.check(heal.disabled and heal.tooltip_text.contains("Nobody is hurt"), "heal is off when nobody is hurt")
	await _close(screen)
	state.hp = 10
	screen = await _heal_shop()
	_press(screen, "Heal")
	t.check(state.hp > 10 and state.gold == 500 - state.rules.heal_price, "heal costs gold and heals")
	t.check(_text(screen.find_child("Hp", true, false), "Value") == "%d/%d" % [state.hp, state.max_hp], "the header follows")
	await _close(screen)
	state.hp = 10
	state.gold = 0
	screen = await _heal_shop()
	heal = screen.find_child("Heal", true, false) as Button
	t.check(heal.disabled and heal.tooltip_text.contains("Not enough gold"), "heal is off without gold")
	await _close(screen)


## A shop whose one service is Heal.
func _heal_shop() -> Control:
	var screen := await _open("shop")
	screen._service = &"heal"
	screen._build()
	await t.process_frame
	return screen


func _test_merge_room() -> void:
	_start(&"mage")
	var host := Control.new()
	t.root.add_child(host)
	var picker: Control = load("res://scripts/ui/spell_merge_picker.gd").open(host)
	t.check(_text(picker, "Room") == "Merged spells 0/%d" % state.spell_merge_limit(), "merge room: %s" % _text(picker, "Room"))
	picker.free()
	var limit: int = state.rules.start_spell_merges
	var most: int = state.rules.max_spell_merges
	state.rules.start_spell_merges = 0
	state.rules.max_spell_merges = 0
	picker = load("res://scripts/ui/spell_merge_picker.gd").open(host)
	t.check(picker.find_child("Room", true, false) != null and picker._hint.text == state.NO_SPELL_ROOM, "full: says why")
	picker.free()
	var team := TeamScreen.open(host, TeamScreen.Tab.DECK)
	await t.process_frame
	t.check(_text(team, "MergeRoom").ends_with(state.NO_SPELL_ROOM), "the deck tab says why too")
	state.rules.start_spell_merges = limit
	state.rules.max_spell_merges = most
	host.free()
