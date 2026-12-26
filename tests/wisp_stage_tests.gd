extends RefCounted
## When HaloWisp may come in a fight (scripts/ui/wisp_stage.gd): he waits for an empty screen, once per
## fight, PERFECT goes before a cheer and is the only one against an Elite or boss, he leaves when
## something opens, none in the tutorial. UI scripts need the autoloads, so they are loaded.

var t ## The test run.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	await _test_wait_and_once()
	await _test_priority()
	await _test_leaves()
	await _test_patience()
	await _test_elite()
	await _test_tutorial()


## A running normal fight that stands still, its stage driven by hand.
func _fight() -> Dictionary:
	var screen: Control = await t._battle_screen(0, {})
	screen._start_fight()
	screen.set_process(false)
	var stage: Node = screen.find_child("WispStage", false, false)
	stage.set_process(false)
	var play: RefCounted = load("res://scripts/screens/battle_playback.gd").new(screen)
	return {"screen": screen, "stage": stage, "play": play}


func _done(fight: Dictionary) -> void:
	fight["screen"].free()
	t._fresh_run().deck.clear()


func _of(fight: Dictionary, prefix: String) -> int:
	return fight["screen"].find_children(prefix + "*", "", false, false).size()


func _popup(fight: Dictionary) -> Node:
	load("res://scripts/ui/elements_help.gd").open(fight["screen"])
	return fight["screen"].get_child(-1)


func _test_wait_and_once() -> void:
	var fight: Dictionary = await _fight()
	var stage: Node = fight["stage"]
	var popup := _popup(fight)
	fight["play"].show_cheer()
	stage.advance(1.0)
	t.check(_of(fight, "CheerFx") == 0 and stage.speaks(), "he waits while a popup is open")
	popup.free()
	stage.advance(0.05)
	t.check(_of(fight, "CheerFx") == 1, "and comes when it is gone")
	for child in fight["screen"].find_children("CheerFx*", "", false, false):
		child.free()
	fight["play"].show_cheer()
	fight["play"].show_perfect("none")
	stage.advance(0.05)
	t.check(_of(fight, "CheerFx") + _of(fight, "PerfectFx") == 0 and not stage.speaks(), "once per fight")
	_done(fight)


func _test_priority() -> void:
	var fight: Dictionary = await _fight()
	var popup := _popup(fight)
	fight["play"].show_cheer()
	fight["play"].show_perfect("none")
	fight["play"].show_cheer()
	popup.free()
	fight["stage"].advance(0.05)
	t.check(_of(fight, "PerfectFx") == 1 and _of(fight, "CheerFx") == 0, "PERFECT takes the place of a waiting cheer")
	_done(fight)


func _test_leaves() -> void:
	var fight: Dictionary = await _fight()
	var stage: Node = fight["stage"]
	fight["play"].show_perfect("none")
	stage.advance(0.05)
	var popup := _popup(fight)
	stage.advance(0.05)
	t.check(_of(fight, "PerfectFx") == 0, "he leaves when a popup opens")
	popup.free()
	stage.advance(0.05)
	t.check(_of(fight, "PerfectFx") == 0 and not stage.speaks(), "and does not come back")
	_done(fight)
	fight = await _fight()
	fight["play"].show_cheer()
	fight["stage"].advance(0.05)
	var panel: Control = load("res://scripts/ui/victory_panel.gd").new()
	panel.name = "VictoryPanel"
	fight["screen"].add_child(panel)
	fight["stage"].advance(0.05)
	t.check(_of(fight, "CheerFx") == 0, "gone when the Victory panel is there")
	panel.free()
	_done(fight)
	fight = await _fight()
	var halo: Control = load("res://scripts/ui/fx/world_end_fx.gd").new()
	halo.set_process(false)
	fight["play"].show_cheer()
	fight["stage"].advance(0.05)
	fight["screen"].add_child(halo)
	fight["stage"].advance(0.05)
	t.check(_of(fight, "CheerFx") == 0 and _of(fight, "WorldEndFx") == 1, "WISPHALO sends him away and stays")
	_done(fight)


func _test_patience() -> void:
	var fight: Dictionary = await _fight()
	var stage: Node = fight["stage"]
	var popup := _popup(fight)
	fight["play"].show_cheer()
	stage.advance(6.5)
	t.check(not stage.speaks(), "a waiting cheer is dropped after a while")
	fight["play"].show_perfect("none")
	stage.advance(30.0)
	t.check(stage.speaks(), "PERFECT keeps waiting, and the drop did not use the turn")
	popup.free()
	stage.advance(0.05)
	t.check(_of(fight, "PerfectFx") == 1, "and comes")
	_done(fight)


func _test_elite() -> void:
	var fight: Dictionary = await _fight()
	var run: Node = t.root.get_node("RunState")
	var encounter: EncounterData = run.current_encounter()
	var kind := encounter.kind
	encounter.kind = EncounterData.Kind.ELITE
	fight["play"].show_cheer()
	t.check(not fight["stage"].speaks(), "no cheer against an Elite or boss")
	fight["play"].show_perfect("none")
	fight["stage"].advance(0.05)
	t.check(_of(fight, "PerfectFx") == 1, "PERFECT does come")
	encounter.kind = kind
	_done(fight)


func _test_tutorial() -> void:
	var fight: Dictionary = await _fight()
	var run: Node = t.root.get_node("RunState")
	run.tutorial.on = true
	fight["play"].show_cheer()
	fight["play"].show_perfect("none")
	t.check(not fight["stage"].speaks(), "none in the tutorial")
	run.tutorial.on = false
	_done(fight)
