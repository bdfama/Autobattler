extends RefCounted
## What your side loses this turn on screen (HeroLoss): the tag and blinking bar of a hero, the faces in the
## enemy list, the list of the details and the words of a fallen hero. Part of tests/run_tests.gd; UI scripts
## need the autoloads, so they are loaded, not named by class.

var t


func _init(tests) -> void:
	t = tests


func run() -> void:
	print("Hero loss UI")
	_test_words()
	await _test_screen()


func _test_words() -> void:
	var loss: GDScript = load("res://scripts/ui/hero_loss.gd")
	var hit := {"total": 24, "falls": false, "sources": [{"unit": "e", "name": "Attack", "kind": &"attack", "hits": 2, "damage": 24}]}
	var tag: Array = loss.tag_of(hit, {"count": 1, "damage": 9, "stopped": 0})
	t.check(tag.size() == 1 and tag[0]["icon"] == "sword" and tag[0]["text"] == "-24", "one tag with the whole loss: %s" % [tag])
	hit["falls"] = true
	tag = loss.tag_of(hit, {})
	t.check(tag.size() == 1 and tag[0]["icon"] == "boss" and tag[0]["text"] == "Falls" and tag[0]["alarm"], "a red tag when it falls")
	hit["sources"].append({"unit": "e", "name": "Magma Slam", "kind": &"skill", "hits": 1, "damage": 90})
	t.check(loss.tag_of(hit, {})[0]["text"] == "Falls: Magma Slam", "one big blow is named")
	tag = loss.tag_of({}, {"count": 1, "damage": 5, "stopped": 0})
	t.check(tag.size() == 1 and tag[0]["icon"] == "block", "Shield takes it all: a shield, no number")
	var shows: GDScript = load("res://scripts/ui/fallen_show.gd")
	var event := {"by": "Slime", "cause": "Attack", "amount": 24}
	t.check(shows.line_of(event) == "Killed by Slime: Attack (24)", "the words say who, what and how much")


func _test_screen() -> void:
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen._start_fight()
	screen.set_process(false)
	var sim: BattleSim = screen.sim
	var hero: BattleUnit = sim.living(BattleSim.Team.PLAYER)[0]
	sim.marks.marked.clear()
	# One that goes for heroes, not for David.
	var foe: BattleUnit = sim.living(BattleSim.Team.ENEMY).filter(func(u: BattleUnit) -> bool: return u.data.hunt == 0)[0]
	hero.cell = Vector2i(1, 4)
	hero.block = 0
	hero.shield = 0
	foe.cell = Vector2i(1, 3)
	for other: BattleUnit in sim.living(BattleSim.Team.ENEMY):
		other.stun_ticks = 0 if other == foe else sim.turn_ticks()
	screen._process(0.0)
	screen._look._show_intents()
	var entry: Dictionary = TurnForecast.of(sim).get(hero.id, {})
	var token: Control = screen._tokens[hero.id]
	t.check(entry["total"] > 0, "the enemy next to the hero hits it")
	t.check(token.loss() == entry["total"] and token.find_child("LossCut", true, false).visible, "the lost part of its bar is cut")
	t.check(token.intent_parts().size() == 1 and token.intent_parts()[0]["text"] == "-%s" % UiKit.number(entry["total"]), "one tag with it")
	var tile: Control = screen._foe_list.tile_of(foe.id)
	t.check(tile.aims == [hero.id] and tile.aim_faces().size() == 1, "the tile shows whom it hits")
	screen._team.open(hero.card, hero)
	var list: Control = screen._team.details.find_child("ThisTurn", true, false)
	t.check(list != null and list.find_child("Total", true, false).text == "Loses %s HP" % UiKit.number(entry["total"]), "the details list it")

	hero.hp = 1
	screen._look._show_intents()
	t.check(token.intent_parts()[0]["text"] == "Falls", "it can fall")
	list = screen._team.details.find_child("ThisTurn", true, false)
	t.check(list != null and list.find_child("Total", true, false).text == "Falls this turn", "and the details follow")

	sim.planning = false
	screen._look._show_intents()
	t.check(token.loss() == 0 and token.intent_parts().is_empty() and tile.aims.is_empty()
		and screen._team.details.find_child("ThisTurn", true, false) == null, "nothing while the turn runs")
	screen.queue_free()
	await t.process_frame
