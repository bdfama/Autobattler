extends RefCounted
## The Retrain service in the shop and the level-up panel of a merged hero. Part of tests/run_tests.gd.

var t ## The test run: check(), card() and lib.
var state: Node
var library: ContentLibrary


func _init(p_tests) -> void:
	t = p_tests
	state = t.root.get_node("RunState")
	library = t.root.get_node("CardDB").library


func run() -> void:
	var was := HeroMoveData.enabled
	HeroMoveData.enabled = true
	await _test_retrain()
	await _test_merged_panel()
	HeroMoveData.enabled = was


func _hero(id: StringName) -> CardInstance:
	state.start_run(library.classes[&"warrior"], 7)
	for other: CardInstance in state.heroes():
		state.deck.erase(other)
	state.pending_level_ups.clear()
	state.pending_picks.clear()
	var hero := CardInstance.new(library.cards[id], 1)
	state.deck.append(hero)
	return hero


func _press(from: Node, button: String) -> void:
	(from.find_child(button, true, false) as Button).pressed.emit()
	await t.process_frame


func _test_retrain() -> void:
	var hero := _hero(&"wildspark")
	var old: PerkData = LevelChoice.pool(hero, library).filter(func(p: PerkData) -> bool: return p.skill == &"")[0]
	hero.perks.append(old)
	state.gold = 50
	state.retrained = false # Only entering a node clears it.
	var screen: Control = load("res://scenes/screens/shop.tscn").instantiate()
	t.root.add_child(screen)
	await t.process_frame
	screen._service = &"retrain"
	screen._build()
	await t.process_frame
	await _press(screen, "Retrain")
	await _press(screen, "Old_0")
	t.check(screen.find_child("New_2", true, false) != null, "retrain ui: 3 choices")
	await _press(screen, "New_0")
	t.check(state.gold == 30 and hero.perks.size() == 1 and hero.perks[0] != old, "retrain ui: swapped and paid")
	t.check((screen.find_child("Retrain", true, false) as BaseButton).disabled, "retrain ui: once per shop")
	screen.queue_free()
	await t.process_frame


func _test_merged_panel() -> void:
	var hero := _hero(&"wildspark")
	hero.part = library.cards[&"cryo_frame"]
	state.level_hero(hero)
	var host := Control.new()
	t.root.add_child(host)
	var picker := LevelUpPicker.open_if_pending(host)
	await t.process_frame
	var line := picker.find_child("GotPassive", true, false) as Label
	t.check(line != null and hero.perks[0].display_name in line.text, "merged ui: the PASSIVE is named")
	t.check(picker.find_child("Option_2", true, false) != null and picker.find_child("Option_3", true, false) == null,
			"merged ui: 3 choices")
	state.pending_level_ups.clear()
	host.queue_free()
	await t.process_frame
