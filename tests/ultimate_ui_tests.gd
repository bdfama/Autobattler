extends RefCounted
## The own skills on screen: the meter on the plate, the choices and aims, the show of an ultimate
## (UltimateShow), the marks that stay (OwnSkillMarks), the skill groups of the setup screen and the popup
## after a boss. UI scripts need the autoloads, so they are loaded, not named by class. Part of tests/run_tests.gd.

const HEROES := {Vector2i(3, 6): "aegis_01", Vector2i(1, 7): "solpetal", Vector2i(5, 7): "stormpiercer"}

var t ## The test run.
var _screen: Control
var _sim: BattleSim


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	var save: Node = t.root.get_node("SaveManager")
	var speed: float = save.battle_speed
	save.battle_speed = 1.0
	await _test_meter()
	await _test_texts()
	await _test_show()
	await _test_show_order()
	await _test_skip_and_end()
	await _test_starfall_length()
	await _test_oath()
	await _test_choice()
	await _test_aims()
	await _test_marks()
	await _test_setup()
	await _test_popup()
	save.battle_speed = speed


# ---------------------------------------------------------------- helpers

## A fight of the class with these own skills, all ready; the enemies have `hp` and no Block.
func _open(class_id: StringName, skills: Array, heroes: Dictionary = {}, act: int = 1, hp: int = 100000) -> void:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[class_id], 5)
	run.act = act
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	run.board.clear()
	for cell: Vector2i in heroes:
		var card := CardInstance.new(t.card(heroes[cell]))
		run.deck.append(card)
		run.board[cell] = card
	var own: Array[CardData] = []
	for id: String in skills:
		own.append(t.root.get_node("CardDB").library.player_skills[StringName(id)])
	run.player_skills = own
	_screen = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(_screen)
	await t.process_frame
	_screen._start_fight()
	_screen.set_process(false)
	_sim = _screen.sim
	for foe in _foes():
		foe.max_hp = hp
		foe.hp = hp
		foe.block = 0
		_screen._tokens[foe.id].set_hp(hp, hp)
	_sim.ultimate_charge = 100.0
	for i in own.size():
		_sim._player_charge[i] = 100
	_screen._after_events()


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


func _foes() -> Array[BattleUnit]:
	return _sim.living(BattleSim.Team.ENEMY)


## Picks the own skill up and presses again: a plain one is played.
func _play(index: int) -> bool:
	return _screen.play_player_skill(index) and _screen.play_player_skill(index)


func _frames(count: int, seconds: float = 0.05) -> void:
	for i in count:
		_screen._process(seconds)


func _play_out() -> int:
	var frames := 0
	while _screen._ultimate.active() and frames < 400:
		_frames(1)
		frames += 1
	return frames


func _bar(unit: BattleUnit) -> float:
	return _screen._tokens[unit.id]._hp_bar.size.x


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


# ---------------------------------------------------------------- the plate

func _test_meter() -> void:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	run.ultimate_charge = 62.0
	_screen = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	run.ultimate_charge = 62.0
	_screen._cards._show_cards()
	var tiles: Control = _screen._player_tiles
	tiles.advance(5.0)
	t.check(tiles.meter(0).is_equal_approx(Vector2(0.62, 0.62)) and tiles.meter(1).x < 0.0, "the kept meter shows while preparing: %s" % tiles.meter(0))
	var tile: Control = tiles.get_node("PlayerSkill_0")
	t.check(tile.get_node("State").text == "62%" and not tile.get_node("Cost").visible, "62%, no turns, no crystal")
	_screen._start_fight()
	_screen.set_process(false)
	_sim = _screen.sim
	_sim.ultimate_charge = 80.0
	_screen._after_events()
	var before: Vector2 = tiles.meter(0)
	t.check(before.x < 0.7 and is_equal_approx(before.y, 0.8), "the ring fills smoothly: %s" % before)
	tiles.advance(0.1)
	t.check(tiles.meter(0).x > before.x and tile.scale.x > 1.0 and not tiles.is_glowing(0), "it runs up and pops")
	tiles.advance(3.0)
	t.check(is_equal_approx(tiles.meter(0).x, 0.8) and tile.scale.is_equal_approx(Vector2.ONE), "and comes to rest")
	t.check(not _screen.play_player_skill(0) and _screen._hint.text.contains("80% full"), "not full: the hint says how far: %s" % _screen._hint.text)
	_sim.ultimate_charge = 100.0
	_screen._after_events()
	tiles.advance(3.0)
	t.check(tiles.is_glowing(0) and tile.get_node("Aura").visible and tile.get_node("State").text == "" and tiles.is_processing(), "full: it glows")
	t.check(_screen._has_play() and not _screen._nothing_left(), "a full ultimate is something to play")
	_close()


func _test_texts() -> void:
	var info: GDScript = load("res://scripts/ui/skill_info.gd")
	var db: Node = t.root.get_node("CardDB")
	for player: PlayerClassData in db.all_classes():
		for skill in player.skill_pool:
			if not skill.ultimate:
				continue
			var card := CardInstance.new(skill, 3)
			var data: Dictionary = info.of_player(card)
			t.check(info._kind_line(data) == info.ULTIMATE_LINE, "%s is called an Ultimate" % skill.id)
			for words: String in ["Meter: ", "stays between fights", "Awakened I: ", "Awakened II: ", "Asleep until boss 3: "]:
				t.check(data["text"].contains(words), "%s tells: %s" % [skill.id, words])
			for stage in [1, 2, 3]:
				t.check(data["text"].count(skill.awakening_text(stage)) == 1 and not info.base_text(card).contains(skill.awakening_text(stage)),
					"%s names awakening %d once" % [skill.id, stage])
			t.check(not data["text"].contains("{"), "%s has no open places" % skill.id)
			var face: Dictionary = load("res://scripts/ui/fight_cards.gd").own_face(card)
			t.check(face["kind"] == info.ULTIMATE_LINE and face["notes"].size() == 4, "its card too")


# ---------------------------------------------------------------- the show

func _test_show() -> void:
	await _open(&"warrior", ["commanders_strike", "rally"], HEROES, 4)
	var show = _screen._ultimate
	var foe := _foes()[0]
	var full := _bar(foe)
	t.check(_play(0) and show.active() and _screen._busy(), "an ultimate stops time")
	t.check(foe.hp < foe.max_hp and _bar(foe) == full, "the sim is done, the bar waits for the hit")
	t.check(show._plate.get_node("SkillName").text == "Dragonfall" and show._plate.get_node("Stage").text == "Awakened III", "its name and awakening")
	t.check(show.dim_amount() == 0.0 and not _screen.end_turn() and not _screen.play_player_skill(1), "nothing else can be done")
	_frames(8)
	t.check(show.dim_amount() > 0.7 and _screen._you_figure.z_index > 0 and _screen._tokens[foe.id].z_index == 0, "dark, but for You")
	var kinds: Array = show.steps.map(func(s: Dictionary) -> StringName: return s["kind"])
	t.check(kinds.count(&"blow") == 2 and kinds.count(&"hero") == 6, "two blows and every hero twice: %s" % [kinds])
	while not show.steps[0]["hit"]:
		_frames(1)
	var after_blow := _bar(foe)
	t.check(after_blow < full and _screen._tokens[foe.id].z_index > 0, "the blow lands and lights them up")
	var frames := _play_out()
	t.check(frames > 10 and _screen._tokens.values().all(func(token: Control) -> bool: return token.z_index == 0)
		and _screen._you_figure.z_index == 0 and show.get_node_or_null("NamePlate") == null and not _screen._busy(), "and leaves the field as it was")
	for unit in _foes():
		var token: Control = _screen._tokens[unit.id]
		t.check(absf(token._hp_bar.size.x - token._bar_width * unit.hp / unit.max_hp) < 1.1, "the bar of %s is right" % unit.id)
	_close()


## Every event is applied once and in order, the part before the first hit at once, the rest at the end.
func _test_show_order() -> void:
	await _open(&"warrior", ["commanders_strike", "rally"], HEROES)
	var mark := func(text: String) -> Dictionary: return {"type": "curse", "name": text}
	var hit := func(step: int) -> Dictionary: return {"type": "ultimate_hit", "step": step, "kind": &"blow", "source": "player", "targets": [_foes()[0].id]}
	var events: Array[Dictionary] = [mark.call("A"), {"type": "ultimate", "id": &"commanders_strike", "stage": 0, "name": "Dragonfall"},
		mark.call("B"), hit.call(1), mark.call("C"), hit.call(2), mark.call("D"), {"type": "ultimate_end", "id": &"commanders_strike"}, mark.call("E")]
	var seen := func() -> String:
		var found := ""
		for line: String in _screen._log.get_parsed_text().split("\n"):
			if line.contains("Curse! "):
				found += line.get_slice("Curse! ", 1).left(1)
		return found
	_screen._play._apply_events(events)
	t.check(seen.call() == "AB", "before the first hit: %s" % seen.call())
	while not _screen._ultimate.steps[0]["hit"]:
		_frames(1)
	t.check(seen.call() == "ABC", "the first hit brings its own: %s" % seen.call())
	_play_out()
	t.check(seen.call() == "ABCDE", "then the rest: %s" % seen.call())
	_screen._play._apply_events(events)
	_frames(3)
	_screen._ultimate.skip()
	t.check(seen.call() == "ABCDEABCDE" and not _screen._busy(), "skipping loses nothing: %s" % seen.call())
	_screen._play._apply_events(events, false)
	t.check(seen.call() == "ABCDEABCDEABCDE" and not _screen._ultimate.active(), "a skipped fight has no show")
	_close()


func _test_skip_and_end() -> void:
	for skipped: bool in [false, true]:
		await _open(&"warrior", ["commanders_strike", "rally"], HEROES, 2, 10)
		_play(0)
		t.check(_sim.finished and _screen._ultimate.active() and _screen.phase == _screen.Phase.FIGHT, "the last blow is still to be seen")
		_frames(5)
		if skipped:
			_screen._input(_key(KEY_SPACE))
			t.check(not _screen._ultimate.active(), "Space skips to the outcome")
		else:
			_play_out()
		t.check(_screen.phase == _screen.Phase.DONE and _screen._outro.is_valid(), "then the fight is won")
		_frames(200)
		t.check(_screen.get_node_or_null("VictoryPanel") != null, "and the Victory screen comes")
		_close()
	await _open(&"warrior", ["commanders_strike", "rally"], HEROES)
	_play(0)
	_frames(4)
	_close() # Left in the middle: no errors.


func _test_starfall_length() -> void:
	await _open(&"mage", ["meteor", "echo"], {}, 4)
	_sim.ultimates.cards = 20
	_play(0)
	var show = _screen._ultimate
	var steps: Array = show.steps
	t.check(steps.size() == 20 and steps[-1]["kind"] == &"moon", "20 of them, the last is the moon: %d" % steps.size())
	t.check(show.end <= 4.2, "in about four seconds: %.2f" % show.end)
	t.check(steps[1]["at"] - steps[0]["at"] > (steps[10]["at"] - steps[9]["at"]) * 2.0, "faster and faster")
	_screen.speed = 4.0
	var frames := _play_out()
	t.check(frames * 0.05 < 1.6, "the fight speed counts: %d frames" % frames)
	_close()


func _test_oath() -> void:
	await _open(&"mage", ["blood_magic", "arcane_barrier"], {}, 3, 60)
	var full := _sim.commander.hp
	_screen._refresh_from_commander()
	var shown: float = _screen._you_bar._hp.value
	t.check(_screen.play_player_skill(0) and _screen._aim.active(), "it waits for an enemy")
	_frames(1)
	t.check(_screen._own_marks.pay == PlayerHp.to_hp(full / 2) and _screen._own_marks._pay_note.visible, "and shows the price: %d" % _screen._own_marks.pay)
	_screen.cast_player_skill(0, BattleSim.NO_AIM, _foes()[0])
	t.check(_screen._ultimate.active() and _sim.commander.hp == full, "it killed, so the HP is back in the sim")
	t.check(_screen._you_bar._hp.value < shown, "but first you see it paid")
	_play_out()
	t.check(_screen._you_bar._hp.value == shown and _screen._own_marks.pay == 0, "then given back")
	_close()


# ---------------------------------------------------------------- choices and aims

func _test_choice() -> void:
	await _open(&"mage", ["meteor", "eclipse_form"])
	t.check(_screen.play_player_skill(1) and _screen._popup_open(), "Eclipse Form asks")
	var choice: Control = _screen._form_choice
	t._check_on_screen(choice, "form choice")
	t.check(choice.get_node("Form_0/Words").text.contains("damage") and choice.get_node("Form_1/Words").text.contains("Strength"), "sun and moon with their text")
	choice._input(_key(KEY_ESCAPE))
	t.check(not is_instance_valid(choice) or choice.is_queued_for_deletion(), "Esc closes it")
	t.check(_sim.player_skill_cards()[1]["ready"], "and nothing is spent")
	await t.process_frame
	_screen.play_player_skill(1)
	_screen._form_choice._input(_key(KEY_2))
	_frames(1)
	t.check(not _sim.player_skill_cards()[1]["ready"] and _screen._own_marks.form == &"lone_wolf_dark", "2 is the Moon Form, its dark halo stays")
	_close()


func _test_aims() -> void:
	await _open(&"warrior", ["last_order", "shield_wall"], HEROES)
	var aim = _screen._aim
	t.check(_screen.play_player_skill(1) and aim.active(), "the banner is aimed")
	var place := func(cell: Vector2i) -> void:
		aim._point = _screen._board.get_global_transform_with_canvas() * _screen._board.cell_center(cell)
		aim._update()
	place.call(Vector2i(3, 8))
	t.check(aim._circle.cells.size() == 9 and aim._circle.cells.has(Vector2i(2, 7)), "it shows its 3x3")
	place.call(Vector2i(3, 2))
	aim._drop()
	_frames(1)
	t.check(_sim.skill_rules.banner_cell == Vector2i(3, 2) and _screen._own_marks.banner_cell == Vector2i(3, 2) and _screen._own_marks.banner_cells.size() == 9,
		"it can stand on their half too")
	var tiles: Control = _screen._player_tiles
	t.check(not tiles.is_ready(1) and (tiles.get_node("PlayerSkill_1/State") as Label).text == "Used", "once per fight")
	t.check(not _screen.play_player_skill(1) and _screen._hint.text.contains("Already planted"), "refused: %s" % _screen._hint.text)
	_close()

	await _open(&"warrior", ["last_order", "rally"], HEROES)
	_screen.play_player_skill(1)
	var picks: Array = _screen._aim._picks()
	t.check(_screen._aim.active() and picks.size() == 3 and picks.all(func(u: BattleUnit) -> bool: return u.team == BattleSim.Team.PLAYER), "the horn wants a hero")
	_screen.cast_player_skill(1, BattleSim.NO_AIM, picks[2])
	t.check(_sim.is_holding(picks[2]), "whose skill is ready")
	for hero: BattleUnit in _sim.living(BattleSim.Team.PLAYER):
		_sim.skill_rules.ready_skill(_sim, hero)
	_sim.take_events()
	_sim._player_charge[1] = 100
	t.check(not _screen.play_player_skill(1) and _screen._hint.text.contains("No hero to call"), "refused with the reason: %s" % _screen._hint.text)
	_close()


func _test_marks() -> void:
	await _open(&"mage", ["meteor", "arcane_barrier"])
	var marks = _screen._own_marks
	_play(1)
	_frames(1)
	t.check(marks.mirror, "the moon hangs around You")
	var foe := _foes()[0]
	_screen._play._apply_events([{"type": "mirror", "step": &"returned", "caster": foe.id}] as Array[Dictionary])
	t.check(marks._beams.size() == 1, "and flashes back at the caster")
	_frames(20)
	t.check(marks._beams.is_empty(), "for a moment")
	_close()
	await _open(&"warrior", ["last_order", "iron_thorns"], HEROES)
	marks = _screen._own_marks
	_play(1)
	_frames(1)
	t.check(marks.taunting and _screen.get_node("Banner").text == "COME AT ME!", "David calls them")
	var hero: BattleUnit = _sim.living(BattleSim.Team.PLAYER)[0]
	_sim.lose_hp(hero, 9999999, "Test", null, false)
	_screen._play._apply_events(_sim.take_events())
	_play(0)
	t.check(_screen._ultimate.steps[0]["kind"] == &"rise" and _screen._tokens[hero.id].modulate.a < 1.01, "the fallen rises")
	_play_out()
	_frames(1)
	t.check(marks.undying.has(hero.id) and marks.undying.has("player"), "nobody can die now, and it shows")
	_screen._play._apply_events([{"type": "undying", "unit": hero.id}, {"type": "undying", "unit": "player"}] as Array[Dictionary])
	_close()


# ---------------------------------------------------------------- setup and map

func _test_setup() -> void:
	var save: Node = t.root.get_node("SaveManager")
	var class_before: String = save.last_class
	for id: String in ["warrior", "mage"]:
		save.last_class = id
		var screen: Control = load("res://scenes/screens/player_setup.tscn").instantiate()
		t.root.add_child(screen)
		await t.process_frame
		t.check(screen.find_child("Ultimate", true, false) != null and screen.find_child("Signature", true, false) != null, "%s: two groups" % id)
		for skill: CardData in screen.player_class.skill_pool:
			screen._show_skill(skill)
			await t.process_frame
			var box: Control = screen.find_child("SkillText", true, false)
			for stage in [1, 2, 3]:
				var row := box.get_node_or_null("Awakening_%d" % stage) as Control
				t.check((row != null) == skill.ultimate, "%s: awakening %d" % [skill.id, stage])
				if row != null:
					t.check(row.size.y <= 28.0 and row.position.x + row.size.x <= box.size.x, "%s: awakening %d fits on a line" % [skill.id, stage])
			for form in skill.choices:
				t.check(box.get_node_or_null("Form_%s" % form.id) != null, "%s shows %s" % [skill.id, form.id])
		t._check_on_screen(screen, "setup of %s" % id)
		screen.free()
	save.last_class = class_before


func _test_popup() -> void:
	var state: Node = t._fresh_run()
	state.start_run(t.lib.classes[&"warrior"], 9)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	var open := func() -> Control:
		var map: Control = load("res://scenes/screens/map.tscn").instantiate()
		t.root.add_child(map)
		return map
	var screen: Control = open.call()
	await t.process_frame
	t.check(screen.get_node_or_null("Awakening") == null, "nothing awakens in the first world")
	screen.free()
	state.act = 2
	screen = open.call()
	await t.process_frame
	var popup: Control = screen.get_node_or_null("Awakening")
	t.check(popup != null and (popup.find_child("Heading", true, false) as Label).text == "%s awakens" % state.ultimate().display_name, "after the boss it awakens")
	t._check_on_screen(popup, "awakening popup")
	screen._unhandled_input(_key(KEY_ENTER))
	t.check(not screen._leaving, "no fight starts under it")
	t._press(popup, "Continue")
	await t.process_frame
	t.check(screen.get_node_or_null("Awakening") == null, "Continue closes it")
	screen.free()
	screen = open.call()
	await t.process_frame
	t.check(screen.get_node_or_null("Awakening") == null, "and it comes once")
	screen.free()
