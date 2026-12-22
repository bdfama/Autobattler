class_name BattleBackdrop
extends Control
## The sky behind the floating island: the painted clouds of the world, darkened, and
## drifting motes. Redrawn a few times per second.

const SCREEN := Vector2(1280, 720)
const TOP := Color("0f1c1e")
const STEP := 0.1
const SHADE := 0.55 ## Keeps the clouds behind the island and the texts.

var _time: float = 0.0
var _sky: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _wait: float = 0.0
var _motes: Array[Vector3] = [] ## x, y, speed


func _ready() -> void:
	_sky = ScreenBackdrop.sky_texture()
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		_motes.append(Vector3(rng.randf() * SCREEN.x, rng.randf() * SCREEN.y, rng.randf_range(2.0, 9.0)))


func _process(delta: float) -> void:
	_time += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = STEP
		queue_redraw()


func _draw() -> void:
	draw_texture_rect(_sky, Rect2(Vector2.ZERO, SCREEN), false)
	draw_rect(Rect2(Vector2.ZERO, SCREEN), Color(TOP, SHADE))
	for i in _motes.size():
		var mote := _motes[i]
		var at := Vector2(mote.x, fposmod(mote.y - _time * mote.z, SCREEN.y)).snapped(Vector2(2, 2))
		var color := Color("5fc4b0") if i % 3 > 0 else Color("f0cf8e")
		color.a = 0.25 + 0.35 * absf(sin(_time * 0.8 + i))
		draw_rect(Rect2(at, Vector2(2, 2)), color)
