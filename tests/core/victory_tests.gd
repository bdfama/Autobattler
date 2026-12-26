extends RefCounted
## Fight stats and the victory screen. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_fight_stats() -> void:
	for id: StringName in t.lib.encounters:
		var hero := t._hero("thorn_archer", Vector2i(3, 8), 3)
		hero["card"].items.append(CardInstance.new(t.card("venom_edge")))
		hero["card"].items.append(CardInstance.new(t.card("fire_nova")))
		var sim := t._sim([t._hero("ember_knight", Vector2i(3, 5)), hero], String(id), 5)
		sim.start()
		sim.add_status(sim.commander, BattleUnit.Status.THORNS, 3)
		# Enemy HP + block lost, read from the events (amounts clamped to the HP left).
		var left := {}
		for unit in sim.units:
			left[unit.id] = unit.hp
		var lost := 0
		var world_ended := 0
		var spells := 0
		while not sim.finished:
			var events := t.step(sim)
			if sim.tick % 40 == 0 and spells < 4:
				spells += 1
				sim.play_spell(CardInstance.new(t.card("fireball")))
				events.append_array(sim.take_events())
			for event in events:
				if event["type"] == "trick" and event["step"] == &"bomb":
					left[event["target"]] = event["hp"]
				if event["type"] == "called":
					for called: String in event["units"]:
						left[called] = sim.find_unit(called).max_hp
				if event["type"] in ["damage", "lose_hp", "heal"]:
					var target: String = event["target"]
					if not target.begins_with("enemy"):
						continue
					if event.get("cause", "") == "WISPHALO": # Nobody's damage, nobody's kill.
						world_ended += int(event["hp"] == 0)
					elif event["type"] != "heal":
						lost += left[target] - event["hp"] + event.get("blocked", 0) + event.get("shielded", 0)
					left[target] = event["hp"]
		var rows := sim.team_stats()
		var total := 0
		var kills := 0
		for i in rows.size():
			total += rows[i]["damage"]
			kills += rows[i]["kills"]
			var typed := 0
			for type: StringName in rows[i]["by_type"]:
				t.check(BattleSim.DAMAGE_TYPES.has(type), "%s: known damage type %s" % [id, type])
				typed += rows[i]["by_type"][type]
			t.check(typed == rows[i]["damage"], "%s: damage per type adds up" % id)
			t.check(i == 0 or rows[i - 1]["damage"] >= rows[i]["damage"], "%s: stats sorted by damage" % id)
		var dead := sim.units.filter(func(u: BattleUnit) -> bool:
			return u.team == BattleSim.Team.ENEMY and not u.is_alive() and left[u.id] <= 0).size() # A bomb that went off was not killed.
		t.check(total == lost and total > 0, "%s: damage stats %d match enemy losses %d" % [id, total, lost])
		t.check(kills == dead - world_ended, "%s: kills %d match dead enemies %d" % [id, kills, dead])
		t.check(rows.size() == 3, "stats cover both heroes and You")

	# Damage over time goes to whoever applied it, with no overkill.
	var sim := t._sim([t._hero("ember_knight", Vector2i(3, 9))], "slimes")
	var slime := sim.units[1]
	slime.hp = 2
	sim.play_spell(CardInstance.new(t.card("fireball")))
	t.check(sim.commander.stats["damage"] > 0, "spell damage goes to You")
	t.check(sim.commander.stats["by_type"].get(&"fire", 0) == sim.commander.stats["damage"], "Fireball counts as fire damage")
	var burner := sim.units[0]
	var other := sim.units[2]
	other.hp = 3
	sim._caster = burner
	sim.add_status(other, BattleUnit.Status.BURN, 9)
	sim._caster = null
	sim._turn_statuses(other)
	t.check(burner.stats["damage"] == 3 and burner.stats["kills"] == 1, "burn credits its applier without overkill")


func test_source_stats() -> void:
	var seed_value := 0
	for id: StringName in t.lib.encounters:
		seed_value += 1
		var sim := t._source_fight(String(id), seed_value)
		var rows := sim.source_stats()
		for key: String in ["damage", "healing", "shield"]:
			var by_unit := 0
			for row in sim.team_stats():
				by_unit += row[key]
			var by_source := 0
			for row in rows:
				by_source += row[key]
			t.check(by_unit == by_source, "%s: source %s %d matches unit totals %d" % [id, key, by_source, by_unit])
		for i in rows.size():
			var row := rows[i]
			var typed := 0
			for type: StringName in row["by_type"]:
				typed += row["by_type"][type]
			t.check(typed == row["damage"], "%s: %s damage per type adds up" % [id, row["name"]])
			t.check(row["strong"] + row["weak"] <= row["damage"], "%s: %s strong + weak within damage" % [id, row["name"]])
			t.check(i == 0 or rows[i - 1]["damage"] + rows[i - 1]["healing"] + rows[i - 1]["shield"]
				>= row["damage"] + row["healing"] + row["shield"], "%s: source stats sorted" % id)
		t.check(rows.any(func(r: Dictionary) -> bool: return r["kind"] == &"spell" and r["id"] == &"fireball"),
			"%s: played spell has a row" % id)
		t.check(rows.any(func(r: Dictionary) -> bool: return r["kind"] == &"skill"), "%s: equipped skill has a row" % id)
		t.check(_plain_rows(rows) == _plain_rows(t._source_fight(String(id), seed_value).source_stats()),
			"%s: same seed gives the same source stats" % id)

	# A skill that is never cast still has its row.
	var idle := t._hero("thorn_archer", Vector2i(3, 8))
	idle["card"].items.append(CardInstance.new(t.card("fire_nova")))
	var fresh := t._sim([idle], "slimes")
	var nova := fresh.source_stats().filter(func(r: Dictionary) -> bool: return r["id"] == &"fire_nova")
	t.check(nova.size() == 1 and nova[0]["uses"] == 0 and nova[0]["damage"] == 0, "uncast skill has a zero row")

	# Damage over time goes to the source that applied the status.
	for status: BattleUnit.Status in [BattleUnit.Status.BURN]:
		var sim := t._sim([], "slimes")
		sim.start()
		for unit in sim.units:
			unit.block = 0
		var effect := t.make_effect(ApplyStatusEffect.new(), {"status": status, "stacks": 4, "target": Effect.Target.ALL_ENEMIES})
		sim.play_spell(t._spell_of([effect]))
		_wait(sim, sim.turn_ticks())
		var spell := sim.source_stats().filter(func(r: Dictionary) -> bool: return r["kind"] == &"spell")
		t.check(spell.size() == 1 and spell[0]["damage"] > 0 and spell[0]["uses"] == 1,
			"%s is booked on the spell that applied it" % BattleUnit.STATUS_NAMES[status])


func _plain_rows(rows: Array[Dictionary]) -> Array:
	return rows.map(func(r: Dictionary) -> Array: return [r["kind"], r["id"], r["unit"].id, r["damage"], r["healing"],
		r["shield"], r["uses"], r["strong"], r["weak"], r["by_type"]])


## What the victory screen lists as working and not working.
func test_victory_judging() -> void:
	var judge: GDScript = load("res://scripts/ui/victory_judge.gd")
	var damage_spell := t.card("fireball")
	var buff_spell: CardData
	for data: CardData in t.lib.cards.values():
		if data.kind == CardData.Kind.SPELL and not data.effects.is_empty() and not judge.intends_numbers(data.effects):
			buff_spell = data
			break
	t.check(buff_spell != null and judge.intends_numbers(damage_spell.effects), "a damage spell and a buff spell exist")
	var row := func(kind: StringName, id: StringName, damage: int, weak: int = 0) -> Dictionary:
		return {"kind": kind, "id": id, "name": String(id), "unit": null, "damage": damage, "healing": 0, "shield": 0,
			"uses": 1, "strong": 0, "weak": weak, "by_type": {&"fire": damage}}
	var rows: Array[Dictionary] = [row.call(&"attack", &"", 100), row.call(&"spell", damage_spell.id, 0),
		row.call(&"spell", buff_spell.id, 0), row.call(&"other", &"", 0), row.call(&"reaction", &"x", 40, 30)]
	var bad: Array = judge.failed(rows, t.lib).map(func(e: Dictionary) -> Array: return [e["row"]["id"], e["resisted"]])
	t.check(bad == [[damage_spell.id, false], [&"x", true]], "only the empty damage spell and the resisted source are bad: %s" % [bad])
	var good: Array = judge.worked(rows, t.lib).map(func(r: Dictionary) -> StringName: return r["kind"])
	t.check(good == [&"attack"], "zeros and resisted rows are not listed as working: %s" % [good])
	t.check(judge.failed([row.call(&"attack", &"", 20), row.call(&"reaction", &"x", 90, 80)] as Array[Dictionary], t.lib).is_empty(),
		"a resisted source above the average still worked")
	var pool: Array = judge.pooled([row.call(&"attack", &"", 20), rows[4], row.call(&"attack", &"", 5), rows[4]] as Array[Dictionary])
	t.check(pool.size() == 2 and pool[0]["damage"] == 25 and pool[0]["by_type"][&"fire"] == 25 and pool[1]["damage"] == 80,
		"basic attacks share one row, and so does each reaction")
	t.check(judge.resisting(rows[4], [CardData.Element.FIRE], t.lib.rules) == CardData.Element.FIRE, "fire resists fire")


## The screen opens after every fight; OK pays the gold once and goes on.
func test_victory_screen() -> void:
	var bus := t.root.get_node("EventBus")
	for won: bool in [true, false]:
		var run := t._fresh_run()
		run.start_run(t.lib.classes[&"warrior"], 5)
		t.starters(run)
		for id: int in run.map.size():
			if run.map[id].type == MapNode.Type.FIGHT:
				run.current_node = id
				break
		run.board.clear()
		var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
		t.root.add_child(screen)
		await t.process_frame
		screen._start_fight()
		var seen: Array[String] = []
		var listen := func(screen_name: String) -> void: seen.append(screen_name)
		bus.screen_requested.connect(listen)
		var gold_before: int = run.gold
		screen._finish._end_battle({"winner": "player" if won else "enemies", "player_hp": run.hp if won else 0, "seconds": 3.0})
		screen._finish.skip_outro()
		var panel: Control = screen.get_node_or_null("VictoryPanel")
		t.check(panel != null, "the victory screen opens after a %s fight" % ("won" if won else "lost"))
		t.check(run.gold == gold_before and seen.is_empty(), "nothing is paid before OK")
		var reward: int = run.roll_battle_gold() + run.interest() + run.fast_gold(screen.sim.turn) if won else 0
		panel.confirm()
		panel.confirm()
		panel.confirm()
		t.check(run.gold == gold_before + reward and seen == (["rewards"] if won else ["result"]),
			"OK pays once and goes on: gold %d, %s" % [run.gold - gold_before, seen])
		bus.screen_requested.disconnect(listen)
		screen.free()


func _wait(sim: BattleSim, ticks: int) -> void:
	for i in ticks:
		t.step(sim)


func test_victory_interest() -> void:
	var script: GDScript = load("res://scripts/ui/victory_panel.gd")
	var save := t.root.get_node("SaveManager")
	var records: Dictionary = save.records.duplicate()
	var team: Array[Dictionary] = []
	var none: Array[Dictionary] = []
	for interest: int in [7, 0]:
		var panel: Control = script.new().setup(true, 20.0, 12, team, none, [], t.lib, 0, EncounterData.Kind.NORMAL, interest)
		t.root.add_child(panel)
		await t.process_frame
		panel.finish_count()
		var mark := panel.find_child("Interest", true, false)
		t.check((mark != null) == (interest > 0) and (panel.find_child("Ok", true, false) as Button).text.strip_edges() \
				.begins_with("+%d" % (12 + interest)), "victory total with %d interest" % interest)
		t.check(panel.find_child("ResultGold", true, false).find_child("Number", true, false).text == "12", "gold won stays fight gold")
		panel.free()
	save.records.clear()
	save.records.merge(records)


func test_victory_count() -> void:
	var save := t.root.get_node("SaveManager")
	var records: Dictionary = save.records.duplicate()
	save.records.clear()
	save.records.merge({"damage": 10, "mult": 250, "gold": 5})
	var script: GDScript = load("res://scripts/ui/victory_panel.gd")
	t.check(script.is_overkill(true, 7.0, EncounterData.Kind.NORMAL) and not script.is_overkill(true, 7.1, EncounterData.Kind.NORMAL)
			and script.is_overkill(true, 11.0, EncounterData.Kind.ELITE) and script.is_overkill(true, 14.0, EncounterData.Kind.BOSS)
			and not script.is_overkill(false, 1.0, EncounterData.Kind.BOSS), "overkill thresholds")
	var unit := t._sim([t._hero("ember_knight", Vector2i(3, 5))], String(t.lib.encounters.keys()[0])).units[0]
	var row := {"unit": unit, "name": "A", "damage": 120, "taken": 0, "healing": 0, "blocked": 0, "shield": 0,
		"kills": 0, "by_type": {}, "alive": true}
	var team: Array[Dictionary] = [row]
	var none: Array[Dictionary] = []
	var panel: Control = script.new().setup(true, 5.2, 12, team, none, [], t.lib, 7.0, EncounterData.Kind.NORMAL, 0,
		[{"id": &"cards", "op": &"add", "amount": 6.0, "count": 1}])
	var paid := [0]
	panel.confirmed.connect(func() -> void: paid[0] += 1)
	t.root.add_child(panel)
	await t.process_frame
	t.check(panel.counting() and save.records["damage"] == 120 and save.records["mult"] == 700 and save.records["gold"] == 12,
		"the records are stored once, when the screen opens")
	panel.confirm()
	t.check(not panel.counting() and paid[0] == 0 and not panel.get("_collecting"), "a press during the count only finishes it")
	var damage := panel.find_child("ResultDamage", true, false)
	t.check(damage.find_child("Number", true, false).text == "120" and damage.find_child("NewBest", true, false).visible
			and panel.find_child("ResultMult", true, false).find_child("NewBest", true, false).visible
			and panel.find_child("ResultMult", true, false).find_child("Number", true, false).text == "x7.0"
			and panel.find_child("ResultMult", true, false).tooltip_text.contains("Combo +6.0"), "final numbers and records")
	t.check(panel.find_child("Flames", true, false).visible and damage.tooltip_text == "Overkill: won in 5.2 s", "flames on a fast win")
	panel.confirm()
	panel.confirm()
	t.check(paid[0] == 1, "then OK takes the gold")
	panel.free()
	panel = script.new().setup(false, 5.0, 0, team, none, [], t.lib, 9.0)
	t.root.add_child(panel)
	await t.process_frame
	panel.finish_count()
	t.check(save.records["mult"] == 700 and panel.find_child("Flames", true, false) == null
			and not panel.find_child("ResultMult", true, false).find_child("NewBest", true, false).visible, "a lost fight sets no records")
	panel.free()
	save.records.clear()
	save.records.merge(records)
	save.save_game()


func test_victory_tabs() -> void:
	var save := t.root.get_node("SaveManager")
	var records: Dictionary = save.records.duplicate()
	var script: GDScript = load("res://scripts/ui/victory_panel.gd")
	var unit := t._sim([t._hero("ember_knight", Vector2i(3, 5))], String(t.lib.encounters.keys()[0])).units[0]
	var row := func(name: String, damage: int, taken: int, blocked: int, shield: int, healing: int) -> Dictionary:
		return {"unit": unit, "name": name, "damage": damage, "taken": taken, "healing": healing, "blocked": blocked,
			"shield": shield, "kills": 1, "by_type": {&"physical": damage}, "alive": true}
	var team: Array[Dictionary] = [row.call("Hitter", 90, 10, 0, 0, 0), row.call("Tank", 20, 80, 30, 12, 5)]
	var none: Array[Dictionary] = []
	var panel: Control = script.new().setup(true, 20.0, 12, team, none, [], t.lib)
	t.root.add_child(panel)
	await t.process_frame
	var name_of := func(node: String) -> String: return (panel.find_child(node, true, false).find_child("Name", true, false) as Label).text
	t.check(panel.tab == 0 and name_of.call("Team0") == "Hitter" and panel.find_child("Team0", true, false).find_child("Best", true, false) != null
			and panel.find_child("Team1", true, false).find_child("Best", true, false) == null, "Damage is the first tab, the best on top")
	var press := func(code: Key) -> void:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = true
		t.root.push_input(key)
	press.call(KEY_E)
	t.check(panel.tab == 1 and panel.counting() and panel.find_child("Team0", true, false) == null, "E opens Defense, also during the count")
	var tank: Node = panel.find_child("Defense0", true, false)
	var values: Array = ["Taken", "Block", "Healed"].map(func(n: String) -> String: return tank.find_child(n, true, false).find_child("Value", true, false).text)
	t.check(name_of.call("Defense0") == "Tank" and values == ["80", "12", "5"] and tank.find_child("Best", true, false) != null,
		"Defense shows taken, shielded and healed, the most on top: %s" % [values])
	var parts: GDScript = load("res://scripts/ui/fight_stats_panel.gd")
	var bar = parts.DamageBar.new()
	bar.size = Vector2(200, 18)
	bar.most = 30000
	bar.segments.assign([{"type": &"fire", "value": 28400}, {"type": &"water", "value": 100}])
	t.check(bar._get_tooltip(Vector2(10, 5)) == "Fire: 28,400" and bar.numbers().is_empty(), "a bar part names itself; no numbers in the monitor")
	bar.show_numbers = true
	bar.reveal = 0.5
	t.check(bar.numbers().is_empty(), "no numbers while the bar fills")
	bar.reveal = 1.0
	t.check(bar.numbers().size() == 1 and bar.numbers()[0]["text"] == "28,400", "a number where it fits")
	bar.size.y = 14
	t.check(bar.numbers().is_empty(), "none in a low bar")
	bar.free()
	press.call(KEY_Q)
	press.call(KEY_Q)
	t.check(panel.tab == 2 and panel.find_child("Legend", true, false) != null, "Q turns round to Sources")
	panel.free()
	team.clear()
	for i in BattleSim.BOARD_WIDTH * (BattleSim.BOARD_HEIGHT - BattleSim.PLAYER_FIRST_ROW) + 1:
		team.append(row.call("Hero %d" % i, i, i, 0, 0, 0))
	for count: int in [team.size(), 13, 2]:
		panel = script.new().setup(true, 20.0, 12, team.slice(0, count), none, [], t.lib)
		t.root.add_child(panel)
		for which in 2:
			panel.show_tab(which)
			await t.process_frame
			var window: Rect2 = (panel.find_child("Window", true, false) as Control).get_global_rect()
			var rects: Array = []
			for i in count:
				rects.append((panel.find_child("%s%d" % [["Team", "Defense"][which], i], true, false) as Control).get_global_rect())
			var clear := window.size == Vector2(1160, 464)
			for i in count:
				clear = clear and window.encloses(rects[i])
				for j in i:
					clear = clear and not rects[i].intersects(rects[j])
			t.check(clear, "%d entries fit in the window on tab %d" % [count, which])
		panel.free()
	save.records.clear()
	save.records.merge(records)
	save.save_game()
