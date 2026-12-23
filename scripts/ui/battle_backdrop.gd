class_name BattleBackdrop
extends Control
## The sky behind the floating island: the painted clouds of the world, darkened, and
## drifting motes. The storm island has its own night sky with distant lightning. Redrawn a few
## times per second.

const SCREEN := Vector2(1280, 720)
const TOP := Color("0f1c1e")
const STEP := 0.1
const SHADE := 0.55 ## Keeps the clouds behind the island and the texts.

## A distant bolt every so many seconds, for this long. Kept faint: no bright full-screen flashes.
const BOLT_EVERY := 6.0
const BOLT_SECONDS := 0.4
const BOLT := Color("8ff2e4")

## Set before adding to the tree.
var stormy: bool = false
var _time: float = 0.0
var _sky: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _wait: float = 0.0
var _motes: Array[Vector3] = [] ## x, y, speed


func _ready() -> void:
	_sky = load(RouteMinimap.ART + "sky_storm.png") if stormy else ScreenBackdrop.sky_texture()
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
	if stormy:
		_draw_bolt()
	for i in _motes.size():
		var mote := _motes[i]
		var at := Vector2(mote.x, fposmod(mote.y - _time * mote.z, SCREEN.y)).snapped(Vector2(2, 2))
		var color := Color("5fc4b0") if i % 3 > 0 else Color("f0cf8e")
		color.a = 0.25 + 0.35 * absf(sin(_time * 0.8 + i))
		draw_rect(Rect2(at, Vector2(2, 2)), color)


## One forked bolt beside the island, left and right in turn, that fades out.
func _draw_bolt() -> void:
	var since := fposmod(_time, BOLT_EVERY)
	if since > BOLT_SECONDS:
		return
	var turn := int(_time / BOLT_EVERY)
	var rng := RandomNumberGenerator.new()
	rng.seed = turn + 1
	var strength := 1.0 - since / BOLT_SECONDS
	var at := Vector2(rng.randf_range(40.0, 300.0) if turn % 2 == 0 else rng.randf_range(1000.0, 1240.0), 0.0)
	var points := PackedVector2Array([at])
	while at.y < 400.0:
		at += Vector2(rng.randf_range(-34.0, 34.0), rng.randf_range(24.0, 48.0))
		points.append(at.snapped(Vector2(2, 2)))
	var fork := PackedVector2Array([points[4]])
	for i in 3:
		fork.append((fork[i] + Vector2(rng.randf_range(10.0, 34.0) * (1.0 if turn % 2 == 0 else -1.0), 26.0)).snapped(Vector2(2, 2)))
	for line in [points, fork]:
		draw_polyline(line, Color(BOLT, 0.18 * strength), 10.0)
		draw_polyline(line, Color(BOLT, 0.75 * strength), 2.0)
