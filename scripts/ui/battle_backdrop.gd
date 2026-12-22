class_name BattleBackdrop
extends Control
## The sky behind the floating island: a dark gradient to the
## color of the world, a few pixel clouds and
## drifting motes. Redrawn a few times per second.

const SCREEN := Vector2(1280, 720)
const TOP := Color("0f1c1e")
const STEP := 0.1
## Cloud position and width.
const CLOUDS: Array[Vector3] = [Vector3(60, 300, 240), Vector3(1040, 210, 200), Vector3(1120, 560, 260),
	Vector3(10, 520, 180), Vector3(420, 90, 160)]

## Color at the bottom of the sky; the clouds are a lighter version of it.
var horizon := Color("1c3b40")
var _time: float = 0.0
var _wait: float = 0.0
var _motes: Array[Vector3] = [] ## x, y, speed


func _ready() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	var cloud_color := Color(horizon.lightened(0.35), 0.18)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(SCREEN.x, 0), SCREEN, Vector2(0, SCREEN.y)]),
		PackedColorArray([TOP, TOP, horizon, horizon]))
	for i in CLOUDS.size():
		var cloud := CLOUDS[i]
		var x := snappedf(fposmod(cloud.x + _time * (3.0 + i), SCREEN.x + 300.0) - 150.0, 2.0)
		var w := cloud.z
		draw_rect(Rect2(x, cloud.y, w, 10), cloud_color)
		draw_rect(Rect2(x + w * 0.15, cloud.y - 8, w * 0.5, 8), cloud_color)
		draw_rect(Rect2(x + w * 0.3, cloud.y + 10, w * 0.55, 8), cloud_color)
	for i in _motes.size():
		var mote := _motes[i]
		var at := Vector2(mote.x, fposmod(mote.y - _time * mote.z, SCREEN.y)).snapped(Vector2(2, 2))
		var color := Color("5fc4b0") if i % 3 > 0 else Color("f0cf8e")
		color.a = 0.25 + 0.35 * absf(sin(_time * 0.8 + i))
		draw_rect(Rect2(at, Vector2(2, 2)), color)
