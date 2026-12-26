class_name MenuScene
extends Control
## Our own world behind the menu hand: the logo, a floating island where the Player
## (`set_player`) faces the final boss in the sky (`set_boss`), and three smaller islands further off, each bobbing on its own. Drawn
## for 1280x720 and centered on other sizes. Pictures are doubled and filtered linearly
## (`MenuCard.doubled`) so they move by parts of a pixel without shaking.

const DEFAULT_ART := "res://art/units/player_mage/east.png"
const BASE := Vector2(1280, 720)
const ART := "res://art/menu/%s.png"
## Row of south-west (toward the Player, face visible) in a boss sheet with 8 directions.
const BOSS_ROW := 7
const BOSS_HOVER := 5.0
## Top left of the main island (drawn at 640x416), its floor lies about 164 px lower.
const MAIN_AT := Vector2(320, 181)
## Feet of the Player, from the main island's top left.
const PLAYER_FEET := Vector2(290, 172)
const HAZE := Color(0.84, 0.78, 0.92, 0.96)
const LOGO_AT := Vector2(640, 111)
## The winged O makes the logo tall: a bit smaller, it stays above the tree and the Player.
const LOGO_SCALE := 0.68
const FRAMES := 8
const FRAME_TIME := 0.06
const IDLE_FRAME_TIME := 0.16
## Name -> home, bob height, bob period, drift, drift period, phase, pointer parallax.
const MOVES := {
	&"Island": [MAIN_AT, 6.0, 8.6, 4.0, 19.0, 0.0, 10.0],
	&"Ember": [Vector2(165, 330), 10.0, 6.2, 8.0, 15.0, 2.1, 15.0],
	&"Spire": [Vector2(1218, 478), 7.0, 7.3, 6.0, 17.0, 4.3, 6.0],
	&"Frost": [Vector2(205, 120), 7.0, 5.3, 6.0, 13.0, 1.2, 5.0],
	# The feet of the final boss, who hangs in the air past the gate.
	&"BossSpot": [Vector2(1084, 418), 9.0, 7.9, 5.0, 16.0, 3.2, 12.0],
}
## Seconds of the opening, once per game start.
const OPENING := 1.2
const LEAVES := 11
const LEAF_COLORS: Array[Color] = [Color("e8742a"), Color("c35627"), Color("f2a53a"), Color("a93c22")]

## The opening was shown in this game start.
static var _opened: bool = false

var _stage := Node2D.new()
var _islands: Dictionary = {} ## name -> Node2D
var _logo: Sprite2D
var _leaves := Node2D.new()
var _leaf: Texture2D
## &"Player" and &"Boss" -> {"sprite", "sheets", "anim", "time", "feet", "scale", "hover"}
var _figures: Dictionary = {}
var _clock := 0.0
var _reveal := 1.0
var _pointer := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_center)
	add_child(_stage)
	for entry: Array in [["Frost", 1], ["Ember", 2], ["Spire", 1]]:
		var island := _island(entry[0])
		var picture := _sprite(load(ART % String(entry[0]).to_lower()))
		# Frost and Spire are far away: their pixels stay single size.
		picture.scale = Vector2.ONE * (entry[1] / 2.0)
		picture.centered = true
		island.add_child(picture)
		island.modulate = HAZE
	_island("BossSpot")
	var main := _island("Island")
	main.add_child(_sprite(load(ART % "island")))
	_leaf = _leaf_picture()
	_leaves.name = "Leaves"
	_leaves.draw.connect(_draw_leaves)
	main.add_child(_leaves)
	_logo = _sprite(load(ART % "logo"))
	_logo.name = "Logo"
	_logo.centered = true
	_logo.scale = Vector2.ONE * LOGO_SCALE
	_stage.add_child(_logo)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _opened and DisplayServer.get_name() != "headless":
		_reveal = 0.0
	_opened = true
	_center()
	advance(0.0)


## Puts the figure of this class on the island, at the left.
func set_player(player_class: PlayerClassData) -> void:
	var art := player_class.figure.resource_path if player_class.figure != null else DEFAULT_ART
	_add_figure(&"Player", art.get_base_dir(), "east", PLAYER_FEET, 2)


## Puts a boss in the air at the right: `dir` is its art folder with south-west.png and
## optional sheets (one row, or the 8 directions of `UnitSprite`), `pixels` its pixel size.
func set_boss(dir: String, pixels: int, glow: Color) -> void:
	_add_figure(&"Boss", dir, "south-west", Vector2.ZERO, pixels, glow)


## The Player and the boss threaten each other for a new game; the Player shows a spell for
## the deck.
func react(card_name: StringName) -> void:
	if card_name == &"NewGame":
		_play(&"Player", &"attack")
		_play(&"Boss", &"cast")
	elif card_name == &"BuildDeck":
		_play(&"Player", &"cast")


## The animation a figure shows now.
func animation_of(figure: StringName) -> StringName:
	return _figures[figure]["anim"]


## The art folder of a figure.
func art_of(figure: StringName) -> String:
	return _figures[figure]["dir"]


## Where the island `island_name` is now, from its resting place.
func island_offset(island_name: StringName) -> Vector2:
	return (_islands[island_name] as Node2D).position - (MOVES[island_name][0] as Vector2)


func advance(delta: float) -> void:
	_clock += delta
	_reveal = minf(_reveal + delta / OPENING, 1.0)
	if is_inside_tree():
		var half := size / 2.0
		if half.x > 0.0 and half.y > 0.0:
			var aim := ((get_local_mouse_position() - half) / half).clamp(-Vector2.ONE, Vector2.ONE)
			_pointer = _pointer.lerp(aim, 1.0 - exp(-2.0 * delta))
	var rise := 1.0 - ease(_reveal, 0.35)
	for island_name: StringName in _islands:
		var move: Array = MOVES[island_name]
		var phase: float = move[5]
		var island: Node2D = _islands[island_name]
		island.position = (move[0] as Vector2) \
			+ Vector2(sin(_clock * TAU / float(move[4]) + phase * 1.7) * float(move[3]),
				sin(_clock * TAU / float(move[2]) + phase) * float(move[1]) + rise * (50.0 + float(move[6]) * 4.0)) \
			- _pointer * float(move[6]) * Vector2(1.0, 0.6)
		island.modulate.a = (HAZE.a if island_name in [&"Ember", &"Spire", &"Frost"] else 1.0) * smoothstep(0.0, 0.6, _reveal)
	_logo.position = LOGO_AT + Vector2(0, sin(_clock * TAU / 11.0) * 3.0)
	_logo.modulate.a = smoothstep(0.3, 1.0, _reveal)
	for figure: StringName in _figures:
		_animate(_figures[figure], delta)
	_leaves.queue_redraw()


func _process(delta: float) -> void:
	advance(delta)


func _center() -> void:
	_stage.position = ((size - BASE) / 2.0).round()


func _island(island_name: String) -> Node2D:
	var island := Node2D.new()
	island.name = island_name
	_stage.add_child(island)
	_islands[StringName(island_name)] = island
	return island


func _sprite(texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = MenuCard.doubled(texture)
	sprite.centered = false
	return sprite


## A figure with a soft shadow, its soles on `feet`; replaces the one with the same name.
func _add_figure(figure: StringName, dir: String, still: String, feet: Vector2, pixels: int,
		glow: Color = Color.TRANSPARENT) -> void:
	var flying := figure == &"Boss"
	var island: Node2D = _islands[&"BossSpot" if flying else &"Island"]
	if _figures.has(figure):
		(_figures[figure]["root"] as Node2D).free()
	var sheets := {&"still": load(dir.path_join(still + ".png"))}
	for anim: StringName in [&"idle", &"attack", &"cast"]:
		var path := dir.path_join("%s.png" % anim)
		if ResourceLoader.exists(path):
			sheets[anim] = load(path)
	var hover := BOSS_HOVER if flying and not sheets.has(&"idle") else 0.0
	var base := Node2D.new()
	base.name = String(figure)
	base.position = feet
	island.add_child(base)
	# Behind the falling leaves.
	if _leaves.get_parent() == island:
		island.move_child(_leaves, -1)
	if flying:
		var aura := _blot(Vector2i(420, 400), Color(glow, 0.5))
		aura.position = Vector2(0, -140)
		base.add_child(aura)
	else:
		base.add_child(_blot(Vector2i(96, 28), Color(0.02, 0.01, 0.05, 0.6)))
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.region_enabled = true
	base.add_child(sprite)
	# The feet are the middle of the lowest rows, so a sword held out does not count.
	var image := (sheets[&"still"] as Texture2D).get_image()
	var bottom := image.get_used_rect().end.y
	var soles := image.get_region(Rect2i(0, bottom - 4, image.get_width(), 4)).get_used_rect()
	# From the middle of the picture, which is also the middle of a sheet's cell.
	var stand := Vector2(soles.position.x + soles.size.x / 2.0, bottom) - image.get_size() / 2.0
	if flying:
		stand.x = 0.0
	_figures[figure] = {"root": base, "dir": dir, "sprite": sprite, "sheets": sheets, "stand": stand,
		"pixels": pixels, "hover": hover, "anim": &"idle", "time": 0.0}
	_animate(_figures[figure], 0.0)


## A soft round spot that fades to its edge.
func _blot(area: Vector2i, color: Color) -> Sprite2D:
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	fade.add_point(0.55, Color(color, color.a * 0.6))
	var blot := GradientTexture2D.new()
	blot.width = area.x
	blot.height = area.y
	blot.fill = GradientTexture2D.FILL_RADIAL
	blot.fill_from = Vector2(0.5, 0.5)
	blot.fill_to = Vector2(1.0, 0.5)
	blot.gradient = fade
	var sprite := Sprite2D.new()
	sprite.texture = blot
	return sprite


func _play(figure: StringName, anim: StringName) -> void:
	if not _figures.has(figure) or not _figures[figure]["sheets"].has(anim):
		return
	_figures[figure]["anim"] = anim
	_figures[figure]["time"] = 0.0
	_animate(_figures[figure], 0.0)


func _animate(figure: Dictionary, delta: float) -> void:
	figure["time"] += delta
	var anim: StringName = figure["anim"]
	if anim != &"idle" and float(figure["time"]) >= FRAMES * FRAME_TIME:
		anim = &"idle"
		figure["anim"] = anim
		figure["time"] = 0.0
	var sheets: Dictionary = figure["sheets"]
	var sheet: Texture2D = sheets.get(anim, sheets[&"still"])
	var frames := FRAMES if sheets.has(anim) else 1
	var cell := Vector2(sheet.get_width() / float(frames), 0)
	# One row, or a row per direction with square cells.
	var rows := 8 if frames > 1 and sheet.get_height() > cell.x * 2.0 else 1
	cell.y = sheet.get_height() / float(rows)
	var step := IDLE_FRAME_TIME if anim == &"idle" else FRAME_TIME
	var frame := int(float(figure["time"]) / step) % frames
	var pixels: int = figure["pixels"]
	var sprite: Sprite2D = figure["sprite"]
	sprite.texture = MenuCard.doubled(sheet, pixels)
	sprite.region_rect = Rect2(Vector2(frame, BOSS_ROW if rows > 1 else 0) * cell * pixels, cell * pixels)
	sprite.offset = -(cell / 2.0 + (figure["stand"] as Vector2)) * pixels
	var hover: float = figure["hover"]
	sprite.position.y = -hover * (1.2 + sin(_clock * TAU / 3.4))


func _leaf_picture() -> Texture2D:
	var image := Image.create_empty(8, 6, false, Image.FORMAT_RGBA8)
	for row: Array in [[0, 3, 3], [1, 1, 5], [2, 0, 7], [3, 2, 6], [4, 3, 4]]:
		image.fill_rect(Rect2i(row[1], row[0], row[2], 1), Color.WHITE)
	image.resize(16, 12, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


## Autumn leaves let go of the orange tree and sail down past the island's edge.
func _draw_leaves() -> void:
	for i in LEAVES:
		var life := 7.0 + fmod(i * 1.37, 4.0)
		var t := fmod(_clock + i * 2.9, life) / life
		var from := Vector2(30.0 + fmod(i * 67.0, 190.0), 45.0 + fmod(i * 31.0, 70.0))
		var way := Vector2(-90.0 + fmod(i * 83.0, 200.0), 150.0 + fmod(i * 47.0, 130.0))
		var sway := sin(t * TAU * 2.0 + i)
		var at := from + way * t + Vector2(sway * 16.0, 0)
		var color := LEAF_COLORS[i % LEAF_COLORS.size()]
		color.a = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.7, 1.0, t))
		_leaves.draw_set_transform(at, sway * 0.9 + i, Vector2(1.0, 0.55 + 0.45 * absf(cos(t * 9.0 + i))))
		_leaves.draw_texture_rect(_leaf, Rect2(-6, -4.5, 12, 9), false, color)
	_leaves.draw_set_transform(Vector2.ZERO)
