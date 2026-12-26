class_name HaloWispFigure
extends Control
## HaloWisp, the mascot, as a screen element: flaps and bobs facing one way, on his own clock
## (`advance`); `cast` plays his cast once (the gold flash). The control is as big as the figure;
## the mouse goes through it.

const WALK_SHEET := "res://art/units/halowisp/walk.png"
const CAST_SHEET := "res://art/units/halowisp/cast.png"
## One frame of a sheet: 8 frames across, UnitSprite.DIRECTIONS down.
const CELL := 92.0
const FRAMES := 8
## The part of a frame he fills (with room to bob).
const CROP := Rect2(17, 19, 60, 54)
const WALK_FPS := 8.0
const CAST_FPS := 10.0
const BOB_SECONDS := 2.2

var facing: String = "south":
	set(value):
		facing = value
		queue_redraw()
## Whole screen pixels per art pixel.
var zoom: int = 2:
	set(value):
		zoom = value
		custom_minimum_size = size_at(value)
		size = custom_minimum_size
		queue_redraw()

var _time: float = 0.0
## Seconds into the cast, below 0 when he is not casting.
var _cast_time: float = -1.0
var _walk: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _cast: Texture2D


func _init(pixels: int = 2) -> void:
	_walk = load(WALK_SHEET)
	_cast = load(CAST_SHEET)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	zoom = pixels


static func size_at(pixels: int) -> Vector2:
	return CROP.size * pixels


func cast() -> void:
	_cast_time = 0.0
	queue_redraw()


func is_casting() -> bool:
	return _cast_time >= 0.0


func advance(delta: float) -> void:
	_time += delta
	if is_casting():
		_cast_time += delta
		if _cast_time >= FRAMES / CAST_FPS:
			_cast_time = -1.0
	queue_redraw()


## Unseen, he waits: a cast is not lost while he is hidden.
func _process(delta: float) -> void:
	if is_visible_in_tree():
		advance(delta)


func _draw() -> void:
	var frame := int(_cast_time * CAST_FPS) if is_casting() else int(_time * WALK_FPS) % FRAMES
	var row := maxi(UnitSprite.DIRECTIONS.find(facing), 0)
	var bob := roundf(sin(_time * TAU / BOB_SECONDS) * 1.4) * zoom
	draw_texture_rect_region(_cast if is_casting() else _walk,
			Rect2(-CROP.position * zoom + Vector2(0, bob), Vector2(CELL, CELL) * zoom),
			Rect2(Vector2(frame, row) * CELL, Vector2(CELL, CELL)))
