class_name PerfectFx
extends Control
## PERFECT (DUMMY, drawn in code around the HaloWisp sheets): one card reached the maximum on an Elite
## or boss, HaloWisp says PERFECT! with a sassy line under it. One of seven looks (perfect_looks.gd),
## never the same look or line twice in a row. It runs in real time, holds nothing and frees itself.
## The words are drawn on a 320x180 layer four times enlarged, the line in dots of 3 px.

const Letters := preload("res://scripts/ui/fx/perfect_letters.gd")
const Looks := preload("res://scripts/ui/fx/perfect_looks.gd")
const LOOKS: Array[String] = ["letters", "bang", "trail", "close", "rain", "slots", "carry"]
const WALK_SHEET := "res://art/units/halowisp/walk.png"
const CAST_SHEET := "res://art/units/halowisp/cast.png"
const CELL := 92 ## One frame of a sheet; the rows are UnitSprite.DIRECTIONS.
const PIXEL := 4 ## Screen pixels of one pixel of the word.
const DOT := 3 ## Screen pixels of one dot of the line.
const LAYER := Vector2i(320, 180)
const LINE_LAYER := Vector2i(428, 241)
const DUSK := Color("140822")
const GOLD := Color("ffd36b")
const LINE_INK := Color("fffbe6")
const LINE_EDGE := Color("1a0c1c")
const TYPE_SPEED := 38.0 ## Characters of the line per second.
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

static var _rng := RandomNumberGenerator.new()
static var _last_look := -1
static var _last_line := ""

var time := 0.0
var look := 0 ## Index in LOOKS.
var line := ""
var word: Letters.Word
var _walk: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _cast: Texture2D
var _discs := {} ## radius -> ImageTexture
var _layer := Image.create(LAYER.x, LAYER.y, false, Image.FORMAT_RGBA8)
var _layer_shown: ImageTexture
var _layer_key := ""
var _text := Image.create(LINE_LAYER.x, LINE_LAYER.y, false, Image.FORMAT_RGBA8)
var _text_shown: ImageTexture
var _text_key := ""
var _dots := PackedVector2Array() ## The line, in screen pixels.
var _dot_char := PackedInt32Array()
var _dot_luck := PackedFloat32Array()
var _dot_drift := PackedFloat32Array()
var _shift := Vector2.ZERO ## Screen shake.
var _origin := Vector2i.ZERO ## Of the line's dot grid.


## A look (index in LOOKS) and a line for tests and films; left out, both are random.
func _init(p_look: int = -1, p_line: String = "", target_dead: bool = false) -> void:
	name = "PerfectFx"
	look = p_look if p_look >= 0 else _other_look()
	line = p_line if p_line != "" else _other_line(target_dead)
	_last_look = look
	_last_line = line
	word = Looks.build(look)
	_walk = load(WALK_SHEET)
	_cast = load(CAST_SHEET)
	_layer_shown = ImageTexture.create_from_image(_layer)
	_text_shown = ImageTexture.create_from_image(_text)
	_set_line()
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 40


static func _other_look() -> int:
	var pick := _rng.randi_range(0, LOOKS.size() - (1 if _last_look < 0 else 2))
	return pick + 1 if _last_look >= 0 and pick >= _last_look else pick


static func _other_line(target_dead: bool) -> String:
	var lines := PerfectLines.fitting(target_dead)
	lines.erase(_last_line)
	return lines[_rng.randi_range(0, lines.size() - 1)]


## The rows of a line as this look shows it.
static func rows_of(p_look: int, text: String) -> PackedStringArray:
	return Letters.wrap(text, Looks.most_in_a_row(p_look))


## Where the line lies with this look, in screen pixels.
static func line_rect(p_look: int, text: String) -> Rect2:
	var rows := rows_of(p_look, text)
	var at := Looks.line_at(p_look)
	var rect := Rect2()
	for j in rows.size():
		var wide := rows[j].length() * 24.0
		var row := Rect2(at.x - wide * 0.5 if at.x > 0 else 104.0, at.y + j * 48, wide, 16 * DOT)
		rect = row if j == 0 else rect.merge(row)
	return rect


func seconds() -> float:
	return Looks.seconds(look)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	time += delta
	if time >= seconds():
		queue_free()
	queue_redraw()


func _draw() -> void:
	_shift = Looks.shake(look, time)
	var dim := Looks.dim(look)
	# The player plays on: the dusk half lifts after a moment.
	var dusk := 0.6 * phase(time, dim[0], dim[1]) * (1.0 - phase(time, dim[2], dim[3])) \
		* (1.0 - 0.5 * phase(time, 1.5, 2.5))
	draw_rect(Rect2(-Vector2(40, 40), size + Vector2(80, 80)), Color(DUSK, dusk))
	Looks.draw(self)
	_draw_line()
	var flash := Looks.flash(look, time)
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.965, 0.847, flash))


# ---------------------------------------------------------------- what the looks draw with


static func phase(t: float, from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)


static func ease_out(v: float) -> float:
	return 1.0 - pow(1.0 - v, 3.0)


## Alpha in steps, like old games.
static func stepped(a: float) -> float:
	return roundf(clampf(a, 0.0, 1.0) * 5.0) / 5.0


## One pixel (or a few) of the layer, straight to the screen.
func dot(x: float, y: float, color: Color, alpha: float = 1.0, side: int = 1) -> void:
	alpha = stepped(alpha)
	if alpha > 0.0:
		draw_rect(Rect2(Vector2(roundf(x), roundf(y)) * PIXEL + _shift, Vector2.ONE * side * PIXEL), Color(color, alpha))


## One frame of HaloWisp with its middle at x, y of the layer.
func wisp(x: float, y: float, row: int, frame: int, scale_by: int = 1, casting: bool = false,
		tint: Color = Color.WHITE) -> void:
	var drawn := Vector2.ONE * CELL * scale_by * PIXEL
	var at := Vector2(roundf(x - 46.0 * scale_by), roundf(y - 46.0 * scale_by)) * PIXEL + _shift
	draw_texture_rect_region(_cast if casting else _walk, Rect2(at, drawn),
		Rect2((frame & 7) * CELL, row * CELL, CELL, CELL), tint)


func glow(x: float, y: float, radius: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	for i in range(3, 0, -1):
		var r := roundi(radius * (0.55 + i * 0.22))
		if not _discs.has(r):
			_discs[r] = _disc(r)
		var at := (Vector2(roundf(x), roundf(y)) - Vector2(r, r)) * PIXEL + _shift
		draw_texture_rect(_discs[r], Rect2(at, Vector2.ONE * r * 2 * PIXEL), false, Color(GOLD, alpha * 0.13))


static func _disc(r: int) -> ImageTexture:
	var image := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		var half := roundi(sqrt(maxf(0.0, r * r - pow(y + 0.5 - r, 2.0))))
		image.fill_rect(Rect2i(r - half, y, half * 2, 1), Color.WHITE)
	return ImageTexture.create_from_image(image)


## The layer of the word. A look that gives the same `key` as last frame stands still:
## then it returns null and the picture of last frame is shown again. Without a key it moves,
## and is painted 30 times a second.
func paint(key: String = "") -> Image:
	if key == "":
		key = str(int(time * 30.0))
	if key == _layer_key:
		return null
	_layer_key = key
	_layer.fill(Color(0, 0, 0, 0))
	return _layer


func put(x: float, y: float, color: Color, alpha: float = 1.0, side: int = 1) -> void:
	alpha = roundf(clampf(alpha, 0.0, 1.0) * 5.0) * 0.2
	if alpha <= 0.0:
		return
	var at := Vector2i(roundi(x), roundi(y))
	color.a = alpha
	if side > 1:
		_layer.fill_rect(Rect2i(at, Vector2i(side, side)), color)
	elif at.x >= 0 and at.y >= 0 and at.x < LAYER.x and at.y < LAYER.y:
		_layer.set_pixelv(at, color)


## Puts the layer on the screen, here in the order of drawing.
func show_layer(changed: bool = true) -> void:
	if changed:
		_layer_shown.update(_layer)
	draw_texture_rect(_layer_shown, Rect2(_shift, Vector2(LAYER * PIXEL)), false)


# ---------------------------------------------------------------- the line


func _set_line() -> void:
	var rows := rows_of(look, line)
	var at := Looks.line_at(look)
	var rng := RandomNumberGenerator.new()
	rng.seed = line.hash()
	var count := 0
	for j in rows.size():
		var row := rows[j]
		var x0 := int(at.x) - row.length() * 12 if at.x > 0 else 104
		if j == 0:
			_origin = Vector2i(posmod(x0, DOT) - DOT, posmod(int(at.y), DOT) - DOT)
		for i in row.length():
			var glyph: Array = Letters.TEXT.get(row[i], [0])
			for k in range(1, glyph.size()):
				for x in 12:
					if int(glyph[k]) & (1 << x):
						_dots.append(Vector2(x0 + i * 24 + x * DOT, at.y + j * 48 + (int(glyph[0]) + k - 1) * DOT))
						_dot_char.append(count)
						_dot_luck.append(rng.randf())
						_dot_drift.append(rng.randf())
			count += 1


func _draw_line() -> void:
	var say := Looks.say(look)
	if time < say.x:
		return
	var typed := (time - say.x) * TYPE_SPEED
	var still := time < say.y and typed > line.length() + 2
	# Half a beat after the word, so both are seldom painted in one frame.
	var key := "still" if still else str(int(time * 30.0 + 0.5))
	if key != _text_key:
		_text_key = key
		_paint_line(typed, say.y)
		_text_shown.update(_text)
	draw_texture_rect(_text_shown, Rect2(Vector2(_origin), Vector2(LINE_LAYER * DOT)), false)


## Typed from the left; after `gone` it leaves the way its look does.
func _paint_line(typed: float, gone: float) -> void:
	_text.fill(Color(0, 0, 0, 0))
	var places: Array[Vector2i] = []
	var colors := PackedColorArray()
	var middle := line_rect(look, line).get_center()
	for n in _dots.size():
		if _dot_char[n] > typed:
			break
		var moved := Looks.leave(look, _dots[n], _dot_luck[n], _dot_drift[n], time, gone, middle)
		var alpha := stepped(moved.z)
		if alpha <= 0.0:
			continue
		var at := Vector2i(((Vector2(moved.x, moved.y) - Vector2(_origin)) / DOT).floor())
		var color := GOLD if typed - _dot_char[n] < 1.5 else LINE_INK
		color.a = alpha
		places.append(at)
		colors.append(color)
		if alpha >= 1.0:
			_text.fill_rect(Rect2i(at - Vector2i.ONE, Vector2i(3, 4)), LINE_EDGE)
	for n in places.size():
		var at := places[n]
		if at.x >= 0 and at.y >= 0 and at.x < LINE_LAYER.x and at.y < LINE_LAYER.y:
			_text.set_pixelv(at, colors[n])
