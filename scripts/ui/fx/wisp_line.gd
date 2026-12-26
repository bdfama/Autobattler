extends Control
## HaloWisp flies by and says a line in pixel letters (CheerFx, DetonateSayFx). The line leaves like one
## of the lines of PERFECT. Real time, holds nothing, takes no clicks and frees itself.

const Letters := preload("res://scripts/ui/fx/perfect_letters.gd")
const Looks := preload("res://scripts/ui/fx/perfect_looks.gd")
const PixelLine := preload("res://scripts/ui/fx/pixel_line.gd")
const LOOKS := 7 ## One per way a line of PERFECT leaves; odd ones fly in from the right.
const SECONDS := 3.3
const SAY := 0.45 ## The line is typed from here on.
const GONE := 2.1 ## From here on it leaves.
const TYPE_SPEED := 38.0 ## Characters per second.
const ZOOM := 3
const HIGH := 172.0 ## His middle where he is highest.

var time := 0.0
var look := 0
var line := ""
var lasts := SECONDS
var say_at := SAY
var gone := GONE
## While it says true he is not seen (a panel is open); the time runs on.
var covered := Callable()
var _figure: HaloWispFigure
var _text: PixelLine
var _line_rect := Rect2()
var _text_key := ""


## Rows about as long as each other: no single word left under a full one.
static func balanced(text: String, most_in_a_row: int) -> PackedStringArray:
	var rows := Letters.wrap(text, most_in_a_row)
	var most := most_in_a_row - 1
	while rows.size() > 1:
		var narrower := Letters.wrap(text, most)
		if narrower.size() > rows.size():
			break
		rows = narrower
		most -= 1
	return rows


func _setup(p_look: int, p_line: String, rows: PackedStringArray, line_at: Vector2) -> void:
	look = p_look
	line = p_line
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 39
	_text = PixelLine.new(rows, line_at, line.hash())
	_line_rect = PixelLine.rect_of(rows, line_at)
	_figure = HaloWispFigure.new(ZOOM)
	add_child(_figure)
	_place()


func _ready() -> void:
	_figure.set_process(false) # He moves on the clock of this effect.


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	time += delta
	if time >= lasts:
		queue_free()
		return
	visible = not (covered.is_valid() and covered.call())
	_figure.advance(delta)
	if time - delta < 0.8 and time >= 0.8:
		_figure.cast()
	_place()
	queue_redraw()


## In from the side, slow over the line, and on to the other side, in a small arc.
func _place() -> void:
	var x: float
	var on_from := gone + 0.2
	if time < 0.7:
		x = lerpf(-120.0, 570.0, PerfectFx.ease_out(time / 0.7))
	elif time < on_from:
		x = lerpf(570.0, 710.0, (time - 0.7) / (on_from - 0.7))
	else:
		x = lerpf(710.0, 1400.0, pow(PerfectFx.phase(time, on_from, lasts - 0.2), 2.0))
	var y := HIGH + 60.0 * pow((x - 640.0) / 760.0, 2.0)
	var from_right := look % 2 == 1
	if from_right:
		x = 1280.0 - x
	_figure.facing = "south" if time > 0.55 and time < on_from else ("west" if from_right else "east")
	_figure.position = (Vector2(x, y) - HaloWispFigure.size_at(ZOOM) * 0.5).round()


func _draw() -> void:
	if time < say_at:
		return
	var typed := (time - say_at) * TYPE_SPEED
	var key := "still" if time < gone and typed > line.length() + 2 else str(int(time * 30.0))
	if key != _text_key:
		_text_key = key
		var middle := _line_rect.get_center()
		_text.paint(typed, func(at: Vector2, luck: float, drift: float) -> Vector3:
			return Looks.leave(look, at, luck, drift, time, gone, middle))
	_text.draw(self)
