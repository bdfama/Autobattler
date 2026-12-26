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
