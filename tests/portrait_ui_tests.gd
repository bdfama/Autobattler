extends RefCounted
## David on your plate (PlayerPortrait): faces, numbers, clicks and the light. Part of
## tests/run_tests.gd; UI scripts are loaded, not named by class.

var t


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	t.root.size = Vector2i(1280, 720)
	await _test_faces()
	await _test_clicks_and_light()
	await _test_light_for_cards()


func _test_faces() -> void:
	var screen: Control = await t._battle_screen(0, {})
	screen._prep.open_place()
	screen._start_fight()
	screen.set_process(false)
	var face: Control = screen._portrait
	face.set_process(false)
	t.check(face.face() == &"normal" and face.has_face(&"hurt") and face.has_face(&"low") and face.has_face(&"attack"),
		"David has his four faces")
	face.hurt()
	t.check(face.face() == &"hurt" and face.animation == &"hurt", "a hit shows the hurt face")
	face.advance(0.6)
	t.check(face.face() == &"normal", "half a second later it is gone")
	screen._you_bar.show_hp(29, 100, 0)
	t.check(face.face() == &"low", "below 30% HP it rests worried")
	face.hurt()
	t.check(face.face() == &"hurt", "hurt goes over low")
	face.attack()
	t.check(face.face() == &"attack" and face.animation == &"attack", "and attack over hurt")
	face.cast()
	face.attack()
	t.check(face.animation == &"cast", "an attack does not cut off a cast")
	face.advance(1.0)
	t.check(face.face() == &"low", "back to low")
	screen._you_bar.show_hp(30, 100, 0)
	t.check(face.face() == &"normal", "at 30% he is fine again")
	var chest: Vector2 = screen._fx.to_global(screen._stage._token_center("player"))
	t.check(face.get_global_rect().has_point(chest), "projectiles aim at the portrait")
	face.pop("-5", Color.RED)
	face.pop_blocked("5")
	face.pop_note("Weak", Color.WHITE)
	face.die()
	face.advance(1.0)
	face.cast()
	t.check(face.dead and face.animation == &"", "a fallen David stays down")
	screen.free()
	t.root.get_node("RunState").deck.clear()


func _test_clicks_and_light() -> void:
	var screen: Control = await t._battle_screen(0, {})
	screen._prep.open_place()
	var face: Control = screen._portrait
	var box: Rect2 = face.get_global_rect()
	t.check(box.position.x >= 0.0 and box.end.x <= 130.0 and box.position.y >= 540.0 and box.end.y <= 680.0,
		"the portrait stands in the arch of the plate: %s" % box)
	await t._click(box.get_center())
	var details: Control = screen._team.details
	t.check(details.shown() == &"hero" and screen._team.selected.is_you, "a click on the portrait opens David")
	screen._prep._deselect()
	face.light_up(1.0)
	t.check(face.light() == 1.0, "it can be lit")
	face.light_up(0.0)
	screen._you_bar.set_highlight(true)
	t.check(face.light() > 0.0, "a held card that fits lights him")
	screen._you_bar.set_highlight(false)
	t.check(face.light() == 0.0, "and the light goes out")
	screen.free()
	t.root.get_node("RunState").deck.clear()


## The light in a fight: held or hovered cards that can go on him, never others, and gear he can wear.
func _test_light_for_cards() -> void:
	var screen: Control = await t._battle_screen(0, {Vector2i(3, 6): CardInstance.new(t.card("aegis_01"))})
	screen._prep.open_place()
	screen._start_fight()
	screen.set_process(false)
	var face: Control = screen._portrait
	var sim: BattleSim = screen.sim
	for entry: Array in [["moss_wrap", true], ["dewdrop_mend", true], ["strike", false]]:
		screen.energy = 10
		screen.hand.clear()
		var held := CardInstance.new(t.card(entry[0]))
		screen.hand.append(held)
		screen._refresh_hand()
		screen._aim.start(held, true)
		screen._look._sync_david_light()
		t.check((face.light() == 1.0) == entry[1], "%s held: lit %s" % [entry[0], entry[1]])
		t.check(face.find_child("DropHere", true, false).visible == entry[1], "%s: the label goes with it" % entry[0])
		if entry[1]:
			t.check(screen._foe_list.tiles().all(func(tile: Control) -> bool: return not screen._aim.tile_valid(tile.unit)),
				"%s: no enemy tile glows" % entry[0])
		screen._aim.cancel()
		screen._look._sync_david_light()
		t.check(face.light() == 0.0, "%s released: the light goes out" % entry[0])
	face.light_up(0.0)
	face.light_softly(0.5)
	t.check(face.light() == 0.5 and sim != null, "a second, weaker light shows")
	face.light_softly(0.0)
	screen.free()
	var you: CardInstance = t.root.get_node("RunState").you
	screen = await t._battle_screen(0, {})
	screen._prep.open_place()
	var gear := CardInstance.new(t.card("fire_attack"))
	screen._prep._on_held_changed(gear)
	t.check((screen._portrait.light() > 0.0) == (you != null and you.item_slots() > 0), "held gear lights him only when he can wear it")
	screen.free()
	t.root.get_node("RunState").deck.clear()
