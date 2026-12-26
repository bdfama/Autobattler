extends RefCounted
## Merging heroes and fusing skills. Part of tests/run_tests.gd.

const Runner := preload("res://tests/run_tests.gd")

var t: Runner ## The test run: check(), lib and the shared helpers.


func _init(tests: Runner) -> void:
	t = tests


func test_you_and_gem_lock() -> void:
	var run := t._fresh_run()
	var you: CardInstance = run.you
	t.check(you.slots == t.lib.rules.you_slots and you.items.is_empty(), "you start with empty slots")
	var knight := CardInstance.new(t.card("ember_knight"))
	var nova := CardInstance.new(t.card("fire_nova"))
	var spike := CardInstance.new(t.card("test_spike"))
	var frost := CardInstance.new(t.card("frost_shard"))
	run.deck.assign([knight, nova, spike, frost])
	t.check(run.equip(nova, you) and run.holder_of(nova) == you and not run.bag().has(nova), "you can hold a skill")
	t.check(run.equip(spike, knight) and run.equip(nova, knight) and run.holder_of(spike) == you, "a hero and you swap gear")
	t.check(run.preview_unit(you).is_commander, "your preview is the commander")
	run.place_hero(knight, Vector2i(3, 5))
	run.lock_gear()
	t.check(nova.locked and spike.locked and not frost.locked, "a fight locks worn gear")
	t.check(not run.unequip(nova) and not run.equip(nova, you) and not run.equip(frost, knight), "locked gear can't move or be replaced")
	t.check(run.equip(frost, you) and run.unequip(frost), "a free slot still works")
	run.unlock_gear()
	t.check(run.unequip(spike), "unlocked gear comes off")
	run.lock_gear()
	run.remove_card(knight)
	t.check(run.bag().has(nova) and not nova.locked, "a removed hero leaves its gear unlocked")
	run.equip(spike, you)
	run.lock_gear()
	run.start_next_act()
	t.check(not spike.locked and you.slots == t.lib.rules.you_slots + 1, "a new world unlocks gear and adds a slot")
	run.act = 9
	run._update_you_slots()
	t.check(you.slots == t.lib.rules.you_max_slots, "your slots are capped")
	var belt: RelicData = t.lib.relics[&"spare_belt"]
	var no_heroes: Array[CardInstance] = []
	run.player_class = t.lib.classes[&"mage"]
	t.check(RunOffers.relic_useful(run, belt, no_heroes), "the Mage is offered a slot relic")
	# David: no slots, what You wore goes back to the bag (also an old save, settle_class on load).
	var worn: CardInstance = you.items[0]
	worn.locked = true
	run.player_class = t.lib.classes[&"warrior"]
	run.settle_class()
	t.check(you.slots == 0 and you.items.is_empty() and run.bag().has(worn) and not worn.locked,
			"David's items go back to the bag")
	t.check(not run.equip(worn, you) and not run.equip(worn, you, 0) and run.gear_refusal(worn, you) != "",
			"David can't wear items")
	run.add_relic(belt)
	t.check(you.slots == 0, "a slot relic gives David no slot")
	run.relics.clear()
	t.check(not RunOffers.relic_useful(run, belt, no_heroes), "David is not offered a slot relic")
	run.player_class = null
	run.map.clear()
	run.act = 1


func test_origins_and_merging() -> void:
	var run := t._fresh_run()
	var knight_data := t.card("ember_knight")
	var offered: CardInstance.Origin = run.offered_origin(knight_data)
	t.check(offered != CardInstance.Origin.NONE and run.offered_origin(knight_data) == offered, "the offered origin is stable")
	t.check(run.offered_origin(t.card("fireball")) == CardInstance.Origin.NONE, "only heroes have an origin")
	run.acquire(knight_data)
	var first: CardInstance = run.heroes()[0]
	t.check(first.origin == offered, "you get the offered origin")
	for i in 30:
		var next: CardInstance.Origin = run.offered_origin(knight_data)
		var expected: int = run.level_after_acquire(knight_data)
		var target: CardInstance = run.find_instance(knight_data)
		if target != null and expected > t.lib.rules.max_level:
			t.check(not run.can_acquire(knight_data), "a maxed hero can't be taken")
		run.acquire(knight_data)
		if run.heroes().size() == 2:
			t.check(next != offered and expected == 1, "the opposite origin is a separate hero")
			break
		t.check(next == offered, "the same origin levels up")
		first.level = 1
	t.check(run.heroes().size() == 2, "both origins get offered")

	var keep: CardInstance = run.heroes()[0]
	var other: CardInstance = run.heroes()[1]
	var sword := CardInstance.new(t.card("flame_edge"))
	run.deck.append(sword)
	run.equip(sword, other)
	other.level = 3
	other.perks.append(t.lib.perks[&"toughness"])
	keep.wound = 0.3
	run.place_hero(other, Vector2i(3, 5))
	run.lock_gear()
	run.merges_left = 9
	t.check(run.can_merge_heroes(keep, other) and not run.can_merge_heroes(keep, keep), "Nature and Mech can merge")
	var preview: CardInstance = run.merge_preview(keep, other)
	t.check(preview.origin == CardInstance.Origin.HYBRID and preview.level == 3 and keep.part == null and run.heroes().size() == 2,
		"a preview changes nothing")
	run.merge_heroes(keep, other)
	t.check(keep.origin == CardInstance.Origin.HYBRID and keep.part == knight_data and keep.part_level == 3 and keep.level == 3,
		"the kept hero becomes a hybrid, at most level 3")
	t.check(run.has_pending_level_up(), "merging gives a perk pick")
	run.pending_level_ups.clear()
	t.check(keep.perks.size() >= 1 and keep.wound == 0.3 and run.heroes() == [keep] and run.board == {Vector2i(3, 5): keep},
		"perks add up, the other leaves its place")
	t.check(run.bag().has(sword) and not sword.locked, "the other hero's gear returns unlocked")
	t.check(keep.get_description().contains("\n"), "hybrid text: " + keep.get_description())
	t.check(not run.can_merge_heroes(keep, CardInstance.new(knight_data)), "a hybrid can't merge again")
	keep.level = 1
	t.check(run.can_acquire(keep.data), "the merged hero stays in the pool")
	run.acquire(keep.data)
	t.check(run.heroes().size() == 1 and keep.level == 2, "taking the merged hero levels it")
	keep.part = t.card("bloom_engine") # The halves of two different heroes.
	t.check(not run.can_acquire(keep.part), "the other half is gone from the pool")
	keep.part = knight_data
	t.check(run.summary().is_empty() == false, "summary runs")
	run.deck.clear()
	run.pending_level_ups.clear()


func test_merge_takes_board_spot() -> void:
	var run := t._fresh_run()
	var bench := CardInstance.new(t.card("ember_knight"))
	bench.origin = CardInstance.Origin.NATURE
	var placed := CardInstance.new(t.card("grove_warden"))
	placed.origin = CardInstance.Origin.MECH
	run.deck.assign([bench, placed])
	run.place_hero(placed, Vector2i(2, 6))
	run.merges_left = 9
	run.merge_heroes(bench, placed)
	t.check(run.board == {Vector2i(2, 6): bench}, "a kept bench hero takes the board spot")
	run.deck.clear()
	run.board.clear()
	run.pending_level_ups.clear()


func test_merge_part_pick() -> void:
	var run := t._fresh_run()
	var keep := CardInstance.new(t.card("emberroot"), 2)
	keep.origin = CardInstance.Origin.NATURE
	var other := CardInstance.new(t.card("cryo_frame"), 2)
	other.origin = CardInstance.Origin.MECH
	other.skill_picks = {"2": [3, 4, 5]}
	run.deck.assign([keep, other])
	run.merges_left = 9
	var preview: CardInstance = run.merge_preview(keep, other)
	t.check(preview.level == 3 and preview.active_skills(true) == HeroSkill.choices(3), "a merge gives every skill of the other hero")
	t.check(run.merge_preview(keep, other, [7, 9] as Array[int]).active_skills(true) == [6, 8, 10] and keep.skill_picks.is_empty(),
		"without what you click away, and a preview changes nothing")
	t.check(run.merge_preview(keep, other, [1] as Array[int]).active_skills(true).size() == 5, "a skill of another level can't be dropped")
	t.check(run.merge_preview(keep, other, HeroSkill.choices(3)).active_skills(true).is_empty(), "all of them can go")
	var lines: PackedStringArray = preview.skill_lines()
	var fusion: FusionSkillData = t.root.get_node("CardDB").fusion_of(keep.data.unit)
	t.check(lines.size() == HeroSkill.PICKS + 5 + 2 and lines[0].begins_with(fusion.display_name + ": ")
		and lines[4].begins_with("Merged with") and preview.get_description().contains("Merged with"), "hybrid text: " + preview.get_description())
	run.pending_level_ups.assign([{"card": other, "options": []}, {"card": keep, "detonates": [6, 11, 14]}])
	run.merge_heroes(keep, other, [6] as Array[int], 11)
	t.check(run.pending_level_ups.size() == 1 and run.pending_level_ups[0]["card"] == keep and run.pending_level_ups[0].has("options"),
		"no perk pick for a fusion skill; a pending one moves along, the Detonate is chosen")
	t.check(keep.active_skills(true) == [7, 8, 9, 10] and keep.active_skills(false) == [11, 9, 10], "the merge takes the choices")
	keep.pick_skill(6, true)
	keep.pick_skill(7, true)
	t.check(keep.active_skills(true) == [6, 8, 9, 10], "they go on and off later too")
	keep.level = 4
	t.check(keep.active_skills(true) == HeroSkill.choices(4) and keep.active_skills(false) == [11, 12, 14], "a new level brings all of the new skills")
	keep.skill_picks["4p"] = [12] # An old save with one.
	t.check(keep.active_skills(true) == [12], "an old save keeps its one")
	run.deck.clear()
	run.pending_level_ups.clear()


func test_skill_fusing() -> void:
	var run := t._fresh_run()
	var nova := CardInstance.new(t.card("fire_nova"))
	var spike := CardInstance.new(t.card("test_spike"), 2)
	var knight := CardInstance.new(t.card("ember_knight"))
	run.deck.assign([nova, spike, knight])
	run.equip(spike, run.you)
	t.check(not run.can_fuse_skills(nova, spike), "only skills in the bag fuse")
	run.unequip(spike)
	run.merges_left = 9
	t.check(run.merge_preview(nova, spike).part == spike.data and nova.part == null, "fuse preview changes nothing")
	run.fuse_skills(nova, spike)
	t.check(nova.part == spike.data and nova.level == 3 and nova.part_level == 3 and run.bag() == [nova],
		"two skills become one, one level above the highest")
	t.check(run.has_pending_level_up(), "fusing gives a perk pick")
	t.check(nova.get_display_name() == "Molten Rift Lv3", "named after the combo: " + nova.get_display_name())
	t.check(nova.get_description().contains("Molten Rift"), "fused text: " + nova.get_description())
	t.check(not run.can_acquire(spike.data) and not run.can_acquire(nova.data), "both halves are still owned")
	t.check(nova.get_display_name().ends_with("Lv3"), "a combo shows its weakest half")
	var fresh := CardInstance.new(t.card("fire_nova"))
	var other := CardInstance.new(t.card("test_spike"))
	run.deck.assign([fresh, other])
	run.fuse_skills(fresh, other)
	t.check(fresh.level == 2 and fresh.part_level == 2, "two level 1 skills give a level 2 skill")
	run.deck.clear()
	run.pending_level_ups.clear()


func test_merge_morph() -> void:
	var popup_script: GDScript = load("res://scripts/ui/merge_popup.gd")
	var morph_script: GDScript = load("res://scripts/ui/merge_morph.gd")
	var run := t._fresh_run()
	run.you = t._you([])
	var pairs := [["mosswarden", "aegis_01"], ["raincaller", "voltstrider"], ["fire_nova", "test_spike"]]
	for pair: Array in pairs:
		var keep := CardInstance.new(t.card(pair[0]))
		var other := CardInstance.new(t.card(pair[1]))
		if keep.data.kind == CardData.Kind.HERO:
			keep.origin = CardInstance.Origin.NATURE
			other.origin = CardInstance.Origin.MECH
		run.deck.assign([keep, other])
		run.merges_left = 9
		t.check(run.merge_preview(keep, other) != null, "%s can be merged" % pair[0])
		var popup: Control = popup_script.new().setup(keep, other)
		t.root.add_child(popup)
		var morph: Control = popup.find_child("MergeMorph", false, false)
		t.check(morph != null and morph.get_index() == 1, "%s: the morph lies between the shade and the panel" % pair[0])
		t.check(morph.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the morph lets the mouse through")
		for at: float in [0.0, morph_script.CHARGE_END, morph_script.DASH_END, morph_script.FUSION_END, morph_script.REVEAL_END,
				morph_script.HOLD_END, morph_script.LOOP, morph_script.LOOP + 2.0]:
			for edge: float in [-0.01, 0.0, 0.01]:
				morph.seek(maxf(at + edge, 0.0))
		morph.seek(1.0)
		t.check(morph.source_nodes.all(func(n: Node2D) -> bool: return n.visible) and not morph.result_node.visible, "%s: the sources charge" % pair[0])
		morph.seek(6.0)
		t.check(morph.source_nodes.all(func(n: Node2D) -> bool: return not n.visible) and morph.result_node.visible, "%s: the hold shows the result" % pair[0])
		var sources: Array = morph.source_nodes.duplicate()
		var result: Node2D = morph.result_node
		popup._keep(other)
		await t.process_frame
		t.check(popup.find_child("MergeMorph", false, false) == morph and morph.get_index() == 1, "%s: choosing keeps the morph" % pair[0])
		t.check(morph.source_nodes == sources and morph.result_node != result and morph.time >= 6.0, "only the result is swapped, the clock runs on")
		popup.hide()
		t.check(not morph.is_processing(), "a hidden morph stands still")
		popup.queue_free()
		await t.process_frame
		t.check(not is_instance_valid(morph), "the morph is freed with the popup")


func test_merge_popup() -> void:
	var popup: GDScript = load("res://scripts/ui/merge_popup.gd")
	var run := t._fresh_run()
	run.you = t._you([])
	var keep := CardInstance.new(t.card("emberroot"))
	keep.origin = CardInstance.Origin.NATURE
	var mech: Array = t._class_heroes().filter(func(c: CardData) -> bool: return c.unit.hero_type == UnitData.HeroType.MECH)
	var other := CardInstance.new(mech[0])
	other.origin = CardInstance.Origin.MECH
	other.perks.append(t.lib.perks[&"toughness"])
	run.deck.assign([keep, other])
	run.act = 2
	run.place_hero(keep, Vector2i(3, 5))
	run.place_hero(other, Vector2i(4, 5))
	for levels: Array in [[1, 1], [2, 2], [4, 4], [1, 3]]:
		keep.level = levels[0]
		other.level = levels[1]
		var before: BattleUnit = run.preview_unit(keep)
		run.merges_left = 9
		var preview: CardInstance = run.merge_preview(keep, other)
		var rows := {}
		for row: Dictionary in popup.stat_changes(keep, other):
			rows[row["id"]] = row
		var lost: Array = popup.losses(keep, other)
		var gained: Array = popup.gains(keep, other)
		t.check(rows["heart"]["old"] == str(before.max_hp) and rows["sword"]["old"] == str(before.attack), "old stats are those of the hero panel")
		t.check(rows["level"]["new"] == str(preview.level) and rows["slot"]["new"] == str(preview.item_slots()), "level and slots from the preview")
		for id: String in ["level", "heart", "sword", "block", "skill", "slot"]:
			t.check(rows.has(id) and not rows[id]["minor"], "%s always has a row" % id)
		var kinds: Array = lost.map(func(i: Dictionary) -> String: return i["kind"])
		t.check(kinds.has("hero") and kinds.has("board"), "the other hero and its place are lost")
		t.check(kinds.has("slots") == (preview.item_slots() < keep.item_slots() + other.item_slots()), "team slots at level %s" % [levels])
		t.check(gained.any(func(i: Dictionary) -> bool: return i["kind"] == "perk"), "the other's perks come along")
		t.check(not gained.any(func(i: Dictionary) -> bool: return i["kind"] == "pick"), "no perk pick next to a fusion skill")
		if levels == [2, 2]:
			run.merge_heroes(keep, other)
			run.pending_level_ups.clear()
			var after: BattleUnit = run.preview_unit(keep)
			t.check(rows["heart"]["new"] == str(after.max_hp) and rows["sword"]["new"] == str(after.attack), "the merge gives the promised stats")
			var numbers := func(u: BattleUnit) -> Dictionary: return {"crit": u.crit_chance, "up": u.strength_total(),
				"block": int(u.start_block + 0.001)}
			for id: String in ["crit", "up", "block"]:
				t.check(int(signf(numbers.call(after)[id] - numbers.call(before)[id])) == (rows[id]["better"] if rows.has(id) else 0), "%s gets better or worse as shown" % id)
			keep.part = null
			keep.origin = CardInstance.Origin.NATURE
			keep.perks.clear()
			run.deck.assign([keep, other])
			run.place_hero(other, Vector2i(4, 5))
	run.unplace_hero(other) if run.has_method(&"unplace_hero") else run.board.erase(Vector2i(4, 5))
	t.check(not popup.losses(keep, other).any(func(i: Dictionary) -> bool: return i["kind"] == "board"), "a bench hero has no place to lose")

	var nova := CardInstance.new(t.card("fire_nova"))
	var spike := CardInstance.new(t.card("test_spike"))
	var edge := CardInstance.new(t.card("flame_edge"))
	run.board.clear()
	run.deck.assign([nova, spike, edge])
	var fused: Array = popup.skill_changes(nova, spike)
	t.check(fused.size() == 1 and fused[0]["old"].size() == 2 and fused[0]["new"][0]["text"].contains("Molten Rift"), "two skills become their combo")
	t.check(fused[0]["new"][0]["text"].contains(run.merge_preview(nova, spike).fused_combo().build_description(2)), "the combo has the numbers of the preview")
	t.check(popup.losses(nova, spike).is_empty() and popup.losses(nova, edge).is_empty(), "a fuse loses no skill")
	var both: Array = popup.skill_changes(nova, edge)
	t.check(both.size() == 2 and both.all(func(c: Dictionary) -> bool: return c["state"] == "change"), "without a combo both skills stay, a level higher")
	t.check(both[1]["new"][0]["text"].contains(edge.data.build_description(2)), "the second skill gets the new level too")
	run.deck.clear()

	# The popup itself builds, and clicking the other portrait swaps who stays.
	var a := CardInstance.new(t.card("emberroot"))
	a.origin = CardInstance.Origin.NATURE
	var b := CardInstance.new(mech[0])
	b.origin = CardInstance.Origin.MECH
	run.deck.assign([a, b])
	var view: Control = popup.new().setup(a, b)
	t.root.add_child(view)
	view.call("_keep", b)
	t.check(view.get("keep") == b and view.get("other") == a, "the clicked hero stays")
	view.free()
	run.deck.clear()


func test_merge_choice() -> void:
	var popup_script: GDScript = load("res://scripts/ui/merge_popup.gd")
	var team_script: GDScript = load("res://scripts/ui/team_panel.gd")
	var run := t._fresh_run()
	run.you = t._you([])
	run.merges_left = 9
	# A fusion skill and three choices, five choices at level 3, and a hero without one.
	for case: Array in [["mosswarden", "aegis_01", 1], ["emberroot", "cryo_frame", 2], ["raincaller", "voltstrider", 3]]:
		var keep := CardInstance.new(t.card(case[0]), case[2])
		keep.origin = CardInstance.Origin.NATURE
		var other := CardInstance.new(t.card(case[1]), case[2])
		other.origin = CardInstance.Origin.MECH
		run.deck.assign([keep, other])
		var fusion: FusionSkillData = t.root.get_node("CardDB").fusion_of(keep.data.unit)
		var team: Control = team_script.new()
		t.root.add_child(team)
		team.request_merge(keep, other)
		var popup: Control = team.get_children().filter(func(c: Node) -> bool: return c.get_script() == popup_script)[0]
		for frame in 3:
			await t.process_frame
		var panel: Control = popup.find_children("*", "PanelContainer", true, false)[0]
		t.check(panel.size.x <= popup_script.MAX_WIDTH and panel.size.y <= 720.0 and absf(panel.get_global_rect().get_center().x - 640.0) < 2.0,
			"%s: the popup is narrow and centered (%s)" % [case[0], panel.size])
		t.check((popup.find_child("Fusion", true, false) != null) == (fusion != null), "%s: the new skill only when there is one" % case[0])
		run.merges_left = 9
		var level: int = run.merge_preview(keep, other).level
		var options: Array = popup.find_children("Option*", "Button", true, false)
		t.check(options.size() == HeroSkill.choices(level).size() and options.all(func(b: Button) -> bool: return b.get_meta(&"picked")),
			"%s: gets every skill of level %d" % [case[0], level])
		t.check(popup.find_children("Detonate*", "Button", true, false).size() == 3, "three Detonates to choose from")
		var wanted: int = HeroSkill.choices(level)[-1]
		(popup.find_child("Option%d" % wanted, true, false) as Button).pressed.emit()
		(popup.find_child("Detonate14", true, false) as Button).pressed.emit()
		await t.process_frame
		(popup.find_child("Confirm", true, false) as Button).pressed.emit()
		t.check(keep.part == other.data and not keep.active_skills(true).has(wanted) and keep.active_skills(true).size() == options.size() - 1
			and keep.active_skills(false)[0] == 14, "%s: the choices reach the hero" % case[0])
		run.pending_level_ups.clear()
		for child in team.get_children():
			if child.get_script().resource_path.ends_with("level_up_picker.gd"):
				child.free()
		team.free()
		run.deck.clear()


func test_fusion_fx() -> void:
	var board: Control = load("res://scripts/ui/board_view.gd").new()
	var fx: Node = load("res://scripts/ui/fusion_fx.gd").new().setup(board, {})
	t.root.add_child(board)
	t.root.add_child(fx)
	for id: String in ["briarwyn", "emberroot", "solpetal", "mosswarden", "wildspark", "raincaller", "aegis_01", "pyroclast", "nullwing"]:
		fx.handle({"type": "fusion", "unit": "u", "id": id, "name": id, "element": CardData.Element.FIRE,
			"part_element": CardData.Element.WATER, "targets": ["u"], "cells": [Vector2i(1, 2), Vector2i(2, 2)], "seconds": 4.0})
	for kind: String in ["thorns", "fire", "rain"]:
		fx.handle({"type": "zone", "id": kind, "kind": kind, "cells": [Vector2i(1, 2)], "seconds": 4.0, "team": 0})
	fx.handle({"type": "perk", "unit": "u", "rule": "echo"})
	fx.advance(10.0)
	t.check(fx.busy(), "zones and lasting fusion skills stay until the sim ends them")
	for kind: String in ["thorns", "fire", "rain"]:
		fx.handle({"type": "zone_end", "id": kind})
	for id: String in ["briarwyn", "emberroot", "solpetal", "mosswarden", "wildspark", "raincaller", "aegis_01", "pyroclast", "nullwing"]:
		fx.handle({"type": "fusion_end", "unit": "u", "id": id})
	t.check(not fx.busy(), "and then nothing is left")
	fx.handle({"type": "perk", "unit": "u", "rule": "reaper"})
	fx.clear()
	t.check(not fx.busy(), "a cleared fight leaves nothing")
	fx.free()
	board.free()
