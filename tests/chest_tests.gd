extends RefCounted
## The treasure chest after a boss: its class and what it gives.

var t: Object


func _init(tests: Object) -> void:
	t = tests


func run() -> void:
	var save: Node = t.root.get_node("SaveManager")
	var player_file: String = save.SAVE_PATH
	var had_save := FileAccess.file_exists(player_file)
	var before := FileAccess.get_file_as_bytes(player_file) if had_save else PackedByteArray()
	_test_rating()
	_test_boss_chest()
	_test_relics()
	_test_save()
	_test_card_raise()
	if had_save:
		FileAccess.open(player_file, FileAccess.WRITE).store_buffer(before)
	elif FileAccess.file_exists(player_file):
		DirAccess.remove_absolute(player_file)


func _test_rating() -> void:
	var rules := GameRules.new()
	var par := 10
	t.check(ChestRating.turn_grade(rules, 8, par) == ChestRating.Grade.S
			and ChestRating.turn_grade(rules, 9, par) == ChestRating.Grade.A
			and ChestRating.turn_grade(rules, 10, par) == ChestRating.Grade.B
			and ChestRating.turn_grade(rules, 12, par) == ChestRating.Grade.B
			and ChestRating.turn_grade(rules, 13, par) == ChestRating.Grade.B
			and ChestRating.turn_grade(rules, 14, par) == ChestRating.Grade.C, "chest: turn limits")
	t.check(ChestRating.time_grade(rules, 280.0, par) == ChestRating.Grade.S
			and ChestRating.time_grade(rules, 281.0, par) == ChestRating.Grade.A
			and ChestRating.time_grade(rules, 456.0, par) == ChestRating.Grade.C, "chest: time limits")
	t.check(ChestRating.max_turns(rules, ChestRating.Grade.S, par) == 8
			and ChestRating.max_turns(rules, ChestRating.Grade.A, par) == 9
			and ChestRating.max_turns(rules, ChestRating.Grade.C, par) == -1
			and is_equal_approx(ChestRating.max_seconds(rules, ChestRating.Grade.B, par), 455.0), "chest: limits for the screen")
	t.check(ChestRating.combined(ChestRating.Grade.S, ChestRating.Grade.A) == ChestRating.Grade.A
			and ChestRating.combined(ChestRating.Grade.S, ChestRating.Grade.S) == ChestRating.Grade.S
			and ChestRating.combined(ChestRating.Grade.A, ChestRating.Grade.B) == ChestRating.Grade.B
			and ChestRating.combined(ChestRating.Grade.B, ChestRating.Grade.C) == ChestRating.Grade.C
			and ChestRating.combined(ChestRating.Grade.S, ChestRating.Grade.C) == ChestRating.Grade.B
			and ChestRating.letter(ChestRating.Grade.S) == "S", "chest: S needs both, a half rounds down")
	t.check(rules.chest_card_options[0] == rules.reward_options and rules.chest_card_picks[0] == 1
			and rules.chest_relic_options[0] == 3 and rules.chest_legendary_relics[0] == 0 and rules.chest_gold[0] == 0,
			"chest: class C is a plain boss reward")


func _start() -> Node:
	var run: Node = t.root.get_node("RunState")
	run.start_run(t.root.get_node("CardDB").get_class_data(&"warrior"), 11)
	return run


## Wins the fight of the first node of `type`, with the given pace (no pace when `turns` is 0).
func _win(run: Node, type: MapNode.Type, turns: int, seconds: float) -> void:
	for node: MapNode in run.map:
		if node.type == type:
			run.current_node = node.index
			break
	if turns > 0:
		run.note_pace(turns, seconds)
	run.finish_battle("player", PlayerHp.to_points(run.hp))


func _test_boss_chest() -> void:
	var run := _start()
	t.check(run.chest_progress().is_empty(), "chest: nothing noted yet")
	_win(run, MapNode.Type.FIGHT, 2, 50.0)
	_win(run, MapNode.Type.ELITE, 4, 100.0)
	var progress: Dictionary = run.chest_progress()
	t.check(progress["par_turns"] == 11 and progress["turns"] == 6 and is_equal_approx(progress["seconds"], 150.0)
			and progress["grade"] == ChestRating.Grade.S, "chest: par adds up over the fights")
	t.check(run.boss_chest.is_empty(), "chest: none before the boss")
	var before: int = run.gold
	_win(run, MapNode.Type.BOSS, 5, 100.0)
	var chest: Dictionary = run.boss_chest
	t.check(chest.get("par_turns") == 21 and chest.get("turns") == 11 and chest.get("grade") == ChestRating.Grade.S
			and chest.get("card_picks") == 2 and chest.get("act") == run.act_name(), "chest: filled by the boss")
	t.check(run.gold == before + run.last_gold_reward + run.last_interest + run.last_fast_gold + run.rules.chest_gold[3], "chest: gold paid once")
	t.check(run.chest_progress().is_empty() and run.chest_turns == 0, "chest: counting starts anew after the boss")
	_win(run, MapNode.Type.FIGHT, 3, 60.0)
	t.check(run.boss_chest.is_empty() and run.chest_progress()["par_turns"] == 3, "chest: gone after the next fight")
	run = _start()
	_win(run, MapNode.Type.BOSS, 0, 0.0)
	t.check(run.boss_chest.get("grade") == ChestRating.Grade.C and run.boss_chest.get("gold") == 0,
			"chest: class C without noted pace")
	_start()
	t.check(run.boss_chest.is_empty(), "chest: a new run has none")


func _test_card_raise() -> void:
	var saves: GDScript = load("res://scripts/autoload/run_save.gd")
	var old_path: String = saves.file_path
	saves.file_path = "user://raise_test_run.json"
	var run := _start()
	t.check(not run.has_card_raise(), "raise: none at the start")
	_win(run, MapNode.Type.BOSS, 0, 0.0)
	t.check(run.has_card_raise() and not run.raisable().is_empty(), "raise: after a world boss")
	saves.checkpoint("map")
	var gold: int = run.gold
	run.skip_card_raise()
	run.skip_card_raise()
	t.check(not run.has_card_raise() and run.gold == gold + run.rules.card_raise_skip_gold, "raise: skipping pays once")
	t.check(saves.resume() == "map" and run.has_card_raise(), "raise: survives the autosave")
	var card: CardInstance = run.upgradable_spells()[0]
	var level := card.level
	t.check(run.raise_card(card) != "" and card.level == level + 1 and not run.has_card_raise(), "raise: one free level")
	t.check(run.raise_card(card) == "" and card.level == level + 1, "raise: only once")
	var heroes: Array = run.raisable().filter(func(c: CardInstance) -> bool: return c.data.kind == CardData.Kind.HERO)
	t.check(not heroes.is_empty(), "raise: heroes too")
	if not heroes.is_empty():
		var hero: CardInstance = heroes[0]
		run.card_raise = true
		run.pending_level_ups.clear()
		level = hero.level
		t.check(run.raise_card(hero) != "" and hero.level == level + 1 and run.has_pending_level_up(), "raise: a hero levels with its choices")
		hero.level = run.max_level_of(hero.data)
		run.card_raise = true
		t.check(not run.raisable().has(hero) and run.raise_card(hero) == "", "raise: not past the highest level")
		t.check(not run.can_acquire(hero.data), "max level: not offered again")
		run.acquire(hero.data)
		t.check(hero.level == run.max_level_of(hero.data), "max level: not taken again")
	saves.clear()
	saves.file_path = old_path


func _test_relics() -> void:
	var epic := CardData.Rarity.EPIC
	var legendary := CardData.Rarity.LEGENDARY
	var run := _start()
	_win(run, MapNode.Type.BOSS, 0, 0.0)
	var offered: Array = run.chest_relics()
	t.check(offered.size() == 3 and offered.all(func(r: RelicData) -> bool: return r.rarity == epic),
			"chest: class C offers three Epics")
	run = _start()
	_win(run, MapNode.Type.BOSS, 2, 30.0)
	offered = run.chest_relics()
	t.check(offered.size() == 4 and offered.filter(func(r: RelicData) -> bool: return r.rarity == legendary).size() == 1
			and offered.filter(func(r: RelicData) -> bool: return r.rarity == epic).size() == 3,
			"chest: S offers three Epics and one Legendary")
	# With no Epic left the other tiers fill the offer, Legendary last.
	for relic: RelicData in t.root.get_node("CardDB").all_relics():
		if relic.rarity == epic:
			run.relics.append(relic)
	run.boss_chest["legendary_relics"] = 0
	offered = run.chest_relics()
	var unique := {}
	for relic: RelicData in offered:
		unique[relic.id] = true
	t.check(offered.size() == 4 and unique.size() == 4
			and offered.all(func(r: RelicData) -> bool: return r.rarity != legendary and not run.relics.has(r)),
			"chest: lower tiers fill up, no doubles")


func _test_save() -> void:
	var saves: GDScript = load("res://scripts/autoload/run_save.gd")
	var old_path: String = saves.file_path
	saves.file_path = "user://chest_test_run.json"
	var run := _start()
	_win(run, MapNode.Type.BOSS, 4, 90.0)
	_win(run, MapNode.Type.FIGHT, 3, 60.5)
	_win(run, MapNode.Type.BOSS, 4, 100.0)
	var chest: Dictionary = run.boss_chest.duplicate()
	run.note_pace(2, 40.0)
	saves.checkpoint("map")
	run.boss_chest = {}
	run.chest_turns = 0
	t.check(saves.resume() == "map" and run.boss_chest == chest and typeof(run.boss_chest["gold"]) == TYPE_INT
			and run.chest_turns == 2 and is_equal_approx(run.chest_seconds, 40.0) and run.chest_par_turns > 0,
			"chest: survives the autosave")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(saves.file_path))
	for field: String in ["chest_turns", "chest_seconds", "chest_par_turns", "boss_chest"]:
		data["state"].erase(field)
	var file := FileAccess.open(saves.file_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", false, true))
	file.close()
	t.check(saves.resume() == "map" and run.boss_chest.is_empty() and run.chest_progress().is_empty(),
			"chest: a save without chest fields loads")
	saves.clear()
	saves.file_path = old_path
