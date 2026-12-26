class_name HaloWispFigure
extends Control
## HaloWisp, the mascot, as a screen element: flaps and bobs facing one way, on his own clock
## (`advance`); `cast` plays his cast once (the gold flash). The control is as big as the figure;
## the mouse goes through it. With a `look` he wears the props of one of his Legendary cards (painted
## for the south row only): one sheet per look, the front frame and the frame behind him.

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
const LOOK_PATH := "res://art/units/halowisp/looks/%s.png"
## How far (art pixels) his body moves per frame of the south row, so props stay on it.
const WALK_DY: Array[int] = [0, -1, -2, -2, -2, -1, 0, 1]
const CAST_DY: Array[int] = [0, -1, -1, -1, 0, 0, 1, 1]
## The middle of his body in a frame: he tilts around it.
const BODY := Vector2(46, 50)
const CAPE_TOP := 45 ## From this row down, what is behind him waves (a look with a cape).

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

## &"drunk", &"adhd", &"saint", &"sexy" or nothing.
var look: StringName = &"":
	set(value):
		look = value
		_look = load(LOOK_PATH % value) if value != &"" else null
		queue_redraw()
## Radians he leans over.
var tilt: float = 0.0:
	set(value):
		tilt = value
		queue_redraw()

var _look: Texture2D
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


## Where a pixel of the frame is now, in the control's own place.
func art_to_local(art: Vector2) -> Vector2:
	var at := (art - CROP.position) * zoom + Vector2(0, _bob() + _body_dy() * zoom)
	var pivot := (BODY - CROP.position) * zoom
	return pivot + (at - pivot).rotated(tilt)


## Draws him as he is now on `canvas`, `origin` the top left of the control (afterimages).
func paint(canvas: CanvasItem, origin: Vector2, color: Color = Color.WHITE) -> void:
	var frame := _frame()
	var row := maxi(UnitSprite.DIRECTIONS.find(facing), 0)
	var pivot := (BODY - CROP.position) * zoom
	canvas.draw_set_transform(origin + pivot, tilt)
	var place := Rect2(-CROP.position * zoom + Vector2(0, _bob()) - pivot, Vector2(CELL, CELL) * zoom)
	var worn := place
	worn.position.y += _body_dy() * zoom
	var dressed := _look != null and facing == "south"
	if dressed:
		_paint_behind(canvas, worn, color)
	canvas.draw_texture_rect_region(_cast if is_casting() else _walk, place,
			Rect2(Vector2(frame, row) * CELL, Vector2(CELL, CELL)), color)
	if dressed:
		canvas.draw_texture_rect_region(_look, worn, Rect2(0, 0, CELL, CELL), color)
	canvas.draw_set_transform(Vector2.ZERO)


## In strips of two art rows, each a whole art pixel aside: the cape waves, more lower down.
func _paint_behind(canvas: CanvasItem, place: Rect2, color: Color) -> void:
	var waves := look == &"saint"
	for y in range(0, int(CELL), 2):
		var aside := 0.0
		if waves and y > CAPE_TOP:
			aside = roundf(sin(_time * 5.0 - y * 0.22) * (y - CAPE_TOP) / 11.0)
		canvas.draw_texture_rect_region(_look,
				Rect2(place.position + Vector2(aside, y) * zoom, Vector2(CELL, 2) * zoom),
				Rect2(CELL, y, CELL, 2), color)


func _frame() -> int:
	return int(_cast_time * CAST_FPS) if is_casting() else int(_time * WALK_FPS) % FRAMES


func _bob() -> float:
	return roundf(sin(_time * TAU / BOB_SECONDS) * 1.4) * zoom


func _body_dy() -> int:
	return (CAST_DY if is_casting() else WALK_DY)[mini(_frame(), FRAMES - 1)]


func _draw() -> void:
	paint(self, Vector2.ZERO)
