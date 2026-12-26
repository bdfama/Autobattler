extends RefCounted
## What the fusion skills of the second batch look like (FusionFx): their steps, the tokens
## they change and that nothing stays behind. Part of tests/run_tests.gd. UI scripts are loaded
## at run time and left untyped, they need the autoloads.

const STEPS := {
	"gloomorchid": ["bloom"], "lumenleaf": ["split"],
	"cryo_frame": ["thaw"], "stormpiercer": ["pull"], "bloom_engine": ["overheal"], "titan_relay": ["launch", "land"],
	"sporeveil": ["sprout"], "hellcoil": ["refuel", "cooldown"], "gravemind_unit": ["takeover", "release", "stun"], "voltstrider": ["blink", "home"],
}

var t ## The test run: check() and root.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	_test_steps()
	_test_tokens()
	await _test_revived_token()
	await _test_spirit_token()


func _stage() -> Array:
	var board = load("res://scripts/ui/board_view.gd").new()
	var tokens := {}
	var fx = load("res://scripts/ui/fusion_fx.gd").new().setup(board, tokens)
	t.root.add_child(board)
	t.root.add_child(fx)
	var cells := {"hero": Vector2i(3, 7), "foe": Vector2i(3, 2), "boss": Vector2i(4, 1)}
	for id: String in cells:
		var token = load("res://scripts/ui/unit_token.gd").new().setup(id, CardData.Element.FIRE, null, 1, id != "hero")
		board.add_token(token, cells[id])
		tokens[id] = token
	tokens["boss"].set_meta(&"boss", true)
	return [board, fx, tokens]


func _cast(fx, id: String, seconds: float, targets: Array = ["foe"]) -> void:
	fx.handle({"type": "fusion", "unit": "hero", "id": id, "name": id, "element": CardData.Element.FIRE,
		"part_element": CardData.Element.WATER, "targets": targets, "cells": [Vector2i(3, 2)], "seconds": seconds})


func _step(fx, id: String, step: String, targets: Array = ["foe"]) -> void:
	fx.handle({"type": "fusion_step", "unit": "hero", "id": id, "step": step, "targets": targets,
		"cells": [Vector2i(3, 2), Vector2i(3, 3)]})


func _test_steps() -> void:
	var stage := _stage()
	var fx = stage[1]
	for id: String in STEPS:
		_cast(fx, id, 2.0)
		for step: String in STEPS[id]:
			_step(fx, id, step)
		_step(fx, id, "no_such_step", [])
		fx.handle({"type": "fusion_step", "unit": "gone", "id": id, "step": STEPS[id][0], "targets": [], "cells": []})
		for i in 40:
			fx.advance(0.1)
		fx.handle({"type": "fusion_end", "unit": "hero", "id": id})
		for i in 30:
			fx.advance(0.1)
		t.check(not fx.busy(), "%s: its steps leave nothing behind" % id)
	_step(fx, "no_such_skill", "wave")
	_cast(fx, "no_such_skill", 0.0)
	fx.advance(5.0)
	t.check(not fx.busy(), "unknown skills and steps do nothing lasting")
	stage[0].free()
	fx.free()


func _test_tokens() -> void:
	var stage := _stage()
	var fx = stage[1]
	var tokens: Dictionary = stage[2]
	var foe = tokens["foe"]
	var own_color := Color("7fd69c")

	_cast(fx, "gravemind_unit", 5.0)
	_step(fx, "gravemind_unit", "takeover")
	t.check(foe._hp_bar.color == own_color, "a taken over enemy wears your health bar")
	_step(fx, "gravemind_unit", "release")
	t.check(foe._hp_bar.color != own_color, "and changes back on release")
	_step(fx, "gravemind_unit", "takeover")
	fx.clear()
	t.check(foe._hp_bar.color != own_color and not fx.busy(), "also when the fight ends first")

	var hero = tokens["hero"]
	_step(fx, "titan_relay", "launch", ["hero"])
	t.check(not hero.visible, "the titan leaves its cell")
	_step(fx, "titan_relay", "land")
	fx.advance(0.2)
	t.check(not hero.visible, "it is still in the air")
	fx.advance(0.6)
	t.check(hero.visible, "and lands")
	_step(fx, "titan_relay", "launch", ["hero"])
	fx.clear()
	t.check(hero.visible, "a cleared fight gives the titan back")

	_cast(fx, "cryo_frame", 2.0, ["foe", "boss"])
	fx.advance(1.2)
	t.check(fx._sets[1]._frozen.has("foe") and not fx._sets[1]._frozen.has("boss"), "ice lasts, shorter on a boss")
	_step(fx, "cryo_frame", "thaw")
	t.check(fx._sets[1]._frozen.is_empty(), "thawed")
	fx.handle({"type": "fusion_end", "unit": "hero", "id": "cryo_frame"})

	_cast(fx, "lumenleaf", 0.0, ["hero"])
	fx.advance(5.0)
	t.check(fx.busy(), "a split hero keeps its mark until it casts")
	_step(fx, "lumenleaf", "split", ["hero"])
	fx.advance(5.0)
	t.check(not fx.busy(), "and loses it then")
	stage[0].free()
	fx.free()


## A hero that is brought back has its token again.
func _test_revived_token() -> void:
	var run = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	var hero := CardInstance.new(t.card("aegis_01"), 1)
	run.deck.append(hero)
	run.board.clear()
	run.board[Vector2i(3, 7)] = hero
	var screen = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	screen._start_fight()
	screen.set_process(false)
	var unit: BattleUnit = screen.sim.units[0]
	var token = screen._tokens[unit.id]
	screen._play._apply_events([{"type": "died", "unit": unit.id}] as Array[Dictionary])
	await t.create_timer(0.5).timeout
	t.check(token.modulate.a < 0.1, "a fallen hero fades")
	screen._play._apply_events([{"type": "revived", "unit": unit.id, "cell": unit.cell, "hp": 30}] as Array[Dictionary])
	await t.create_timer(0.5).timeout
	t.check(token.visible and token.modulate.a > 0.9, "and its token comes back")
	screen.free()


## Spirit Kin: a returned enemy gets a token of its own; events around it never break.
func _test_spirit_token() -> void:
	var run = t._fresh_run()
	run.start_run(t.lib.classes[&"warrior"], 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	var hero := CardInstance.new(t.card("sporeveil"), 1)
	run.deck.append(hero)
	run.board.clear()
	run.board[Vector2i(3, 7)] = hero
	var screen = load("res://scenes/screens/battle.tscn").instantiate()
	t.root.add_child(screen)
	screen._start_fight()
	screen.set_process(false)
	var sim: BattleSim = screen.sim
	sim.take_events()
	sim.fusion_rules = FusionRules.new() # Only there with a merged hero.
	var spirit: BattleUnit = sim.fusion_rules.summon(sim, "Spirit", CardData.Element.EARTH, Vector2(3, 5), 30, 5)
	# The forecast plays the turn, so it can attack: it needs an owner like every real summon.
	spirit.flags["cast"] = {"unit": sim.units[0], "magic": false, "source": FightSources.source(&"spell", &"test", "Test", sim.units[0])}
	var id := spirit.id
	var early: Array[Dictionary] = [{"type": "move", "unit": id, "cell": spirit.cell}, {"type": "attack", "unit": id, "target": id},
		{"type": "damage", "source": id, "target": id, "amount": 1, "hp": 29}, {"type": "died", "unit": id}]
	screen._play._apply_events(early)
	t.check(not screen._tokens.has(id), "events before its token do nothing")
	var sprout := {"type": "fusion_step", "unit": sim.units[0].id, "id": "sporeveil", "step": "sprout",
		"targets": [id], "cells": [spirit.cell]}
	screen._play._apply_events([sprout, sprout] as Array[Dictionary])
	var token = screen._tokens.get(id)
	t.check(token != null and token.cell == spirit.cell and token.get_parent() == screen._board, "a spirit gets a token")
	t.check(screen._board._tokens().filter(func(other) -> bool: return other.unit_id == id).size() == 1, "only one")
	sim.place_unit(spirit, spirit.cell + Vector2i(0, -1))
	sim.lose_hp(spirit, 15, "Burn")
	screen._play._apply_events(sim.take_events())
	t.check(token.cell == spirit.cell and is_equal_approx(token._hp_bar.size.x, token.BAR_WIDTH * 0.5), "it walks and is hurt")
	sim.lose_hp(spirit, 999, "Burn")
	screen._play._apply_events(sim.take_events())
	await t.create_timer(0.5).timeout
	t.check(token.modulate.a < 0.1, "and disappears when it dies")
	screen._play._apply_events(early)
	screen.free()
