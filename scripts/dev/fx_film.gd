extends SceneTree
## Pictures of the fight effects in the real battle screen, to judge them and for before and after.
## Each effect gives one strip of four moments, <OUT>/<id with _ for />.png. Run with a screen (xvfb-run):
##   OUT=/tmp/fx ONLY=skill/ godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##       --fixed-fps 24 -s scripts/dev/fx_film.gd
## The UI scripts are loaded at run time and left untyped, they need the autoloads.
## ONLY = the start of the ids in data/effects.json (several with a comma); empty = all it can play.

const PLAYABLE: Array[String] = ["spell/", "player_skill/", "skill/", "recipe/", "fusion/", "bond/", "ability/"]
const MOMENTS: Array[int] = [5, 11, 18, 27] ## Frames after the start.
const RECIPE_MOMENTS: Array[int] = [14, 21, 28, 36] ## A recipe builds up first.
const FRAMES := 60 ## Until the next effect starts.
const PART := Rect2i(330, 60, 800, 560)
const SHOWN := Vector2i(400, 280)
const FRIENDS: Array[String] = ["bloom_engine", "tidebloom", "lumenleaf", "mosswarden", "pyroclast", "nullwing", "solpetal", "aegis_01"]
## The steps of a fusion skill after its cast, for the ones that show most of it there.
const STEPS := {
	"tidebloom": ["wave"], "nightivy": ["arrow"], "gloomorchid": ["bloom"], "lumenleaf": ["split"],
	"stormpiercer": ["pull"], "titan_relay": ["launch", "land"], "sporeveil": ["sprout"],
	"hellcoil": ["refuel"], "gravemind_unit": ["takeover"], "voltstrider": ["blink"], "bloom_engine": ["overheal"],
}

var _screen: Control
var _kit: GDScript
var _list: RefCounted ## FxList
var _mine: Array[String] = []
var _foes: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var out := OS.get_environment("OUT") if OS.has_environment("OUT") else "/tmp/fx"
	DirAccess.make_dir_recursive_absolute(out)
	var starts := OS.get_environment("ONLY").split(",", false)
	_kit = load("res://scripts/ui/ui_kit.gd")
	await _open_fight()
	_list = load("res://scripts/dev/fx_list.gd").new(root.get_node("CardDB").library)
	for id: String in _list.expected():
		if not PLAYABLE.any(func(p: String) -> bool: return id.begins_with(p)):
			continue
		if starts.is_empty() or Array(starts).any(func(s: String) -> bool: return id.begins_with(s)):
			await _film(id, out)
	quit()


func _open_fight() -> void:
	var run := root.get_node("RunState")
	var db := root.get_node("CardDB")
	run.start_run(db.get_class_data(&"warrior"), 5)
	for id: int in run.map.size():
		if run.map[id].type == MapNode.Type.FIGHT:
			run.current_node = id
			break
	run.board.clear()
	var cells: Array[Vector2i] = [Vector2i(3, 6), Vector2i(1, 7), Vector2i(5, 7)]
	var heroes: Array[StringName] = [&"aegis_01", &"tidebloom", &"stormpiercer"]
	for i in heroes.size():
		var card := CardInstance.new(db.get_card(heroes[i]))
		run.deck.append(card)
		run.board[cells[i]] = card
	_screen = load("res://scenes/screens/battle.tscn").instantiate()
	root.add_child(_screen)
	await process_frame
	_screen._start_fight() # It waits for the first turn, so only the effect moves.
	for id: String in _screen._tokens:
		(_foes if _screen._tokens[id].is_enemy() else _mine).append(id)
	for i in 40:
		await process_frame


func _film(id: String, out: String) -> void:
	var strip := Image.create(SHOWN.x * MOMENTS.size(), SHOWN.y, false, Image.FORMAT_RGB8)
	var moments := RECIPE_MOMENTS if id.begins_with("recipe/") else MOMENTS
	_play(id.get_slice("/", 0), id.get_slice("/", 1))
	for frame in FRAMES:
		_screen._fusion.advance(1.0 / 24.0)
		_screen._bond_fx.advance(1.0 / 24.0)
		await process_frame
		if frame == 8:
			_steps(id.get_slice("/", 0), id.get_slice("/", 1))
		var at := moments.find(frame)
		if at >= 0:
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image().get_region(PART)
			picture.resize(SHOWN.x, SHOWN.y, Image.INTERPOLATE_BILINEAR)
			picture.convert(Image.FORMAT_RGB8)
			strip.blit_rect(picture, Rect2i(Vector2i.ZERO, SHOWN), Vector2i(at * SHOWN.x, 0))
	strip.save_png("%s/%s.png" % [out, id.replace("/", "_")])
	_screen._fusion.clear()
	_screen._bond_fx.clear()


func _points(ids: Array[String]) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for id in ids:
		points.append(_screen._token_center(id))
	return points


func _play(group: String, id: String) -> void:
	var fx: Node2D = _screen._fx
	var lib: ContentLibrary = root.get_node("CardDB").library
	var foes := _points(_foes)
	var hero: String = _mine[0]
	var cell: Vector2i = _screen._tokens[_foes[0]].cell
	var targets: Array = _mine + ["player"] if id in FRIENDS else _foes
	match group:
		"spell":
			for card: CardData in lib.active_cards():
				if _list.spell_id(card) == group + "/" + id:
					_play_card(card)
					break
		"player_skill":
			_play_card(lib.player_skills[StringName(id)])
		"ability":
			_screen._apply_events([{"type": "ability", "unit": _foes[0], "name": lib.units[StringName(id)].ability_name}] as Array[Dictionary])
		"skill":
			var on := _points(_mine) if id in ["earth", "light"] else foes
			fx.skill(id, _screen._token_center(hero), on, id in SkillComboData.Fx.keys().map(func(k: String) -> String: return k.to_lower()))
		"recipe":
			for recipe: RecipeData in lib.recipes.values():
				if String(recipe.fx) == id or (recipe.combo != null and recipe.dummy and String(recipe.combo.id) == id):
					var show: Control = load("res://scripts/ui/recipe_fx.gd").new()
					_screen.add_child(show)
					show.play(recipe, [], foes)
					break
		"fusion":
			_screen._fusion.handle({"type": "fusion", "unit": hero, "id": id, "name": id.capitalize(),
				"element": CardData.Element.FIRE, "part_element": CardData.Element.WATER, "targets": targets,
				"cells": [cell, cell + Vector2i(0, 1), cell + Vector2i(0, 2)], "seconds": 6.0})
		"bond":
			_screen._bond_fx.handle({"type": "bond", "unit": hero, "id": id, "name": id.capitalize(),
				"element": CardData.Element.FIRE, "targets": targets, "cells": [cell], "seconds": 6.0})


func _steps(group: String, id: String) -> void:
	var cell: Vector2i = _screen._tokens[_foes[0]].cell
	if group == "bond":
		_screen._bond_fx.handle({"type": "bond_hit", "unit": _mine[0], "id": id, "targets": _foes, "cells": [cell]})
	elif group == "fusion":
		for step: String in STEPS.get(id, []):
			_screen._fusion.handle({"type": "fusion_step", "unit": _mine[0], "id": id, "step": step,
				"targets": [_mine[0]] if step in ["launch", "split"] else _foes, "cells": [cell, cell + Vector2i(0, 1)]})


## A real card, as the fight plays it, with a small hit or buff on everyone it reaches.
func _play_card(card: CardData) -> void:
	var friendly: bool = _kit.spell_group_of(card) in [CardData.SpellGroup.HEALING, CardData.SpellGroup.BUFF]
	var aim := Vector2(_screen._tokens[(_mine if friendly else _foes)[0]].cell)
	var events: Array[Dictionary] = [{"type": "spell", "name": card.display_name, "card_id": String(card.id),
		"aim": aim if card.is_aimed() else BattleSim.NO_AIM, "radius": card.aim_radius, "shape": card.aim_shape}]
	for id in _mine if friendly else _foes:
		events.append({"type": "buff", "target": id, "text": "+1"} if friendly else
			{"type": "damage", "source": "player", "target": id, "amount": 1, "blocked": 0, "hp": _screen.sim.find_unit(id).hp})
	_screen._apply_events(events)
