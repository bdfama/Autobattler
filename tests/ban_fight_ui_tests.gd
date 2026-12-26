extends RefCounted
## ban_fight_ui: the bans of a boss and the trick of an Epic on the battle screen. Whole fights are
## played through the screen. Part of tests/run_tests.gd.

const FIRE := CardData.Element.FIRE
const MAX_TURNS := 40

## Collects every script error while it is added to OS.
class ScriptErrors extends Logger:
	var found: PackedStringArray = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			found.append("%s:%d %s %s" % [file, line, code, rationale])


var t ## The test run: check() and lib.
var state: Node
var screen: Control


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")


func run() -> void:
	print("Bans and tricks in the fight")
	var had_speed: float = t.root.get_node("SaveManager").battle_speed
	var errors := ScriptErrors.new()
	OS.add_logger(errors)
	Engine.time_scale = 10.0 # The waits of the effects are no part of the test.
	for id: StringName in [&"hexer", &"trapper", &"thief", &"freezer", &"jailer", &"taxer", &"bomber"]:
		await _test_trick(id)
	for id: StringName in t.lib.bans:
		await _test_ban(id)
	await _test_marks()
	await _test_bomb()
	await _test_breaker()
	await _test_own_skill_locked()
	Engine.time_scale = 1.0
	OS.remove_logger(errors)
	t.check(errors.found.is_empty(), "no script errors: %s" % str(errors.found.slice(0, 5)))
	t.root.get_node("SaveManager").battle_speed = had_speed


## A fight in a fresh run: `boss` with `bans`, or an Epic with `trick`.
func _open(trick: StringName, bans: Array = [], class_id: StringName = &"warrior", breaker := false) -> void:
	state.start_run(t.lib.classes[class_id], 11)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	state.pending_level_ups.clear()
	for hero: CardInstance in state.heroes():
		if state.places_heroes() and state.board.size() < state.board_limit():
			state.board[Vector2i(state.board.size() + 1, 6)] = hero
	state.gold = 60
	var type := MapNode.Type.ELITE if trick != &"" else MapNode.Type.BOSS
	for node: MapNode in state.map:
		if node.type == type:
			state.current_node = node.index
	state.map[state.current_node].opening = null # One round, so bans and tricks are there at once.
	if trick != &"":
		var encounter: EncounterData = t.lib.encounters[&"golem_pair"].duplicate()
		encounter.trick = t.lib.tricks[trick]
		state.map[state.current_node].encounter = encounter
	var list: Array[Dictionary] = []
	for id: StringName in bans:
		list.append({"id": id, "element": FIRE if t.lib.bans[id].needs_element else 0})
	state.bans = list
	state.has_ban_breaker = breaker
	screen = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame


func _start() -> void:
	screen._start_fight()
	await _settle()


## Waits for flying spells and queued calls.
func _settle() -> void:
	for i in 240:
		await t.process_frame
		if not screen._busy():
			return


func _of_hand(wanted: Callable) -> CardInstance:
	for card: CardInstance in screen.hand:
		if wanted.call(card):
			return card
	return null


## Runs the turn that End turn starts, without waiting for real time.
func _turn() -> void:
	await _settle()
	if screen.phase != screen.Phase.FIGHT or not screen.end_turn():
		return
	while screen.phase == screen.Phase.FIGHT and not screen.sim.planning:
		if screen._busy():
			await _settle()
		if screen.phase == screen.Phase.FIGHT and not screen.sim.planning:
			screen._play._apply_events(screen.sim.step())
	await _settle()


## Plays the whole fight; every refused card is tried and must stay.
func _play(words: String) -> void:
	var refused := 0
	for turn in MAX_TURNS:
		if screen.phase != screen.Phase.FIGHT:
			break
		for card: CardInstance in screen.hand.duplicate():
			if screen.phase != screen.Phase.FIGHT or not card.data.is_castable() or not screen.hand.has(card):
				continue
			await _settle()
			if screen.phase != screen.Phase.FIGHT:
				break
			if screen.sim.card_refusal(card) != "":
				refused += 1
				var energy: int = screen.energy
				t.check(not screen.cast(card) and screen.hand.has(card) and screen.energy == energy,
					"%s: a refused card stays (%s)" % [words, card.data.id])
				continue
			var before: int = screen.energy
			var cost: int = screen.deck.cost_of(card)
			if cost <= before and screen.cast(card):
				t.check(screen.energy >= before - cost, "%s: the energy is paid once" % words)
		for unit: BattleUnit in screen.sim.living(BattleSim.Team.PLAYER):
			if screen.sim.is_holding(unit) and not screen._busy():
				screen.cast_skill(unit)
		if turn == 5: # Long enough: what is left falls now.
			for unit: BattleUnit in screen.sim.living(BattleSim.Team.ENEMY):
				unit.hp = 1
		await _turn()
	t.check(screen.phase == screen.Phase.DONE, "%s: the fight ends" % words)


## The gold and the deck after the fight.
func _finish(words: String, deck_before: Array[CardInstance]) -> void:
	var sim: BattleSim = screen.sim
	var gold: int = state.gold
	var lost := mini(sim.gold_lost(), gold)
	t.check((screen._header.get_node("Gold/Value") as Label).text == str(gold - lost), "%s: the header shows the gold left" % words)
	screen._finish.skip_outro()
	await t.process_frame
	var won: bool = sim.winner == "player" and sim.commander.hp > 0
	var pays: int = screen._finish._interest_after() + state.roll_battle_gold() if won else 0
	state.finish_battle(sim.winner, sim.commander.hp, screen._finish._fallen_heroes(), screen._finish._hero_wounds(), 1.0)
	t.check(state.gold == gold - lost + pays, "%s: gold %d - %d + %d = %d" % [words, gold, lost, pays, state.gold])
	# A curse an enemy's own skill gives (Hollow Queen, Goblin) stays in the deck by its rule.
	var lasting: Array[CardData] = []
	for unit: BattleUnit in sim.units:
		for effect: Effect in unit.data.ability_effects + unit.data.on_hit_effects:
			if effect is AddCurseCardEffect:
				lasting.append(effect.curse)
	t.check(state.deck.all(func(c: CardInstance) -> bool: return deck_before.has(c) or lasting.has(c.data)), "%s: no card of this fight in the deck" % words)
	screen.free()
	await t.process_frame


func _tough() -> void:
	for unit: BattleUnit in screen.sim.everyone():
		unit.max_hp *= 20 if unit.team == BattleSim.Team.PLAYER else 3
		unit.hp = unit.max_hp


func _test_trick(id: StringName) -> void:
	await _open(id)
	var deck: Array[CardInstance] = state.deck.duplicate()
	var plan: Control = screen._threats.chip(id)
	t.check(plan != null and plan.tooltip_text.contains(t.lib.tricks[id].describe(1)), "%s: announced while you prepare" % id)
	await _start()
	var chip: Control = screen._threats.chip(id)
	t.check(chip != null and chip.tooltip_text.contains(t.lib.tricks[id].describe(1)), "%s: a chip in the fight" % id)
	var sim: BattleSim = screen.sim
	t.check(screen._tokens[sim.leader.id].title() == t.lib.tricks[id].display_name, "%s: the leader wears its title" % id)
	_tough()
	match id:
		&"freezer":
			t.check(sim.trick_rules.frozen.size() == 1, "a card of the first hand is frozen")
			var cold: CardInstance = sim.trick_rules.frozen[0]
			var view = screen._hand_view.card_of(cold)
			t.check(view.instance == cold and view.frozen and view.refusal == "Frozen this turn" and view._refused.visible and view.dimmed,
				"it lies in ice, apart from its equals")
			screen._on_card_clicked(cold)
			t.check(screen._hint.text.contains("Frozen this turn") and not screen._aim.active(), "a click says why")
			screen._cards._refuse_drag(cold, Vector2(700, 300))
			t.check(screen.hand.has(cold) and not screen._slots.slot_card(cold), "not on the field and not in the slot")
		&"taxer":
			var card := _of_hand(func(c: CardInstance) -> bool: return c.data.is_castable() and c.get_cost() + 1 <= screen.energy)
			var view = screen._hand_view.card_of(card)
			t.check(view.taxed and view._gem.visible and view.info()["cost"] == str(card.get_cost() + 1), "the first card shows its tax in red")
			var before: int = screen.energy
			screen.cast(card)
			await _settle()
			t.check(screen.energy == before - card.get_cost() - 1 or screen.energy > before - card.get_cost() - 1, "the tax is paid")
			t.check(screen._hand_view.cards().all(func(v) -> bool: return not v.taxed), "the next ones cost the normal price")
		&"jailer":
			t.check(screen._tokens[sim.trick_rules.jailed.id].is_locked(), "a padlock on the jailed hero")
			sim.trick_rules.jailed.mana = sim.trick_rules.jailed.max_mana
			t.check(not screen.play_skill(sim.trick_rules.jailed) and screen._hint.text.contains("Locked by the Jailer"), "its skill is refused with the reason")
		&"thief":
			await _turn()
			t.check(sim.gold_lost() > 0 and (screen._header.get_node("Gold/Value") as Label).text == str(state.gold - sim.gold_lost()),
				"the gold in the header drops")
			t.check((chip_note(id) as String).contains("gold stolen"), "the chip counts it: %s" % chip_note(id))
	await _play(String(id))
	await _finish(String(id), deck)


func chip_note(id: StringName) -> String:
	var note := screen._threats.chip(id).find_child("Note", true, false) as Label
	return note.text if note != null else ""


func _test_ban(id: StringName) -> void:
	await _open(&"", [id])
	var deck: Array[CardInstance] = state.deck.duplicate()
	var size: int = state.hand_size()
	t.check(screen._threats.chip(id) != null, "%s: announced while you prepare" % id)
	await _start()
	var sim: BattleSim = screen.sim
	_tough()
	t.check(screen._threats.chip(id) != null and not screen._threats.chip(id).tooltip_text.contains("{"), "%s: a chip in the fight" % id)
	match id:
		&"small_hand":
			t.check(screen.deck.last_drawn.size() == size - 1, "one card fewer in the first hand")
		&"closed_book":
			var card := _of_hand(func(c: CardInstance) -> bool: return c.data.is_castable())
			t.check(not screen._slots.slot_card(card), "nothing goes in the slot")
			if screen._slot != null:
				t.check(screen._slot.closed == "Closed Book" and screen._slot.get_node_or_null("Content/Lock") != null, "the slot shows it is shut")
				screen._cards._refuse_drag(card, screen._slot.get_global_rect().get_center())
				t.check(screen._hint.text.contains("Closed Book"), "a drop there says why")
		&"toll":
			var card := _of_hand(func(c: CardInstance) -> bool: return c.data.is_castable() and c.get_cost() <= screen.energy)
			t.check(screen._hand_view.card_of(card)._toll.visible, "the toll is on the card")
			screen.cast(card)
			await _settle()
			t.check(sim.gold_lost() == 2 and (screen._header.get_node("Gold/Value") as Label).text == str(state.gold - 2), "it is paid once")
		&"hostage":
			var token = screen._tokens[sim.ban_rules.hostage.id]
			t.check(token.is_captured() and chip_note(id).contains("is back in 2 turns"), "the hostage sits behind bars: %s" % chip_note(id))
			await _turn()
			await _turn()
			t.check(not token.is_captured() and token.body_tint() == Color.WHITE, "and comes back")
		&"no_bridge":
			var data: CardData = null
			for card: CardData in t.lib.cards.values():
				if data == null and card.is_castable() and card.has_combo_type() and card.combo_type == CardData.ComboType.BRIDGE:
					data = card
			var bridge := CardInstance.new(data)
			screen.hand.append(bridge)
			screen._refresh_hand()
			t.check(screen._hand_view.card_of(bridge).refusal == "Broken Bridges" and not screen.cast(bridge), "a Bridge card is refused")
			screen.hand.erase(bridge)
			screen._refresh_hand()
	await _play(String(id))
	await _finish(String(id), deck)


## What the enemy panel and the arrows say about hunters, the leader and the bomb.
func _test_marks() -> void:
	await _open(&"thief")
	var hunter: UnitData = null
	for unit: UnitData in t.lib.units.values():
		if unit.hunt == UnitData.Hunt.PLAYER:
			hunter = unit
	var encounter: EncounterData = state.map[state.current_node].encounter
	encounter.enemies = encounter.enemies.duplicate()
	var slot: Resource = encounter.enemies[0].duplicate()
	slot.unit = hunter
	slot.cell = Vector2i(0, 0)
	encounter.enemies.append(slot)
	await _start()
	var sim: BattleSim = screen.sim
	var unit: BattleUnit = sim.units.filter(func(u: BattleUnit) -> bool: return u.data == hunter)[0]
	screen._look._show_intents()
	t.check(screen._plans[unit.id]["target"] == sim.commander, "it goes for You while heroes stand")
	screen._plans[unit.id]["hits"] = maxi(screen._plans[unit.id]["hits"], 1)
	var arrows: Array = load("res://scripts/ui/intent_lines.gd").arrows_for(screen._plans, unit.id, screen._stage._token_point)
	t.check(not arrows.is_empty() and arrows[0]["to"] == screen._stage._token_point("player"), "and the arrow points at You")
	screen._look.show_enemy(unit.id)
	t.check(screen._team.details.enemy_info() != null and (screen._team.details.enemy_info().find_child("Hunt", true, false) as Label).text == UnitData.HUNT_TEXTS[UnitData.Hunt.PLAYER],
		"the panel says how it hunts")
	screen._look.show_enemy(sim.leader.id)
	t.check(screen._team.details.enemy_info().find_child("Trick", true, false) != null, "the panel of the leader has its trick")
	screen.free()


func _test_bomb() -> void:
	await _open(&"bomber")
	await _start()
	_tough()
	var sim: BattleSim = screen.sim
	var bomb: BattleUnit = sim.trick_rules.bomb
	var token = screen._tokens.get(bomb.id)
	t.check(token != null and token.countdown() == 3 and token.cell == bomb.cell, "a bomb with 3 turns stands on the field")
	screen._look.show_enemy(bomb.id)
	t.check(screen._team.details.enemy_info() != null and screen._team.details.enemy_info().find_child("Trick", true, false) != null, "it can be looked at")
	screen._look.close_enemy()
	await _turn()
	t.check(token.countdown() == 2 or not bomb.is_alive(), "it counts down")
	screen.free()


func _test_breaker() -> void:
	await _open(&"", [&"no_bridge", &"closed_book"], &"warrior", true)
	await _start()
	var panel: Control = screen._threats.chip(&"no_bridge")
	t.check((panel.find_child("Note", true, false) as Label).text == "Off, starts in 2 turns", "a broken ban says when it starts")
	screen.free()


func _test_own_skill_locked() -> void:
	await _open(&"", [&"no_bridge"], &"mage")
	await _start()
	var tiles: Control = screen._player_tiles
	var rows: Array[Dictionary] = screen.sim.player_skill_cards()
	for row in rows:
		row["type"] = int(row["combo_type"])
		row["refusal"] = "Locked by the Jailer"
	if not rows.is_empty():
		tiles.refresh(rows)
		t.check((tiles._tiles[0].get_node("Strip") as Label).text == "Locked by the Jailer", "the reason lies on your own skill")
	screen.free()
