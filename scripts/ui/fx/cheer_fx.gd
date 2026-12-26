class_name CheerFx
extends Control
## Cheer (DUMMY, the HaloWisp figure and a line in pixels): one blow of your side killed several
## enemies, HaloWisp flies by and for once says something nice. The line leaves like one of the lines
## of PERFECT. Real time, holds nothing, takes no clicks and frees itself. Never beside PerfectFx.

const Letters := preload("res://scripts/ui/fx/perfect_letters.gd")
const Looks := preload("res://scripts/ui/fx/perfect_looks.gd")
const PixelLine := preload("res://scripts/ui/fx/pixel_line.gd")
const LOOKS := 7 ## One per way a line of PERFECT leaves; odd ones fly in from the right.
const SECONDS := 3.3
const SAY := 0.45 ## The line is typed from here on.
const GONE := 2.1 ## From here on it leaves.
const TYPE_SPEED := 38.0 ## Characters per second.
const MOST_IN_A_ROW := 26
const LINE_AT := Vector2(640, 264) ## Under him, above the middle of the screen.
const ZOOM := 3
const HIGH := 172.0 ## His middle where he is highest.

static var _rng := RandomNumberGenerator.new()
static var _last_look := -1
static var _last_line := ""

var time := 0.0
var look := 0
var line := ""
## While it says true he is not seen (a panel is open); the time runs on.
var covered := Callable()
var _figure: HaloWispFigure
var _text: PixelLine
var _text_key := ""


## `david`: the player is David, so his own lines come up too. A look and a line for tests and
## films; left out, both are random.
func _init(david: bool = false, p_look: int = -1, p_line: String = "") -> void:
	name = "CheerFx"
	look = p_look if p_look >= 0 else _other_look()
	line = p_line if p_line != "" else _other_line(david)
	_last_look = look
	_last_line = line
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 39
	_text = PixelLine.new(rows_of(line), LINE_AT, line.hash())
	_figure = HaloWispFigure.new(ZOOM)
	add_child(_figure)
	_place()


func _ready() -> void:
	_figure.set_process(false) # He moves on the clock of this effect.


static func _other_look() -> int:
	var pick := _rng.randi_range(0, LOOKS - (1 if _last_look < 0 else 2))
	return pick + 1 if _last_look >= 0 and pick >= _last_look else pick


static func lines_for(david: bool) -> Array[String]:
	var lines: Array[String] = CheerLines.ANYONE.duplicate()
	if david:
		lines.append_array(CheerLines.DAVID)
	return lines


static func _other_line(david: bool) -> String:
	var lines := lines_for(david)
	lines.erase(_last_line)
	return lines[_rng.randi_range(0, lines.size() - 1)]


## Rows about as long as each other: no single word left under a full one.
static func rows_of(text: String) -> PackedStringArray:
	var rows := Letters.wrap(text, MOST_IN_A_ROW)
	var most := MOST_IN_A_ROW - 1
	while rows.size() > 1:
		var narrower := Letters.wrap(text, most)
		if narrower.size() > rows.size():
			break
		rows = narrower
		most -= 1
	return rows


## Where the line lies, in screen pixels.
static func line_rect(text: String) -> Rect2:
	return PixelLine.rect_of(rows_of(text), LINE_AT)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	time += delta
	if time >= SECONDS:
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
	if time < 0.7:
		x = lerpf(-120.0, 570.0, PerfectFx.ease_out(time / 0.7))
	elif time < 2.3:
		x = lerpf(570.0, 710.0, (time - 0.7) / 1.6)
	else:
		x = lerpf(710.0, 1400.0, pow(PerfectFx.phase(time, 2.3, SECONDS - 0.2), 2.0))
	var y := HIGH + 60.0 * pow((x - 640.0) / 760.0, 2.0)
	var from_right := look % 2 == 1
	if from_right:
		x = 1280.0 - x
	_figure.facing = "south" if time > 0.55 and time < 2.3 else ("west" if from_right else "east")
	_figure.position = (Vector2(x, y) - HaloWispFigure.size_at(ZOOM) * 0.5).round()


func _draw() -> void:
	if time < SAY:
		return
	var typed := (time - SAY) * TYPE_SPEED
	var key := "still" if time < GONE and typed > line.length() + 2 else str(int(time * 30.0))
	if key != _text_key:
		_text_key = key
		var middle := line_rect(line).get_center()
		_text.paint(typed, func(at: Vector2, luck: float, drift: float) -> Vector3:
			return Looks.leave(look, at, luck, drift, time, GONE, middle))
	_text.draw(self)
