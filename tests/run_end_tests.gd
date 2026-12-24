extends RefCounted
## The run end screen: RunStats and RunEndView on the logged run in fixtures/run_log.json.
## Part of tests/run_tests.gd. RunEndView needs the autoloads, so it is loaded late.

var t ## The test run: check(), card() and lib.
var fixture: Array = []


func _init(p_tests) -> void:
	t = p_tests
	fixture = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/run_log.json"))


func run() -> void:
	_test_totals()
	_test_filters()
	_test_sorting_and_owner()
	_test_empty()
	_test_short_numbers()
	await _test_screen()


func _sum(rows: Array, key: String) -> int:
	var sum := 0
	for row: Dictionary in rows:
		sum += int(row[key])
	return sum


func _total(column: int) -> int:
	var sum := 0
	for fight: Dictionary in fixture:
		for source: Array in fight["sources"]:
			if column == 4:
				for value: float in source[4].values():
					sum += int(value)
			else:
				sum += int(source[column])
	return sum


func _test_totals() -> void:
	var stats := RunStats.new(fixture)
	var heroes := stats.hero_rows()
	var sources := stats.source_rows()
	var damage := _total(4)
	t.check(damage > 0 and _sum(heroes, "damage") == damage and _sum(sources, "damage") == damage, "run end: damage totals equal the log's")
	t.check(_sum(heroes, "healing") == _total(5) and _sum(sources, "shield") == _total(6), "run end: healing and shield equal the log's")
	var taken := 0
	var kills := 0
	var cards := 0
	var parts := 0
	for i in fixture.size():
		for unit: Dictionary in fixture[i]["units"]:
			taken += int(unit["taken"])
			kills += int(unit["kills"])
		cards += int(fixture[i]["cards"])
		parts += stats.fight_parts(i)["damage"]
	t.check(_sum(heroes, "taken") == taken and _sum(heroes, "kills") == kills, "run end: taken and kills equal the log's")
	var over := stats.overview()
	t.check(over["damage"] == damage and parts == damage and over["cards"] == cards and over["fights"] == fixture.size(), "run end: overview and fight parts add up")
	var types := 0
	for value: int in stats.type_totals().values():
		types += value
	t.check(types == damage, "run end: the type totals add up")


func _test_filters() -> void:
	var stats := RunStats.new(fixture)
	var all := stats.overview()
	stats.world = 3
	t.check(stats.shown().all(func(i: int) -> bool: return int(fixture[i]["act"]) == 3) and not stats.shown().is_empty(), "run end: world filter")
	stats.reset()
	stats.toggle_kind(0)
	stats.toggle_kind(1)
	t.check(stats.shown().all(func(i: int) -> bool: return int(fixture[i]["kind"]) == 2) and not stats.is_default(), "run end: fight kind filter")
	stats.reset()
	var shields := _sum(stats.hero_rows(), "shield")
	var physical: int = stats.type_totals()[&"physical"]
	stats.toggle_type(&"physical")
	t.check(stats.overview()["damage"] == all["damage"] - physical and _sum(stats.hero_rows(), "shield") == shields, "run end: the type filter changes damage only")
	t.check(stats.type_totals()[&"physical"] == physical, "run end: a switched off type keeps its total")
	stats.reset()
	t.check(stats.is_default() and stats.overview()["damage"] == all["damage"], "run end: reset")
	# The fixture is a run of three worlds: what is past the last world counts as Eternal.
	t.check(stats.has_eternal() == (RunStats.worlds() < 3) and not stats.has_group(&"recipe"), "run end: no recipes in the fixture")
	var eternal: Array = fixture.filter(func(f: Dictionary) -> bool: return int(f["act"]) <= RunStats.worlds()).duplicate(true)
	eternal[0]["act"] = 5
	eternal[0]["sources"].append(["you", "recipe", "x", "Secret", {"fire": 10}, 0, 0, 1])
	eternal[0]["sources"].append(["you", "newkind", "y", "Strange", {"fire": 10}, 0, 0, 1])
	var more := RunStats.new(eternal)
	more.world = RunStats.eternal()
	t.check(more.has_eternal() and more.shown().size() == 1, "run end: Eternal world")
	more.group = &"other"
	t.check(more.has_group(&"recipe") and more.source_rows().any(func(r: Dictionary) -> bool: return r["kind"] == &"newkind"), "run end: an unknown kind is Other")
	for id: StringName in t.lib.recipes:
		if (t.lib.recipes[id] as RecipeData).is_boost():
			continue # An upgrade page never brews.
		var icon := SourceIcon.find(&"recipe", id, t.lib)
		t.check(icon != null, "run end: recipe %s has an icon" % id)
		if icon != null:
			icon.free()


func _test_sorting_and_owner() -> void:
	var stats := RunStats.new(fixture)
	for key: StringName in [&"damage", &"per_second", &"taken", &"shield", &"healing", &"kills"]:
		var rows := stats.hero_rows(key)
		var sorted := true
		for i in rows.size() - 1:
			sorted = sorted and rows[i][String(key)] >= rows[i + 1][String(key)]
		t.check(sorted, "run end: heroes sorted by %s" % key)
	var uses := stats.source_rows(&"uses")
	t.check(uses[0]["uses"] >= uses[-1]["uses"], "run end: sources sorted by uses")
	stats.owner = &"you"
	var own := stats.source_rows()
	var you: Dictionary = stats.hero_rows().filter(func(r: Dictionary) -> bool: return r["id"] == &"you")[0]
	t.check(own.all(func(r: Dictionary) -> bool: return r["hero"] == &"you") and _sum(own, "damage") == you["damage"], "run end: owner filter")
	stats.group = &"spell"
	t.check(not stats.source_rows().is_empty() and stats.source_rows().all(func(r: Dictionary) -> bool: return r["kind"] == &"spell"), "run end: group filter")
	t.check(stats.source_rows(&"damage", false).size() > own.size(), "run end: the overview ignores owner and group")


func _test_empty() -> void:
	var stats := RunStats.new([])
	t.check(stats.shown().is_empty() and stats.hero_rows().is_empty() and stats.source_rows().is_empty() and stats.overview()["damage"] == 0, "run end: empty log")


func _test_short_numbers() -> void:
	for pair: Array in [[9377, "9,377"], [712000, "712K"], [8460000, "8.46M"], [20800000, "20.8M"], [0, "0"]]:
		t.check(RunStats.short(pair[0]) == pair[1], "run end: %d reads %s" % [pair[0], RunStats.short(pair[0])])


func _press(screen: Node, node_name: String) -> void:
	(screen.find_child(node_name, true, false) as Button).pressed.emit()


func _test_screen() -> void:
	var db: Node = t.root.get_node("CardDB")
	if db.library.encounters.is_empty():
		db.reload()
	var state: Node = t.root.get_node("RunState")
	state.start_run(t.lib.classes[&"warrior"], 7)
	var view_script: GDScript = load("res://scripts/ui/run_end_view.gd")
	var screen: Control = view_script.new().setup(fixture)
	t.root.add_child(screen)
	await t.process_frame
	t.check(screen.find_child("NewRun", true, false) != null and screen.find_child("MainMenu", true, false) != null, "run end: buttons")
	t.check(screen.find_child("BestHero", true, false) != null, "run end: overview")
	for node_name: String in ["Tab_Heroes", "Tab_Cards & skills", "Tab_Fights", "Tab_Overview"]:
		var tab := screen.find_children("Tab_*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == node_name.trim_prefix("Tab_"))
		(tab[0] as Button).pressed.emit()
		await t.process_frame
		t.check(screen.find_child("Nothing", true, false) == null, "run end: %s has content" % node_name)
	screen.turn(1)
	_press(screen, "Sort_taken")
	t.check(screen.hero_sort == &"taken", "run end: a column head sorts")
	_press(screen, "Hero_you")
	t.check(screen.tab == 2 and screen.stats.owner == &"you", "run end: a hero opens its cards")
	screen.turn(1)
	_press(screen, "Fight_2")
	t.check(screen.fight == 2, "run end: a column shows its fight")
	_press(screen, "By_type")
	_press(screen, "Amount")
	_press(screen, "Type_physical")
	_press(screen, "World_2")
	t.check(not screen.by_hero and not screen.share and not screen.stats.types.has(&"physical") and screen.stats.world == 2, "run end: filters and choices")
	_press(screen, "Reset")
	t.check(screen.stats.is_default(), "run end: the reset button")
	for kind in 3:
		_press(screen, "Kind_%d" % kind)
	for i in 4:
		screen.turn(1)
		t.check(screen.find_child("Nothing", true, false) != null, "run end: tab %d with nothing shown" % screen.tab)
	screen.free()

	var view_cause := view_script.lost_cause as String
	view_script.lost_cause = "Out of time"
	var lost: Array = fixture.slice(0, 2).duplicate(true)
	lost[1]["won"] = false
	var out: Control = view_script.new().setup(lost)
	t.root.add_child(out)
	t.check(out.find_child("Cause", true, false) != null, "run end: a timed out run names the cause")
	out.free()
	view_script.lost_cause = view_cause

	# Unknown ids get a neutral picture; no fights gives a short line without tabs.
	var odd: Array = fixture.slice(0, 2).duplicate(true)
	odd[0]["units"][0]["id"] = "gone_hero"
	odd[0]["sources"].append(["gone_hero", "spell", "gone_card", "Gone", {"fire": 5}, 0, 0, 1])
	var strange: Control = view_script.new().setup(odd)
	t.root.add_child(strange)
	for i in 4:
		strange.turn(1)
	t.check(strange.stats.roster().has(&"gone_hero"), "run end: unknown ids open")
	strange.free()
	var empty: Control = view_script.new().setup([])
	t.root.add_child(empty)
	t.check(empty.find_child("NoFights", true, false) != null and empty.find_children("Tab_*", "", true, false).is_empty()
		and empty.find_child("NewRun", true, false) != null, "run end: empty log screen")
	empty.free()
