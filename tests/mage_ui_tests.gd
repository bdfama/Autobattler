extends RefCounted
## Screens for a Player that places no heroes: the merge picker, the totem choice and the lock.

var t: SceneTree


func _init(p_tree: SceneTree) -> void:
	t = p_tree


func run() -> void:
	var state := t.root.get_node("RunState")
	var db := t.root.get_node("CardDB")
	state.start_run(db.get_class_data(&"mage"), 5)
	while not state.next_pick().is_empty():
		state.take_pick(0)
	await _test_merge_picker(state)
	await _test_companion_cards(state)
	await _test_locked(db)
	state.active = false


func _test_merge_picker(state: Node) -> void:
	var host := Control.new()
	t.root.add_child(host)
	var picker: Control = load("res://scripts/ui/spell_merge_picker.gd").open(host)
	await t.process_frame
	state.merges_left = 1
	picker._refresh()
	var all: Array = state.draw_pile().filter(func(c: CardInstance) -> bool: return c.data.is_castable())
	var spells: Array = all.filter(func(c: CardInstance) -> bool: return not c.unlimited)
	var own: CardInstance = all.filter(func(c: CardInstance) -> bool: return c.unlimited)[0]
	t.check(picker.find_child("Spell_%d" % own.uid, true, false) == null, "your own cards are not in the merge picker")
	var a: CardInstance = spells[0]
	var b: CardInstance = spells[1]
	var count: int = state.deck.size()
	picker.pick(a)
	t.check(picker.popup == null, "one spell is not enough to merge")
	picker.pick(b)
	var popup: Control = picker.popup
	t.check(popup != null and popup.find_child("Confirm", true, false) != null and popup.find_child("Option2", true, false) != null
		and popup._morph != null, "two spells open the merge screen with a choice and the animation")
	popup._keep(b)
	await t.process_frame
	popup._choose(1)
	popup.find_child("Type1", true, false).pressed.emit()
	await t.process_frame
	var perk: PerkData = state.spell_merge_perks(b, a)[1]
	popup.find_child("Confirm", true, false).pressed.emit()
	await t.process_frame
	t.check(state.deck.size() == count - 1 and b.data.is_merged_spell() and b.data.element == b.data.halves[0].element
		and b.data.combo_type == CardData.ComboType.DETONATE and b.perks.has(perk) and not state.deck.has(a), "the one that leads stays, with the chosen perk")
	var view: Control = load("res://scripts/ui/card_view.gd").new().setup_instance(b)
	host.add_child(view)
	var full: String = b.data.build_description(b.effect_level())
	t.check(view._face_info()["text"].length() < full.length(), "a short text on the front of the merged card")
	var zoom: Node = load("res://scripts/ui/card_zoom.gd").open_view(view)
	await t.process_frame
	if OS.has_environment("ZOOM_SHOT"):
		await t.process_frame
		await RenderingServer.frame_post_draw
		t.root.get_texture().get_image().save_png(OS.get_environment("ZOOM_SHOT"))
	zoom.queue_free()
	host.queue_free()
	await t.process_frame


func _test_companion_cards(state: Node) -> void:
	var sim := BattleSim.new(state.rules, 500, 500, [], t.lib.encounters[&"slimes"], 1, [] as Array[RelicData], 3)
	sim.use_companions(state.companions())
	sim.hold_skills = true
	sim.start()
	var row: Dictionary = sim.skill_cards()[0]
	t.check(row["companion"] and row["seconds"] > 0.0, "a companion's card counts down")
	t.check(load("res://scripts/ui/fight_cards.gd").skill_face(row["unit"], row)["range"] == 0, "it has no range to walk")


func _test_locked(db: Node) -> void:
	var save := t.root.get_node("SaveManager")
	var before: PackedStringArray = save.won_classes
	save.ignore_locks = false
	save.won_classes = PackedStringArray()
	for won: bool in [false, true]:
		if won:
			save.won_classes = PackedStringArray(["warrior"])
		var screen: Control = load("res://scripts/screens/class_select_screen.gd").new()
		t.root.add_child(screen)
		screen.select(1)
		await t.process_frame
		t.check(screen.find_child("Play", true, false).disabled != won, "the Mage opens after a Warrior win: %s" % won)
		screen.queue_free()
	save.won_classes = before
	save.ignore_locks = OS.is_debug_build()
