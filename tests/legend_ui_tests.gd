extends RefCounted
## The six Legendary cards and enemy passives on screen (LegendShow, BossRulePanel, FightThreats,
## EnemyInfo). Part of tests/run_tests.gd. UI scripts need the autoloads, so they are loaded.

var t ## The test run: check(), lib, _fresh_run().
var run: Node
var screen: Control


func _init(tests) -> void:
	t = tests


func run_all() -> void:
	print("Legendary and passive UI")
	t.root.size = Vector2i(1280, 720)
	await _test_cards()
	await _test_passives()


func _open(type: int, encounter: StringName, given: Dictionary = {}) -> void:
	run = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == type:
			run.current_node = id
			break
	var node: MapNode = run.map[run.current_node]
	node.encounter = t.lib.encounters[encounter]
	node.opening = null
	node.passives = {}
	if not given.is_empty():
		node.passives = {"main": given}
	run.board[Vector2i(3, 5)] = CardInstance.new(t.lib.cards[&"thorn_archer"])
	screen = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame


func _close() -> void:
	screen.queue_free()
	await t.process_frame


func _fight() -> void:
	screen._start_fight()
	for unit: BattleUnit in screen.sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
	screen._process(0.0)


func _add(id: StringName) -> CardInstance:
	var card := CardInstance.new(t.lib.cards[id])
	screen.deck.hand.append(card)
	screen.energy = 9
	screen._refresh_hand()
	return card


## Lets the screen run until it is the player's turn again, at most `seconds`.
func _settle(seconds: float = 20.0) -> void:
	for i in int(seconds * 20.0):
		screen._process(0.05)
		if screen.sim.planning and not screen._busy() and screen._shots.is_empty():
			return
		await t.process_frame


func _test_cards() -> void:
	await _open(MapNode.Type.FIGHT, &"goblins")
	await _fight()
	var sim: BattleSim = screen.sim
	var show: Control = screen.find_child("LegendShow", true, false)
	t.check(show != null, "legend ui: the show is there")

	# Stolen Hour right after another card.
	var other := _add(&"fireball") if t.lib.cards.has(&"fireball") else null
	if other != null:
		screen.cast(other)
		await _settle()
	var card := _add(&"stolen_hour")
	var turn := sim.turn
	t.check(screen.cast(card), "legend ui: Stolen Hour is cast")
	await t.process_frame
	show.refresh()
	t.check(not sim.planning or sim.turn > turn, "legend ui: it ends the turn by itself")
	await _settle()
	t.check(sim.turn == turn + 1 and sim.planning, "legend ui: a new turn (%d -> %d)" % [turn, sim.turn])
	t.check(not screen.deck.hand.has(card) and screen.deck.hand.size() > 0, "legend ui: a new hand")
	show.refresh()
	t.check(screen._tokens.values().all(func(k: UnitToken) -> bool: return k.modulate.r > 0.9), "legend ui: nobody stays grey")

	# Deja Vu brings last turn's card back.
	var last := _add(&"prism_night")
	t.check(screen.cast(last), "legend ui: Prism Night is cast")
	await t.process_frame
	show.refresh()
	t.check(show.prism_text() == "2 turns", "legend ui: Prism sign (%s)" % show.prism_text())
	var views: Array = screen._hand_view.cards()
	t.check(views.all(func(v: Control) -> bool: return v.instance == null or not sim.outlook(v.instance)["breaks"]),
		"legend ui: nothing breaks")
	screen.end_turn()
	await _settle()
	show.refresh()
	t.check(show.prism_text() == "1 turn", "legend ui: one turn left (%s)" % show.prism_text())
	var back := _add(&"deja_vu")
	t.check(screen.cast(back), "legend ui: Deja Vu is cast")
	await t.process_frame
	t.check(screen.deck.hand.has(last) and not screen.deck.hand.has(back), "legend ui: the card of last turn is back")
	t.check(screen._hand_view.card_of(last) != null, "legend ui: and it is shown")

	# Shared Fate takes a click on a hero.
	var link := _add(&"shared_fate")
	var picks := sim.card_picks(link)
	t.check(not picks.is_empty() and picks.all(func(u: BattleUnit) -> bool:
		return u.team == BattleSim.Team.PLAYER and not u.is_commander), "legend ui: Shared Fate picks heroes only")
	var hero: BattleUnit = picks[0]
	t.check(screen.cast(link, hero), "legend ui: Shared Fate is cast")
	await t.process_frame
	show.refresh()
	t.check(sim.legends.shared.hero(sim) == hero and show.links().size() == 2, "legend ui: a mark on the hero and David")

	# Army of the Fallen counts while hovered.
	var army := _add(&"army_of_the_fallen")
	sim.legends.army.note(sim.living(BattleSim.Team.ENEMY)[0])
	var view: Control = screen._hand_view.card_of(army)
	view.hovered.emit(true)
	show.refresh()
	t.check(show.count_text() == "1 will rise", "legend ui: the count (%s)" % show.count_text())
	view.hovered.emit(false)
	show.refresh()
	t.check(show.count_text() == "", "legend ui: gone with the hover")

	# Reckoning shows what it does.
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	foe.change_status(BattleUnit.Status.BURN, 3)
	var judge := _add(&"reckoning")
	screen._hand_view.card_of(judge).hovered.emit(true)
	screen._preview_key.clear()
	screen._look._sync_preview()
	var preview: Control = screen._tokens[foe.id].find_child("Preview", true, false)
	t.check(preview != null and preview.visible, "legend ui: Reckoning previews its damage")
	await _close()


func _test_passives() -> void:
	var given := {0: [&"fireproof", &"timeless"] as Array[StringName]}
	await _open(MapNode.Type.BOSS, &"moth_empress", given)
	var panel: Control = screen.find_child("BossRule", true, false)
	var names: Label = panel.find_child("Passives", true, false)
	t.check(names != null and names.text.contains("Fireproof") and panel.tooltip_text.contains("Timeless: "),
		"legend ui: the boss panel names the passives before the fight")
	var node: MapNode = run.map[run.current_node]
	var card: Control = load("res://scripts/ui/destination_card.gd").new().setup(node)
	t.check(card.find_child("Passives", true, false) != null, "legend ui: the map card too")
	card.free()
	node.type = MapNode.Type.ELITE
	card = load("res://scripts/ui/destination_card.gd").new().setup(node)
	t.check(card.find_child("ElitePassives", true, false) != null, "legend ui: an Elite's on its map card")
	card.free()
	node.type = MapNode.Type.BOSS
	await _fight()
	var sim: BattleSim = screen.sim
	var boss: BattleUnit = sim.living(BattleSim.Team.ENEMY)[0]
	screen._look.show_enemy(boss.id)
	var info: Control = screen.find_child("EnemyInfo", true, false)
	t.check(info != null and info.find_child("Passives", true, false) != null, "legend ui: enemy details list them")
	screen._look.close_enemy()
	var token: UnitToken = screen._tokens[boss.id]
	var before := token.get_child_count()
	var show: Control = screen.find_child("LegendShow", true, false)
	for i in 3:
		show.on_event({"type": "passive", "id": &"fireproof", "unit": boss.id}, true)
	t.check(token.get_child_count() == before + 1, "legend ui: one word a second")
	# A unit that is no boss gets a chip by the field.
	boss.is_boss = false
	var threats: GDScript = load("res://scripts/ui/fight_threats.gd")
	t.check(threats.passive_rows(sim).any(func(r: Dictionary) -> bool: return r["note"].contains("Fireproof")),
		"legend ui: an Elite's chip")
	await _close()
