extends RefCounted
## The towering art of the final bosses: one facing, idle and hurt, exactly 2x.
## Part of tests/run_tests.gd.

const IDS: Array[String] = ["hollow_queen", "worldeater", "first_champion", "moth_empress"]

var t ## The test run: check(), card() and lib.


func _init(p_tests) -> void:
	t = p_tests


func run() -> void:
	for id in IDS:
		_test_boss(id)
	_test_animations()
	_test_clicks()
	_test_small_units()


func _art(id: String) -> Texture2D:
	return load("res://art/units/%s/south-west.png" % id)


## Loaded at run time: UnitToken needs the autoloads.
func _token(id: String, size: float = 1.5) -> Control:
	var token: Control = load("res://scripts/ui/unit_token.gd").new()
	token.body_scale = size
	token.setup(id, CardData.Element.DARK, _art(id), 1, true)
	return token


func _test_boss(id: String) -> void:
	var token := _token(id)
	var sprite: UnitSprite = token.get_child(0)
	t.check(is_equal_approx(sprite.factor, load("res://scripts/ui/board_view.gd").ART_SCALE), "%s is drawn like the other art" % id)
	t.check(token.size.y >= 260.0 * load("res://scripts/ui/board_view.gd").CAMERA and token.size.y <= 300.0 * load("res://scripts/ui/board_view.gd").CAMERA, "%s towers: %s px" % [id, token.size.y])
	var small := _token(id, 1.0)
	t.check(token.size.is_equal_approx(small.size * 1.5), "%s grows with its board scale" % id)
	for way in UnitSprite.DIRECTIONS:
		sprite.face(way)
		t.check(sprite.picture() == _art(id), "%s looks %s with its one picture" % [id, way])
		t.check(sprite.is_mirrored() == (way in ["east", "south-east", "north-east"]), "%s mirrored %s" % [id, way])
		var atlas := sprite.shown_texture() as AtlasTexture
		t.check(atlas != null and atlas.region.size == Vector2(192, 192) and atlas.region.position.y == 0.0,
			"%s uses the one row of its sheet" % id)
	token.free()
	small.free()


func _sheet_of(sprite: UnitSprite) -> String:
	return (sprite.shown_texture() as AtlasTexture).atlas.resource_path.get_file()


func _test_animations() -> void:
	var token := _token("worldeater")
	var sprite: UnitSprite = token.get_child(0)
	t.check(sprite.animation == &"idle" and _sheet_of(sprite) == "idle.png", "idles at rest")
	sprite.advance(UnitSprite.IDLE_FRAME_TIME * 9.5)
	t.check(sprite.animation == &"idle" and (sprite.shown_texture() as AtlasTexture).region.position.x == 192.0, "idle loops")
	token.play_walk(Vector2i(-1, -1), 1.0)
	t.check(sprite.animation == &"idle", "no walk sheet: the idle goes on")
	token.take_hit(7, 100)
	t.check(sprite.animation == &"idle", "a light hit does not flinch")
	token.take_hit(8, 100)
	t.check(sprite.animation == &"hurt" and _sheet_of(sprite) == "hurt.png", "a heavy hit flinches")
	sprite.advance(0.6)
	t.check(sprite.animation == &"idle", "idle again after hurt")
	token.take_hit(50, 100)
	t.check(sprite.animation == &"idle", "no second flinch right away")
	sprite.advance(UnitSprite.HURT_PAUSE)
	token.play_cast(Vector2i(-1, -1), 1.0)
	token.take_hit(50, 100)
	t.check(sprite.animation == &"cast", "hurt never cuts off a cast")
	sprite.advance(1.0)
	token.play_attack(Vector2i(-1, -1), 1.0)
	token.take_hit(50, 100)
	t.check(sprite.animation == &"attack", "nor an attack")
	sprite.advance(1.0)
	t.check(sprite.animation == &"idle", "idle resumes after the attack")
	token.take_hit(50, 100)
	token.play_attack(Vector2i(-1, -1), 1.0)
	t.check(sprite.animation == &"attack", "an attack interrupts hurt")
	token.free()


func _test_clicks() -> void:
	var token := _token("worldeater")
	var sprite: UnitSprite = token.get_child(0)
	var image := _art("worldeater").get_image()
	var at := func(pixel: Vector2i) -> Vector2: return sprite.position + (Vector2(pixel) + Vector2(0.5, 0.5)) * sprite.factor
	var used := image.get_used_rect()
	var hole := Vector2i(used.position)
	t.check(image.get_pixelv(hole).a == 0.0 and not token._has_point(at.call(hole)), "clicks pass through empty corners")
	var solid := Vector2i(-1, -1)
	for y in range(used.position.y, used.end.y):
		for x in range(used.position.x, used.end.x):
			if image.get_pixel(x, y).a > 0.9 and image.get_pixel(191 - x, y).a == 0.0:
				solid = Vector2i(x, y)
	t.check(token._has_point(at.call(solid)), "its pixels take clicks")
	token.position = Vector2(100, 100)
	t.check(token.covers(token.position + at.call(solid)), "board points too")
	var view: GDScript = load("res://scripts/ui/board_view.gd")
	for cell: Vector2i in [Vector2i(3, 2), Vector2i(3, 3)]:
		var feet: Vector2 = view.cell_center(cell)
		t.check(feet.y + token.stand_drop(feet.y) - token.size.y >= 52.0, "below the top bar on %s" % cell)
	sprite.mirror_axis = -1.0
	sprite.face("east")
	t.check(token._has_point(at.call(Vector2i(191 - solid.x, solid.y))) and not token._has_point(at.call(solid)),
		"mirrored art, mirrored clicks")
	token.free()


func _test_small_units() -> void:
	var token: Control = load("res://scripts/ui/unit_token.gd").new()
	token.setup("Slime", CardData.Element.WATER, load("res://art/units/slime/south.png"), 1, true)
	var sprite: UnitSprite = token.get_child(0)
	t.check(sprite.factor == load("res://scripts/ui/board_view.gd").ART_SCALE and sprite.animation == &"" and not sprite.is_mirrored(), "other units as before")
	t.check(token._has_point(Vector2.ONE), "their whole rectangle takes clicks")
	token.free()
