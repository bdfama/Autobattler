extends RefCounted
## A spoken line in pixel letters (PerfectFx, CheerFx): VT323 dots of 3 px with a dark edge, typed
## from the left, leaving the way the caller says.

const Letters := preload("res://scripts/ui/fx/perfect_letters.gd")
const DOT := 3 ## Screen pixels of one dot.
const LAYER := Vector2i(428, 241)
const NEW_INK := Color("ffd36b") ## The letter that is being typed.
const INK := Color("fffbe6")
const EDGE := Color("1a0c1c")
const ROW := 48 ## Screen pixels from one row to the next.

var _image := Image.create(LAYER.x, LAYER.y, false, Image.FORMAT_RGBA8)
var _shown: ImageTexture
var _dots := PackedVector2Array() ## The line, in screen pixels.
var _dot_char := PackedInt32Array()
var _dot_luck := PackedFloat32Array()
var _dot_drift := PackedFloat32Array()
var _origin := Vector2i.ZERO ## Of the dot grid.


## Each row is centred on `at.x`; with `at.x` 0 they start at x 104.
func _init(rows: PackedStringArray, at: Vector2, seed_of: int) -> void:
	_shown = ImageTexture.create_from_image(_image)
	_origin = Vector2i(posmod(_left(rows[0], at.x), DOT) - DOT, posmod(int(at.y), DOT) - DOT)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of
	var count := 0
	for j in rows.size():
		var row := rows[j]
		var x0 := _left(row, at.x)
		for i in row.length():
			var glyph: Array = Letters.TEXT.get(row[i], [0])
			for k in range(1, glyph.size()):
				for x in 12:
					if int(glyph[k]) & (1 << x):
						_dots.append(Vector2(x0 + i * 24 + x * DOT, at.y + j * ROW + (int(glyph[0]) + k - 1) * DOT))
						_dot_char.append(count)
						_dot_luck.append(rng.randf())
						_dot_drift.append(rng.randf())
			count += 1


static func _left(row: String, middle: float) -> int:
	return int(middle) - row.length() * 12 if middle > 0 else 104


## Where the rows lie, in screen pixels.
static func rect_of(rows: PackedStringArray, at: Vector2) -> Rect2:
	var rect := Rect2()
	for j in rows.size():
		var row := Rect2(_left(rows[j], at.x), at.y + j * ROW, rows[j].length() * 24.0, 16 * DOT)
		rect = row if j == 0 else rect.merge(row)
	return rect


## `typed` characters are there. `leave` (place, luck, drift) gives where a dot is now (x, y)
## and how much of it is left (z).
func paint(typed: float, leave: Callable) -> void:
	_image.fill(Color(0, 0, 0, 0))
	var places: Array[Vector2i] = []
	var colors := PackedColorArray()
	for n in _dots.size():
		if _dot_char[n] > typed:
			break
		var moved: Vector3 = leave.call(_dots[n], _dot_luck[n], _dot_drift[n])
		var alpha := roundf(clampf(moved.z, 0.0, 1.0) * 5.0) / 5.0 # In steps, like old games.
		if alpha <= 0.0:
			continue
		var at := Vector2i(((Vector2(moved.x, moved.y) - Vector2(_origin)) / DOT).floor())
		var color := NEW_INK if typed - _dot_char[n] < 1.5 else INK
		color.a = alpha
		places.append(at)
		colors.append(color)
		if alpha >= 1.0:
			_image.fill_rect(Rect2i(at - Vector2i.ONE, Vector2i(3, 4)), EDGE)
	for n in places.size():
		var at := places[n]
		if at.x >= 0 and at.y >= 0 and at.x < LAYER.x and at.y < LAYER.y:
			_image.set_pixelv(at, colors[n])
	_shown.update(_image)


func draw(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(_shown, Rect2(Vector2(_origin), Vector2(LAYER * DOT)), false)
