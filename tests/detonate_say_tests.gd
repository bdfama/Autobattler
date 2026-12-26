extends RefCounted
## HaloWisp on a Detonate (scripts/ui/fx/detonate_say_fx.gd, scripts/ui/detonate_facts.gd): the facts
## from the events, full until shown three times then short, every line fits.
## UI scripts need the autoloads, so they are loaded, not named by class.

var t ## The test run.
var say: GDScript
var facts: GDScript
var lines: GDScript


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	say = load("res://scripts/ui/fx/detonate_say_fx.gd")
	facts = load("res://scripts/ui/detonate_facts.gd")
	lines = load("res://scripts/ui/detonate_lines.gd")
	_test_facts()
	_test_when()
	_test_lines_fit()
	await _test_screen()


func _blow(used: float) -> Array[Dictionary]:
	return [{"type": "spell", "name": "Boom", "card_id": "x"},
		{"type": "damage", "target": "foe", "amount": 30},
		{"type": "damage", "target": "friend", "amount": 7},
		{"type": "lose_hp", "target": "foe", "amount": 5},
		{"type": "mult", "value": 1.0, "gain": 1.0 - used, "id": &"detonate"},
		{"type": "damage", "target": "foe", "amount": 100}]


func _test_facts() -> void:
	var events := _blow(3.2)
	var is_enemy := func(id: String) -> bool: return id == "foe"
	var end: int = facts.end_of(events, 0)
	t.check(end == 4, "the Detonate ends at its mult event")
	t.check(facts.damage(events, 0, end, is_enemy) == 35, "damage and lose_hp on enemies only, up to there")
	var mult: Dictionary = facts.mult_of(events[end], 1.0)
	t.check(is_equal_approx(mult["mult"], 3.2) and mult["over"], "the Mult that was used, and it went back")
	var kept: Array[Dictionary] = [{"type": "relic", "id": &"endless_fuse"}]
	mult = facts.mult_of(kept[facts.end_of(kept, 0)], 4.0)
	t.check(mult["mult"] == 4.0 and not mult["over"], "Endless Fuse keeps it")
	t.check(facts.end_of(_blow(2.0).slice(0, 4), 0) == -1, "no Detonate, no end")


func _facts(damage: int, mult: float = 3.0, over: bool = true) -> Dictionary:
	return {"damage": damage, "mult": mult, "over": over, "what": ""}


func _test_when() -> void:
	say.reset()
	var last := ""
	for i in 3:
		t.check(say.choose(7, 1, _facts(100), 2.0).get("full", false), "full while it was not shown (%d)" % i)
	for i in 3:
		var said: Dictionary = say.choose(7, 1, _facts(100 - i), 2.0)
		say.told(said.get("full", false))
		t.check(said.get("full", false) and said["line"] != last, "the first three are full (%d)" % i)
		t.check(said["line"].ends_with(lines.OVER), "and tell that it starts over: %s" % said["line"])
		last = said["line"]
	t.check(say.choose(7, 1, _facts(90), 2.0).is_empty(), "then quiet for a smaller one")
	var best: Dictionary = say.choose(7, 1, _facts(200), 2.0)
	t.check(not best.get("full", true), "short for a new best")
	t.check(not say.choose(7, 2, _facts(1), 2.0).get("full", true), "short for the first of a fight")
	t.check(say.choose(7, 2, _facts(0), 2.0).is_empty(), "nothing when all was blocked")
	var empty: Dictionary = say.choose(8, 4, _facts(10, 1.0, false), 2.0)
	t.check(empty["full"] and lines.EMPTY.has(empty["line"]), "x1 gets a teasing line: %s" % empty.get("line"))
	say.told(true)
	for i in 2:
		var kept: Dictionary = say.choose(8, 4, _facts(20, 3.0, false), 2.0)
		say.told(true)
		t.check(kept["full"] and not kept["line"].contains("starts over"), "Endless Fuse never starts over")
	t.check(not say.choose(8, 5, _facts(20), 2.0).get("full", true), "the x1 line was one of the three")


func _test_lines_fit() -> void:
	var worst := {"damage": 1200000, "mult": 12.5, "over": true, "what": ""}
	var all: Array = [[true, 3.0, ""], [true, 3.0, "Healing"], [true, 1.0, ""], [false, 3.0, ""]]
	for kind: Array in all:
		for text: String in say.texts(kind[0], kind[1], kind[2]):
			worst["what"] = kind[2]
			var line: String = say.filled(text, worst, 2.0)
			t.check(not line.contains("{"), "all filled in: %s" % line)
			t.check(say.rows_of(line).size() <= (3 if kind[0] else 1), "fits: %s" % line)
			t.check(Rect2(0, 0, 1280, 720).encloses(say.line_rect(line)), "on screen: %s" % line)
			if text.begins_with("{what}"):
				t.check(line.begins_with(kind[2]), "keeps its capital: %s" % line)


func _test_screen() -> void:
	say.reset()
	var run: Node = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	var screen: Control = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen._start_fight()
	screen.set_process(false)
	var sim: BattleSim = screen.sim
	var play: RefCounted = load("res://scripts/screens/battle_playback.gd").new(screen)
	var finish: RefCounted = load("res://scripts/screens/battle_finish.gd").new(screen)
	sim.take_events()
	var card := CardInstance.new(t.root.get_node("CardDB").get_card(&"burn_it_down"))
	t.check(facts.what_of(card.data) == "Burn", "Burn It Down counts Burn")
	for foe in sim.living(BattleSim.Team.ENEMY):
		foe.max_hp = 100000
		foe.hp = 100000
		foe.statuses[BattleUnit.Status.BURN] = 20
		foe.block = 0
	sim.mult.add(2.0, &"cards")
	sim.take_events()
	t.check(sim.play_spell(card), "the card is played")
	var events := sim.take_events()
	t.check(facts.end_of(events, 0) > 0, "a real Detonate card ends the Mult")
	play._apply_events(events.duplicate(), false)
	t.check(_of(screen).is_empty(), "none in a skipped fight")
	var stage: Node = screen.find_child("WispStage", false, false)
	stage.set_process(false)
	screen._brew_events = true
	for i in events.size():
		say.hear(screen, events, i)
	t.check(not finish.wisp_speaks(), "nothing in a recipe")
	screen._brew_events = false
	for i in events.size():
		say.hear(screen, events, i)
	screen._fx_hold = false # The spell of the skipped batch above is still in the air.
	screen._number_left = 0.0
	for child in screen._fx.get_children():
		child.free()
	stage.advance(0.05)
	var shown := _of(screen)
	t.check(shown.size() == 1 and shown[0].full, "HaloWisp tells what it did")
	if shown.size() == 1:
		t.check(shown[0].line.contains("x3.0") or shown[0].line.contains("x6.0"), "with its Mult: %s" % shown[0].line)
		t.check(shown[0].mouse_filter == Control.MOUSE_FILTER_IGNORE, "the mouse goes through")
	t.check(finish.wisp_speaks(), "the Victory screen waits for him")
	screen.free()
	run.deck.clear()
	await _test_hero_skill()


## A hero skill ends the Mult when it is played and hits when it is cast, in a later batch.
func _test_hero_skill() -> void:
	say.reset()
	var screen: Control = await t._battle_screen(0, {}) # A new fight has its own one appearance.
	screen._start_fight()
	screen.set_process(false)
	var stage: Node = screen.find_child("WispStage", false, false)
	stage.set_process(false)
	var foe: String = screen.sim.living(BattleSim.Team.ENEMY)[0].id
	var played: Array[Dictionary] = [{"type": "skill_queued", "unit": "ally"},
		{"type": "mult", "value": 1.0, "gain": -1.5, "id": &"detonate"}]
	for i in played.size():
		say.hear(screen, played, i)
	t.check(_of(screen).is_empty(), "nothing before the hit")
	var cast: Array[Dictionary] = [{"type": "skill", "unit": "ally"},
		{"type": "damage", "target": foe, "amount": 60}, {"type": "attack", "unit": "other"},
		{"type": "damage", "target": foe, "amount": 9}]
	say.hear(screen, cast, 0)
	stage.advance(0.05)
	var shown := _of(screen)
	t.check(shown.size() == 1 and shown[0].line.contains("60") and shown[0].line.contains("x2.5"),
		"the cast of a hero skill is told, without what came after")
	screen.free()
	t._fresh_run().deck.clear()


func _of(screen: Control) -> Array[Node]:
	return screen.find_children("DetonateSayFx*", "", false, false)
