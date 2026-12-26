extends RefCounted
## Player setup: choices and locks in SaveManager, goals from fights, the Player skills with a rule
## of their own, and the screen. Used by run_tests.gd.

var t: SceneTree
var _save: Node
var _run: Node
var _db: Node


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_save = t.root.get_node("SaveManager")
	_run = t.root.get_node("RunState")
	_db = t.root.get_node("CardDB")
	if _db.unlock_goals.is_empty() or _db.library.classes.is_empty():
		_db.reload()
	var path: String = _save.SAVE_PATH
	var backup := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var kept := {}
	for key: String in ["ignore_locks", "goal_progress", "skill_choices", "unlocked_looks", "card_looks", "gems", "last_class", "saved_decks", "unlocked_cards"]:
		var value: Variant = _save.get(key)
		kept[key] = value.duplicate() if value is Dictionary or value is PackedStringArray else value
	_save.goal_progress = {}
	_save.skill_choices = {}
	_save.unlocked_looks = PackedStringArray()
	_save.saved_decks = {}
	_save.ignore_locks = false
	_test_content()
	_test_choice_and_goals()
	_test_fight_goals()
	_test_skills_in_fights()
	await _test_screen()
	if backup != "":
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
		_save.load_game()
	else:
		DirAccess.remove_absolute(path)
	for key: String in kept:
		_save.set(key, kept[key])


func _test_content() -> void:
	for player: PlayerClassData in _db.all_classes():
		var pool := player.skill_pool
		t.check(pool.size() == (6 if player.id == &"mage" else 5) and pool.has(player.skills[0]) and pool.has(player.skills[1]), "%s: its skills, the default pair too" % player.id)
		t.check(player.skills[0].combo_type == CardData.ComboType.DETONATE and player.skills[1].combo_type != CardData.ComboType.DETONATE, "%s starts with a Detonate and another" % player.id)
		t.check(player.skills[0].ultimate and pool.all(func(c: CardData) -> bool: return c.ultimate == (c.combo_type == CardData.ComboType.DETONATE)),
			"%s has one ultimate, the others are signatures" % player.id)
		t.check(player.skills.all(_save.is_skill_unlocked), "the default pair of %s is open" % player.id)
		t.check(player.big_art != null and player.setup_background != null, "%s has a big picture" % player.id)
		t.check(_save.get_deck(player) == _save.starting_deck(player), "the starting deck of %s can be played" % player.id)
	for id: StringName in _db.unlock_goals:
		t.check(_db.library.player_skills.has(id) or _db.card_looks.has(id) or _db.library.cards.has(id), "goal %s belongs to something" % id)
	var locked: Array = _db.all_cards().filter(func(c: CardData) -> bool: return not _save.is_card_unlocked(c))
	t.check(locked.size() > 20 and locked.all(func(c: CardData) -> bool: return c.unlocked_by_default or c.unlock_cost_gems > 0), "gem cards have a price")


func _test_choice_and_goals() -> void:
	var warrior: PlayerClassData = _db.get_class_data(&"warrior")
	var wall: CardData = _db.library.player_skills[&"shield_wall"]
	var thorns: CardData = _db.library.player_skills[&"iron_thorns"]
	_save.set_player_skill(warrior, wall)
	t.check(_save.get_player_skills(warrior) == warrior.skills, "a locked skill can't be chosen")
	_save.set_player_skill(warrior, _db.library.player_skills[&"echo"])
	t.check(_save.get_player_skills(warrior) == warrior.skills, "nor one of the other Player")
	_save.set_player_skill(warrior, thorns)
	t.check(_save.get_player_skills(warrior)[1] == thorns and _save.get_player_skills(warrior)[0] == warrior.skills[0], "an open one takes its slot")
	_save.load_game()
	_save.ignore_locks = false
	t.check(_save.get_player_skills(warrior)[1] == thorns, "the choice is saved")
	var mage: PlayerClassData = _db.get_class_data(&"mage")
	_save.skill_choices["mage"] = ["", "lone_wolf_dark"]
	t.check(_save.get_player_skills(mage)[1].id == &"eclipse_form", "an old Lone Wolf choice becomes Eclipse Form")
	t.check(_save.add_goal_event(&"win_no_loss", 2).is_empty() and _save.progress_of(&"shield_wall") == 2, "progress counts")
	t.check(_save.add_goal_event(&"win_no_loss", 5) == [&"shield_wall"] and _save.progress_of(&"shield_wall") == 3, "a reached goal unlocks once, no further than needed")
	t.check(_save.is_skill_unlocked(wall) and _save.add_goal_event(&"win_no_loss").is_empty(), "and stays open")
	t.check(not _save.owns_look(&"tarot"), "Tarot is locked")
	_save.add_goal_event(&"run_won")
	t.check(_save.owns_look(&"tarot"), "finishing a run opens Tarot")


func _test_fight_goals() -> void:
	_save.goal_progress = {}
	_run.start_run(_db.get_class_data(&"warrior"), 7)
	t.check(_run.player_skills == _save.get_player_skills(_run.player_class), "a run takes the chosen skills")
	_run.new_unlocks.clear()
	var facts := {"won": true, "heroes_placed": 3, "heroes_alive": 1, "heroes_lost": 2, "your_hp": 50, "element_rows": 2}
	t.check(_run.note_fight(facts) == [&"last_order"] and _save.progress_of(&"attunement") == 2, "one hero left opens Rise, My Legion")
	t.check(_run.note_fight(facts).is_empty() and _save.progress_of(&"attunement") == 2, "a fight counts once")
	t.check(_run.take_new_unlocks() == [&"last_order"] and _run.take_new_unlocks().is_empty(), "the news is told once")


func _sim(heroes: Array, skills: Array) -> BattleSim:
	var placed: Array = []
	for i in heroes.size():
		placed.append(t._hero(heroes[i], Vector2i(1 + i * 2, 5)))
	var sim := BattleSim.new(_db.rules, 700, 700, placed, t.lib.encounters[&"slimes"], 1, [] as Array[RelicData], 5)
	var cards: Array[CardData] = []
	for id: StringName in skills:
		cards.append(_db.library.player_skills[id])
	sim.use_player_skills(cards)
	sim.start()
	for i in cards.size():
		sim._player_charge[i] = 100000
	sim.ultimate_charge = 100.0
	return sim


func _test_skills_in_fights() -> void:
	# What each of them does is in ultimate_tests.gd.
	var sim: BattleSim
	# Second Moon waits for the next spell from the hand, Totality is for all of this turn.
	var damage := {}
	for skill: StringName in [&"", &"echo", &"attunement"]:
		sim = _sim([], [&"meteor", skill] if skill != &"" else [&"meteor"])
		var foes := sim.living(BattleSim.Team.ENEMY)
		for enemy in foes:
			enemy.max_hp = 100000
			enemy.hp = 100000
			enemy.block = 0
		if skill != &"":
			sim.play_player_skill(1)
		sim.play_spell(CardInstance.new(t.card("fireball")), null, Vector2(foes[0].cell) + Vector2(0.0, 0.0))
		damage[skill] = foes.map(func(u: BattleUnit) -> int: return 100000 - u.hp)
	t.check(damage[&"echo"][0] > damage[&""][0] * 1.5, "Second Moon casts the spell twice: %s" % [damage])
	t.check(damage[&"attunement"].all(func(d: int) -> bool: return d > 0), "Totality reaches every enemy: %s" % [damage])

	# Every pair plays a whole fight with the bot, with and without heroes.
	for heroes: Array in [[], [&"cryo_frame", &"briarwyn"]]:
		for pair: Array in [[&"last_order", &"iron_thorns"], [&"blood_magic", &"echo"], [&"last_order", &"attunement"], [&"commanders_strike", &"shield_wall"],
				[&"commanders_strike", &"rally"], [&"meteor", &"arcane_barrier"], [&"meteor", &"eclipse_form"]]:
			sim = _sim(heroes, pair)
			var steps := 0
			while not sim.finished and steps < 6000:
				t.step(sim)
				BattleBot.play_skills(sim)
				steps += 1
			t.check(sim.finished, "a fight with %s ends" % [pair])


func _test_screen() -> void:
	await t.process_frame
	for player: PlayerClassData in _db.all_classes():
		_save.last_class = String(player.id)
		_save.goal_progress = {}
		_save.gems = 60
		var screen: Control = load("res://scenes/screens/player_setup.tscn").instantiate()
		t.root.add_child(screen)
		await t.process_frame
		t.check((screen.find_child("Name", true, false) as Label).text == player.display_name, "setup of %s" % player.id)
		t.check((screen.find_child("Passive", true, false) as Control).position.y < 125.0, "the text above the tabs fits")
		for skill in player.skill_pool:
			var tile := screen.find_child("Skill_%s" % skill.id, true, false)
			t.check((tile.find_child("Padlock", true, false) != null) == (_save.goal_of(skill.id) != null), "%s shows its lock" % skill.id)
			screen._show_skill(skill)
			await t.process_frame
			var words := screen.find_child("Words", true, false) as Control
			t.check(screen.find_child("SkillText", true, false).find_child("Words", true, false).get_content_height() <= (54 if skill.ultimate else 72), "the text of %s fits" % skill.id)
		t._check_on_screen(screen, "player setup")
		var other: CardData = player.skill_pool.filter(func(c: CardData) -> bool: return _save.is_skill_unlocked(c) and not player.skills.has(c))[0]
		t._press(screen, "Skill_%s" % other.id)
		t.check(_save.get_player_skills(player)[1] == other, "a click chooses %s" % other.id)
		screen.show_tab(1)
		var editor: DeckEditorView = screen.editor
		t.check(not (screen.find_child("BigPlayer", true, false) as Control).is_visible_in_tree(), "the deck editor takes the whole screen")
		var size: int = editor.deck.size()
		var out: CardData = editor.deck.filter(func(c: CardData) -> bool: return c.is_castable() and not player.own_cards.has(c))[0]
		t._press(editor.find_child("Card_%s" % out.id, true, false), "Minus")
		var start := screen.find_child("Start", true, false) as Button
		t.check(screen.deck.size() == size - 1 and start.disabled and start.is_visible_in_tree(), "a deck one card short can't start")
		var locked: CardData = DeckEditorView.collection(player).filter(func(c: CardData) -> bool:
			return c.is_castable() and not _save.is_card_unlocked(c) and c.unlock_cost_gems > 0 and c.unlock_cost_gems <= 50 \
					and _save.can_buy(c) and not player.starting_deck.has(c))[0]
		_click(editor, locked)
		t.check(not screen.deck.has(locked), "a locked card is not added")
		t._press(screen, "Unlock")
		t.check(_save.is_card_unlocked(locked) and _save.gems < 60, "gems open a card")
		_click(editor, locked)
		t.check(screen.deck.has(locked) and not (screen.find_child("Start", true, false) as Button).disabled, "and it completes the deck")
		var deed: CardData = DeckEditorView.collection(player).filter(func(c: CardData) -> bool:
			return UnlockRules.is_deed(c, _db.unlock_goals) and not _save.is_card_unlocked(c) and not player.starting_deck.has(c))[0]
		_click(editor, deed)
		var shown := screen.find_child("Deed", true, false)
		t.check(shown != null and screen.find_child("Unlock", true, false) == null, "a deed card has no gem button")
		t.check((shown.find_child("Goal", true, false) as Label).text == _save.goal_of(deed.id).text
				and (shown.find_child("Progress", true, false) as Label).text.begins_with("0 / "), "but its deed and progress")
		t._press(screen, "ClosePopup")
		t._press(screen, "Done")
		t.check(screen.editor == null and (screen.find_child("BigPlayer", true, false) as Control).is_visible_in_tree(), "Done goes back to the setup")
		screen.show_tab(2)
		t._press(screen, "Look_rune")
		t.check(CardLook.for_class(player).id == player.card_look, "a locked design can't be used")
		_save.add_goal_event(&"boss_world_2")
		screen.refresh()
		t._press(screen, "Look_rune")
		t.check(CardLook.for_class(player).id == &"rune", "an earned one can")
		_save.unlocked_looks = PackedStringArray()
		_save.card_looks = {}
		screen.free()
	var unlocks: Control = load("res://scenes/screens/unlocks.tscn").instantiate()
	t.root.add_child(unlocks)
	await t.process_frame
	for card: CardData in _db.all_cards():
		if UnlockRules.is_deed(card, _db.unlock_goals) and not _save.is_card_unlocked(card):
			var slot := unlocks.find_child("Card_%s" % card.id, true, false)
			t.check(slot.find_child("Deed", true, false) != null and slot.find_child("Unlock", true, false) == null,
					"%s shows its deed, not a price" % card.id)
	unlocks.free()


func _click(editor: DeckEditorView, card: CardData) -> void:
	(editor.find_child("Card_%s" % card.id, true, false).get_node("View") as CardView).pressed.emit()
