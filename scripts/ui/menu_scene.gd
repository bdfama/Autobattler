class_name MenuScene
extends Control
## Our own world behind the menu hand: the logo, a floating island with Drakebone and
## Eclipse on it, and three smaller islands further off, each bobbing on its own. Drawn
## for 1280x720 and centered on other sizes. Pictures are doubled and filtered linearly
## (`MenuCard.doubled`) so they move by parts of a pixel without shaking.

const BASE := Vector2(1280, 720)
const ART := "res://art/menu/%s.png"
const UNIT := "res://art/units/%s/%s.png"
## Top left of the main island (drawn at 640x416), its floor lies about 164 px lower.
const MAIN_AT := Vector2(320, 181)
## Feet of the two players, from the main island's top left.
const DRAKEBONE_FEET := Vector2(232, 172)
const ECLIPSE_FEET := Vector2(368, 172)
const HAZE := Color(0.84, 0.78, 0.92, 0.96)
const LOGO_AT := Vector2(640, 85)
const CELL := 112
const FRAMES := 8
const FRAME_TIME := 0.06
const IDLE_FRAME_TIME := 0.16
## Name -> home, bob height, bob period, drift, drift period, phase, pointer parallax.
const MOVES := {
	&"Island": [MAIN_AT, 6.0, 8.6, 4.0, 19.0, 0.0, 10.0],
	&"Ember": [Vector2(165, 330), 10.0, 6.2, 8.0, 15.0, 2.1, 15.0],
	&"Spire": [Vector2(1115, 330), 9.0, 7.3, 7.0, 17.0, 4.3, 15.0],
	&"Frost": [Vector2(1075, 130), 7.0, 5.3, 6.0, 13.0, 1.2, 5.0],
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
## name -> {"sprite", "sheets", "anim", "time"}
var _heroes: Dictionary = {}
var _clock := 0.0
var _reveal := 1.0
var _pointer := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(_center)
	add_child(_stage)
	for entry: Array in [["Frost", 1], ["Ember", 2], ["Spire", 2]]:
		var island := _island(entry[0])
		var picture := _sprite(load(ART % String(entry[0]).to_lower()))
		# Frost is far away: its pixels stay single size.
		picture.scale = Vector2.ONE * (entry[1] / 2.0)
		picture.centered = true
		island.add_child(picture)
		island.modulate = HAZE
	var main := _island("Island")
	main.add_child(_sprite(load(ART % "island")))
	_add_hero(main, &"Drakebone", "player_warrior", DRAKEBONE_FEET, false)
	_add_hero(main, &"Eclipse", "player_mage", ECLIPSE_FEET, true)
	_leaf = _leaf_picture()
	_leaves.name = "Leaves"
	_leaves.draw.connect(_draw_leaves)
	main.add_child(_leaves)
	_logo = _sprite(load(ART % "logo"))
	_logo.name = "Logo"
	_logo.centered = true
	_stage.add_child(_logo)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _opened and DisplayServer.get_name() != "headless":
		_reveal = 0.0
	_opened = true
	_center()
	advance(0.0)


## The player of the selected card shows off once.
func react(card_name: StringName) -> void:
	if card_name == &"NewGame":
		_play(&"Drakebone", &"attack")
	elif card_name == &"BuildDeck":
		_play(&"Eclipse", &"cast")


## The animation a player shows now.
func animation_of(hero: StringName) -> StringName:
	return _heroes[hero]["anim"]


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
		island.modulate.a = (1.0 if island_name == &"Island" else HAZE.a) * smoothstep(0.0, 0.6, _reveal)
	_logo.position = LOGO_AT + Vector2(0, sin(_clock * TAU / 11.0) * 3.0)
	_logo.modulate.a = smoothstep(0.3, 1.0, _reveal)
	for hero: StringName in _heroes:
		_animate(_heroes[hero], delta)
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


## A player with a soft shadow, the soles on `feet`; `flip` makes them look left.
func _add_hero(island: Node2D, hero: StringName, art: String, feet: Vector2, flip: bool) -> void:
	var shadow := Sprite2D.new()
	var fade := Gradient.new()
	fade.set_color(0, Color(0.02, 0.01, 0.05, 0.6))
	fade.set_color(1, Color(0.02, 0.01, 0.05, 0.0))
	fade.add_point(0.55, Color(0.02, 0.01, 0.05, 0.4))
	var blot := GradientTexture2D.new()
	blot.width = 96
	blot.height = 28
	blot.fill = GradientTexture2D.FILL_RADIAL
	blot.fill_from = Vector2(0.5, 0.5)
	blot.fill_to = Vector2(1.0, 0.5)
	blot.gradient = fade
	shadow.texture = blot
	shadow.position = feet
	island.add_child(shadow)

	var sheets := {}
	for anim: StringName in [&"idle", &"attack", &"cast"]:
		sheets[anim] = load(UNIT % [art, anim])
	# The feet are the middle of the lowest rows, so a sword held out does not count.
	var image := (sheets[&"idle"] as Texture2D).get_image().get_region(Rect2i(0, 0, CELL, CELL))
	var bottom := image.get_used_rect().end.y
	var soles := image.get_region(Rect2i(0, bottom - 4, CELL, 4)).get_used_rect()
	var stand := soles.position.x + soles.size.x / 2.0
	var sprite := Sprite2D.new()
	sprite.name = String(hero)
	sprite.centered = false
	sprite.region_enabled = true
	sprite.flip_h = flip
	sprite.offset = -Vector2(CELL - stand if flip else stand, bottom) * 2.0
	sprite.position = feet
	island.add_child(sprite)
	_heroes[hero] = {"sprite": sprite, "sheets": sheets, "anim": &"idle", "time": 0.0}
	_animate(_heroes[hero], 0.0)


func _play(hero: StringName, anim: StringName) -> void:
	_heroes[hero]["anim"] = anim
	_heroes[hero]["time"] = 0.0
	_animate(_heroes[hero], 0.0)


func _animate(hero: Dictionary, delta: float) -> void:
	hero["time"] += delta
	var anim: StringName = hero["anim"]
	if anim != &"idle" and float(hero["time"]) >= FRAMES * FRAME_TIME:
		anim = &"idle"
		hero["anim"] = anim
		hero["time"] = 0.0
	var step := IDLE_FRAME_TIME if anim == &"idle" else FRAME_TIME
	var sprite: Sprite2D = hero["sprite"]
	sprite.texture = MenuCard.doubled(hero["sheets"][anim])
	sprite.region_rect = Rect2(int(float(hero["time"]) / step) % FRAMES * CELL * 2, 0, CELL * 2, CELL * 2)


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
