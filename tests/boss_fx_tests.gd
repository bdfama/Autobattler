extends RefCounted
## The attacks of the final bosses (scripts/ui/fx/boss_fx.gd): a skill holds the rest of its
## events until the impact and always lets them go, exactly once and in order. Attacks and rule
## moments hold nothing. UI scripts need the autoloads, so they are loaded, not named by class.

const BOSSES: Array[String] = ["first_champion", "worldeater", "hollow_queen", "moth_empress"]
const CELLS: Array[Vector2i] = [Vector2i(1, 6), Vector2i(3, 6), Vector2i(4, 8)]
const HEROES: Array[String] = ["aegis_01", "pyroclast", "mosswarden"]

var t ## The test run.
var _screen: Control
var _boss: BattleUnit


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	var save: Node = t.root.get_node("SaveManager")
	var speed: float = save.battle_speed
	save.battle_speed = 1.0
	for id in BOSSES:
		await _test_order(id)
		await _test_no_heroes(id)
	await _test_skipping()
	await _test_small_effects()
	await _test_shot_in_flight()
	await _test_screen_closes()
	var seen: Array[StringName] = save.seen_boss_skills.duplicate()
	for id in BOSSES:
		await _test_extra_skills(id, true)
		await _test_extra_skills(id, false)
	await _test_extra_skipped()
	await _test_seen_texts()
	await _test_seal_and_recipes()
	save.seen_boss_skills.assign(seen)
	save.battle_speed = speed


func _open(boss_id: String, with_heroes: bool = true, act: int = 1) -> void:
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	run.map[run.current_node].encounter = t.lib.encounters[StringName(boss_id)]
	run.board.clear()
	run.act = act
	if with_heroes:
		for i in HEROES.size():
			var card := CardInstance.new(t.card(HEROES[i]))
			run.deck.append(card)
			run.board[CELLS[i]] = card
	_screen = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(_screen)
	await t.process_frame
	_screen._start_fight()
	_screen.set_process(false)
	for unit: BattleUnit in _screen.sim.units:
		unit.max_hp = 100000
		unit.hp = 100000
		if unit.team == BattleSim.Team.ENEMY and unit.data.id == StringName(boss_id):
			_boss = unit


func _close() -> void:
	_screen.free()
	t.root.get_node("RunState").deck.clear()


func _frames(count: int) -> void:
	for i in count:
		_screen._process(0.05)


func _cast() -> Dictionary:
	return {"type": "ability", "unit": _boss.id, "name": _boss.ability_name}


## A line in the log that shows when an event was applied.
func _marker(text: String) -> Dictionary:
	return {"type": "curse", "name": text}


func _seen() -> Array[String]:
	var found: Array[String] = []
	for line: String in _screen._log.get_parsed_text().split("\n"):
		if line.contains("Curse! "):
			found.append(line.get_slice("Curse! ", 1).get_slice(" ", 0))
	return found


func _test_order(id: String) -> void:
	await _open(id)
	var fx = _screen._boss_fx
	_screen._play._apply_events([_marker("A"), _cast(), _marker("B"), _cast(), _marker("C")] as Array[Dictionary])
	t.check(fx.holding() and _screen._busy() and _seen() == ["A"], "%s holds what follows its skill: %s" % [id, _seen()])
	t.check(not _screen.end_turn(), "%s: no new turn during the skill" % id)
	_frames(30)
	t.check(_seen() == ["A"], "%s: nothing before the impact" % id)
	_frames(12)
	t.check(_seen() == ["A", "B"] and fx.holding(), "%s: the first impact, the second skill holds again: %s" % [id, _seen()])
	var most := 0
	for i in 140:
		_frames(1)
		most = maxi(most, fx.parts.size())
	t.check(_seen() == ["A", "B", "C"], "%s: all applied once and in order: %s" % [id, _seen()])
	t.check(not fx.holding() and not fx.playing() and not _screen._busy(), "%s lets go" % id)
	t.check(most > 0 and most <= fx.MAX_PARTS, "%s stays within its particles: %d" % [id, most])
	var raised: Array = _screen._tokens.values().filter(func(token: Control) -> bool: return token.z_index != 0)
	t.check(raised.is_empty() and fx.get_node_or_null("SkillName") == null, "%s leaves the field as it was" % id)

	# The real path: the sim's own events; the hurt shows at the impact.
	var hero: BattleUnit = _screen.sim.living(BattleSim.Team.PLAYER).filter(func(u: BattleUnit) -> bool: return _screen._tokens.has(u.id))[0]
	var bar: Control = _screen._tokens[hero.id]._hp_bar
	_screen._tokens[hero.id].set_hp(hero.max_hp, hero.max_hp)
	var full: float = bar.size.x
	hero.hp = 60000
	_screen._play._apply_events([_cast(), {"type": "damage", "source": _boss.id, "target": hero.id, "amount": 40000, "blocked": 0, "hp": 60000}] as Array[Dictionary])
	t.check(bar.size.x == full, "%s: the damage waits" % id)
	_screen._look.show_enemy(_boss.id)
	t.check(_screen._team.details.shown() != &"enemy", "%s: no panel opens over the skill" % id)
	_frames(80)
	_screen.sim.take_events()
	_screen.sim.cast_all(_boss)
	_frames(60)
	t.check(bar.size.x < full and not fx.holding(), "%s: and lands with the impact" % id)
	_screen._play._apply_events(_screen.sim.take_events())
	_frames(80)
	t.check(not fx.holding() and not fx.playing(), "%s: a real cast ends too" % id)
	_close()


func _test_no_heroes(id: String) -> void:
	await _open(id, false)
	var fx = _screen._boss_fx
	t.check(fx.hero_ids() == ["player"], "%s aims at you without heroes" % id)
	_screen._play._apply_events([_cast(), _marker("A")] as Array[Dictionary])
	_boss.hp = 0 # And a boss that is gone does not matter.
	_screen._tokens[_boss.id].modulate.a = 0.0
	_frames(80)
	t.check(_seen() == ["A"] and not fx.playing(), "%s without heroes: released, once" % id)
	_close()


func _test_skipping() -> void:
	await _open("worldeater")
	var fx = _screen._boss_fx
	_screen._play._apply_events([_cast(), _marker("A")] as Array[Dictionary], false)
	t.check(_seen() == ["A"] and not fx.playing(), "a skipped fight shows no skill and holds nothing")
	# The fight ends with the blow of the skill: the Victory screen waits for the picture.
	var run: Node = t.root.get_node("RunState")
	_screen._play._apply_events([_cast(), {"type": "battle_end", "winner": "player", "player_hp": run.hp, "seconds": 3.0}] as Array[Dictionary])
	_frames(39)
	t.check(_screen.get_node_or_null("VictoryPanel") == null and fx.playing(), "the end waits for the impact")
	_frames(160)
	t.check(_screen.get_node_or_null("VictoryPanel") != null and not fx.playing(), "then the Victory screen")
	_close()


func _test_small_effects() -> void:
	for id in BOSSES:
		await _open(id)
		var fx = _screen._boss_fx
		var hero: BattleUnit = _screen.sim.living(BattleSim.Team.PLAYER)[0]
		_screen._play._apply_events([{"type": "attack", "unit": _boss.id, "target": hero.id}, _marker("A")] as Array[Dictionary])
		t.check(not fx.holding() and _seen() == ["A"], "%s: a basic attack holds nothing" % id)
		if not _screen._shots.is_empty():
			_screen._fx.get_children().filter(func(n: Node) -> bool: return n.has_method("time_left"))[0].advance(5.0)
		t.check(fx.playing(), "%s: its hit shows" % id)
		for step: String in ["bite", "choke", "hand_open", "hand_close", "strike", "dizzy"]:
			_screen._play._apply_events([{"type": "boss_rule", "step": StringName(step), "unit": _boss.id, "id": &"",
				"element": CardData.Element.NEUTRAL, "healed": 1, "eaten": 0.1}, _marker(step)] as Array[Dictionary])
			t.check(not fx.holding() and _seen().back() == step, "%s: %s holds nothing" % [id, step])
			_frames(3)
		_frames(30)
		t.check(not fx.playing(), "%s: the short effects end" % id)
		_close()


func _test_shot_in_flight() -> void:
	await _open("hollow_queen")
	var hero: BattleUnit = _screen.sim.living(BattleSim.Team.PLAYER)[0]
	_screen._play._apply_events([{"type": "attack", "unit": _boss.id, "target": hero.id}, {"type": "buff", "target": hero.id, "text": "+1"},
		{"type": "lose_hp", "target": hero.id, "amount": 1, "hp": 99999}, {"type": "died", "unit": hero.id}, _cast(), _marker("A")] as Array[Dictionary])
	t.check(_screen._shots.is_empty() and _screen._boss_fx.holding(), "what flies lands before the skill begins")
	var token: Control = _screen._tokens[hero.id]
	for node: Node in _screen._fx.get_children():
		if node.has_method("time_left"):
			node.advance(5.0)
	_frames(80)
	t.check(_seen() == ["A"] and token.modulate.a >= 0.0, "and it lands only once")
	_close()


func _test_screen_closes() -> void:
	await _open("moth_empress")
	var fx = _screen._boss_fx
	_screen._play._apply_events([_cast(), _marker("A")] as Array[Dictionary])
	_frames(10)
	_screen.remove_child(fx)
	t.check(not fx.holding() and not fx.playing(), "leaving the screen lets go of the hold")
	_screen.add_child(fx)
	_close()


func _skill_event(skill: BossSkillData, result: StringName = &"") -> Dictionary:
	return {"type": "boss_skill", "unit": _boss.id, "id": skill.id, "name": skill.display_name, "targets": [] as Array[String],
		"result": result, "recipe": &"", "recipe_name": "Bloom Tide", "element": CardData.Element.WATER}


func _test_extra_skills(boss_id: String, with_heroes: bool) -> void:
	await _open(boss_id, with_heroes, 4)
	var fx = _screen._boss_fx
	var save: Node = t.root.get_node("SaveManager")
	var skills := BossSkills.of(StringName(boss_id), 4)
	t.check(skills.size() == 3, "%s has three extra skills in the last form" % boss_id)
	var z: int = _screen._mult_view.z_index
	for skill: BossSkillData in skills:
		for result: StringName in [&"", &"stumble" if skill.id == &"shatter_chain" else &"none"]:
			save.seen_boss_skills.erase(skill.id)
			_screen._log.clear()
			_screen._play._apply_events([_marker("A"), _skill_event(skill, result), _marker("B"),
				{"type": "boss_skill_end", "unit": _boss.id}, _marker("C")] as Array[Dictionary])
			t.check(fx.holding() and _screen._busy() and _seen() == ["A"], "%s holds what follows: %s" % [skill.id, _seen()])
			t.check(save.has_seen_boss_skill(skill.id), "%s is marked as seen" % skill.id)
			_frames(10)
			t.check(_seen() == ["A"], "%s: nothing before the impact" % skill.id)
			_frames(50)
			t.check(_seen() == ["A", "B", "C"], "%s: released once and in order: %s" % [skill.id, _seen()])
			t.check(not fx.holding() and not fx.playing() and fx.get_node_or_null("SkillName") == null, "%s ends" % skill.id)
			t.check(_screen._mult_view.z_index == z, "%s puts the Mult back" % skill.id)
	# The sim's own events.
	_screen.sim.take_events()
	for skill: BossSkillData in _screen.sim.boss_skills.list():
		_screen.sim.boss_skills._cast(_screen.sim, skill)
		_screen._play._apply_events(_screen.sim.take_events())
		_frames(60)
		t.check(not fx.holding() and not fx.playing(), "%s: a real one ends too" % skill.id)
	_close()


func _test_extra_skipped() -> void:
	await _open("first_champion", true, 3)
	var skill := BossSkills.of(&"first_champion", 3)[0]
	_screen._play._apply_events([_skill_event(skill), _marker("A")] as Array[Dictionary], false)
	t.check(_seen() == ["A"] and not _screen._boss_fx.playing(), "a skipped fight shows no extra skill and holds nothing")
	_close()


func _test_seen_texts() -> void:
	var save: Node = t.root.get_node("SaveManager")
	save.seen_boss_skills.clear()
	await _open("first_champion", true, 3)
	var skills := BossSkills.of(&"first_champion", 3)
	save.mark_boss_skill_seen(skills[0].id)
	_screen._look.show_enemy(_boss.id)
	await t.process_frame
	await t.process_frame
	var info: Control = _screen._team.details.enemy_info()
	var box := func(id: StringName) -> String:
		var texts := PackedStringArray()
		for node: Node in info.find_child("Skill_%s" % id, true, false).get_children():
			texts.append(node.get_parsed_text() if node is RichTextLabel else node.text)
		return "|".join(texts)
	t.check(box.call(skills[0].id).begins_with(skills[0].display_name), "a seen skill has its name: %s" % box.call(skills[0].id))
	t.check(box.call(skills[1].id) == "?|Not seen yet", "an unseen one is a ?: %s" % box.call(skills[1].id))
	t.check(box.call(&"first_champion_signature").begins_with("?|Not seen yet"), "so is an unseen signature")
	t.check(_screen._team.details.get_global_rect().end.y <= 420.0, "the panel keeps its size")
	_screen._look.close_enemy()
	# Everything seen: still on the screen.
	for skill in skills:
		save.mark_boss_skill_seen(skill.id)
	save.mark_boss_skill_seen(&"first_champion_signature")
	_screen._look.show_enemy(_boss.id)
	await t.process_frame
	await t.process_frame
	t.check(_screen._team.details.get_global_rect().end.y <= 420.0, "with everything seen it still does")
	_screen._look.close_enemy()

	# The line in the planning.
	var panel: Control = _screen._boss_rule
	var line: Label = panel.find_child("Next", true, false)
	save.seen_boss_skills.clear()
	_screen._process(0.05)
	var next: BossSkillData = _screen.sim.boss_skills.next()
	t.check(next != null and line.visible and line.text == "This turn: ?", "an unseen skill is announced as ?: %s" % line.text)
	save.mark_boss_skill_seen(next.id)
	_screen._process(0.05)
	t.check(line.text == "This turn: %s" % next.display_name and line.tooltip_text == BossSkills.text(next), "a seen one by name")
	await t.process_frame
	t.check(panel.get_global_rect().end.x <= 1280.0 and not panel.get_global_rect().intersects(_screen._panels.allies.get_global_rect()),
		"the panel stays right of the hero tiles")
	_screen.sim.boss_skills._done_turn = _screen.sim.turn
	_screen._process(0.05)
	t.check(not line.visible, "nothing when no skill comes")
	_close()


func _test_seal_and_recipes() -> void:
	await _open("hollow_queen", true, 3)
	var mult: Control = _screen._mult_view
	_screen.sim.mult.sealed_element = CardData.Element.FIRE
	_screen._process(0.05)
	t.check(mult.get_node_or_null("Sealed") != null, "the sealed element shows at the Mult")
	mult.refresh(_screen.sim.mult)
	t.check(mult.tooltip_text.contains("Next Fire: +0 (sealed)"), "its preview adds nothing: %s" % mult.tooltip_text)
	_screen.sim.mult.sealed_element = CardData.Element.NEUTRAL
	_screen._process(0.05)
	t.check(mult.get_node_or_null("Sealed") == null, "and goes again")
	var run: Node = t.root.get_node("RunState")
	var recipe: RecipeData = run.recipes()[0]
	load("res://scripts/ui/recipe_kit.gd").book().learn(recipe.id)
	_screen.sim.recipes.eaten.append(recipe.id)
	var view: Control = load("res://scripts/ui/recipe_book_view.gd").open(_screen)
	t.check(view.find_child("Eaten", true, false) != null, "an eaten recipe is crossed out")
	view.free()
	t.paused = false
	_screen._play._apply_events([{"type": "recipes_back", "names": [recipe.display_name]}] as Array[Dictionary])
	t.check(_screen._log.get_parsed_text().contains("spits out %s" % recipe.display_name), "he spits it back")
	_close()
	# The next tests start with an empty book.
	var save: Node = t.root.get_node("SaveManager")
	save._recipe_books.erase("warrior")
	save._recipe_data.erase("warrior")
