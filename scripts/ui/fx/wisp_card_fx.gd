class_name WispCardFx
extends Control
## The shows of the four HaloWisp Legendary cards (DUMMY: his walk sheet, a sheet of props per look
## and the rest in code): he arrives drunk, hyper or holy, or turns himself into a woman in beachwear
## for a moment, and says a line in pixel
## letters. Drawn from its own clock (`advance`), real time, holds nothing, takes no clicks and frees
## itself. The drunk one can `stay` small on the field, `cast_at` a point and `leave`.

const Looks := preload("res://scripts/ui/fx/perfect_looks.gd")
const PixelLine := preload("res://scripts/ui/fx/pixel_line.gd")
const WispLine := preload("res://scripts/ui/fx/wisp_line.gd")

const KINDS: Array[StringName] = [&"drunk", &"adhd", &"saint", &"sexy"]
const LINES := {
	&"drunk": ["I only had one. Barrel.", "The floor started it.", "Which one of you is the enemy?",
			"I cast better like this. Allegedly."],
	&"adhd": ["Sorry, what? Anyway, prices!", "I tidied your hand. You're welcome.",
			"Ooh, shiny. Where was I?", "I had an idea. I had nine."],
	&"saint": ["Behold. Try not to drool.", "I am holy now. Do not touch.",
			"Finally, a deck with standards.", "Kneel. Or don't. I'm floating."],
	&"sexy": ["Not a word about this.", "He bought it. They always do.",
			"It's called acting.", "Same wisp. Better disguise."],
}
const SECONDS := 3.5
const SEXY_SECONDS := 4.2 ## The disguise takes a little longer.
const SAY := 0.5
const GONE := 2.8 ## The line leaves from here.
const TYPE_SPEED := 40.0
const MOST_IN_A_ROW := 26
const LINE_AT := Vector2(640, 388)
const ZOOM := 4
const SMALL := 2
const MIDDLE := Vector2(640, 232) ## Where his middle is when he stands in the show.
const STAY_AT := Vector2(214, 330) ## The drunk one, beside your side of the field.
const BOLT_SECONDS := 0.45
## The disguise: six frames side by side (idle, wave, wave, sunglasses, hand at her mouth, hand out).
const LADY_SHEET := "res://art/units/halowisp/looks/beach.png"
const LADY_CELL := Vector2(80, 120)
const LADY_ZOOM := 2
const LADY_AT := Vector2(560, 142) ## Top left of her frame on the screen.
const CHANGE := 1.15 ## He is gone in the smoke from here.
const BACK := 3.45 ## And is himself again from here.
const TOPPLE_SECONDS := 0.9
const DOT := 4.0 ## Screen pixels of one pixel of the code-drawn bits.
const PUFF_SECONDS := 0.6
const HEART := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
const STAR := ["..#..", ".###.", "#####", ".###.", ".#.#."]
const BUBBLE := [".###.", "#+..#", "#...#", "#...#", ".###."]
const DIGITS := [["###", "#.#", "#.#", "#.#", "###"], [".#.", "##.", ".#.", ".#.", "###"],
		["###", "..#", "###", "#..", "###"]]
const DIGIT_COLORS: Array[Color] = [Color("6dff9a"), Color("ffd36b"), Color("ff7a8a")]
const BOLT_COLORS: Array[Color] = [Color("ff6a3c"), Color("4fc8ff"), Color("7ee05a"), Color("b56bff"),
		Color("ffe36b")]
const GOLD := Color("ffcf4a")
const PINK := Color("ff5fa2")
const EDGE := Color("1a0c1c")
## The zips of the hyper one: (seconds, x, y).
const ZIPS: Array[Vector3] = [Vector3(0.0, -200, 220), Vector3(0.17, 1120, 170),
		Vector3(0.34, 170, 280), Vector3(0.51, 1090, 310), Vector3(0.66, 210, 150),
		Vector3(0.81, 1050, 230), Vector3(0.95, 230, 240), Vector3(1.12, 640, 232)]

static var _rng := RandomNumberGenerator.new()
static var _last := {}

var kind: StringName
var line := ""
var time := 0.0
## Where the hearts of the swimsuit one go.
var target := Vector2(905, 235)
## While it says true it is not seen (a panel is open); the time runs on.
var covered := Callable()

var _figure: HaloWispFigure
var _lady: Texture2D
var _front := Control.new() ## Effects in front of him.
var _text: PixelLine
var _stays := false
var _leaving := -1.0 ## Seconds since he started to topple, below 0 before.
var _told_to_leave := false
var _calm := 0.0 ## Seconds without a bolt in the air.
var _bolts: Array[Dictionary] = []


## `p_line` for tests and films; left out, a line of the card that is not the last one.
func _init(p_kind: StringName = &"drunk", p_line: String = "") -> void:
	name = "WispCardFx"
	kind = p_kind
	line = p_line if p_line != "" else _other_line(p_kind)
	_last[p_kind] = line
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 39
	_text = PixelLine.new(WispLine.balanced(line, MOST_IN_A_ROW), LINE_AT, line.hash())
	_figure = HaloWispFigure.new(ZOOM)
	if kind == &"sexy":
		_lady = load(LADY_SHEET)
	else:
		_figure.look = kind
	add_child(_figure)
	_front.size = size
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)
	_move()


static func _other_line(p_kind: StringName) -> String:
	var lines: Array = LINES[p_kind].duplicate()
	lines.erase(_last.get(p_kind, ""))
	return lines[_rng.randi_range(0, lines.size() - 1)]


func _ready() -> void:
	_figure.set_process(false) # He moves on the clock of this effect.


func _process(delta: float) -> void:
	advance(delta)


## After the show he does not go: small and swaying beside your side until `leave`.
func stay() -> void:
	_stays = true


func is_small() -> bool:
	return _stays and time >= SECONDS


## How long the show of this card lasts.
func seconds() -> float:
	return SEXY_SECONDS if kind == &"sexy" else SECONDS


## True while he is the woman and not himself.
func is_disguised() -> bool:
	return kind == &"sexy" and time >= CHANGE and time < BACK


## A bolt of a random colour from him to `point`.
func cast_at(point: Vector2) -> void:
	_bolts.append({"to": point, "age": 0.0,
			"color": BOLT_COLORS[_rng.randi_range(0, BOLT_COLORS.size() - 1)]})
	_figure.cast()


## Small: topples off once his last bolt has landed. Still in his show: does not stay after it.
func leave() -> void:
	if is_small():
		_told_to_leave = true
	else:
		_stays = false


## A cast while he is still flying in: he is nearly there at once, so the bolt comes from him.
func hurry() -> void:
	if time < 0.7:
		time = 0.7
		_move()


## Straight to the small one, without the show.
func skip_show() -> void:
	time = maxf(time, SECONDS)
	_move()


func advance(delta: float) -> void:
	var before := time
	time += delta
	if _leaving >= 0.0:
		_leaving += delta
	if (not _stays and time >= seconds()) or _leaving >= TOPPLE_SECONDS:
		queue_free()
		return
	visible = not (covered.is_valid() and covered.call())
	for bolt in _bolts:
		bolt["age"] += delta
	_bolts = _bolts.filter(func(bolt: Dictionary) -> bool: return bolt["age"] < BOLT_SECONDS)
	_figure.advance(delta)
	_calm = _calm + delta if _bolts.is_empty() else 0.0
	if _told_to_leave and _leaving < 0.0 and _calm >= 0.2:
		_leaving = 0.0
	if is_small() and is_in_group(&"wisp_show"):
		remove_from_group(&"wisp_show") # Only the big show holds the stage.
		name = "WispDrunk"
	if _crossed(before, 2.3) and kind == &"drunk":
		_figure.cast()
	if _crossed(before, 1.7) and kind == &"saint":
		_figure.cast()
	_move()
	queue_redraw()
	_front.queue_redraw()


func _crossed(before: float, mark: float) -> bool:
	return before < mark and time >= mark


# --- where he is ---

func _move() -> void:
	var zoom := ZOOM
	var at := MIDDLE
	var tilt := 0.0
	if is_small():
		zoom = SMALL
		at = STAY_AT + Vector2(sin(time * 1.7) * 10.0, sin(time * 3.1) * 5.0)
		tilt = sin(time * 2.3) * 0.22
		if _leaving >= 0.0:
			var fall := _leaving / TOPPLE_SECONDS
			at += Vector2(-150.0 * fall, -60.0 * fall + 520.0 * fall * fall)
			tilt -= fall * 5.0
	else:
		match kind:
			&"drunk":
				if time < 1.0:
					var v := PerfectFx.ease_out(time / 1.0)
					at = Vector2(lerpf(-140.0, MIDDLE.x, v), MIDDLE.y + sin(time * 10.0) * 55.0 * (1.0 - v))
				else:
					at += Vector2(sin((time - 1.0) * 3.2) * 46.0, sin((time - 1.0) * 6.4) * 14.0)
				tilt = sin(time * 4.6) * 0.3
				for hiccup in [1.15, 1.7]:
					at.y -= sin(PerfectFx.phase(time, hiccup, hiccup + 0.22) * PI) * 34.0
				var off := pow(PerfectFx.phase(time, 2.85, SECONDS), 2.0)
				var goal := STAY_AT if _stays else Vector2(1420, 330)
				at = at.lerp(goal, off)
				tilt += off * (0.0 if _stays else 1.2)
			&"adhd":
				at = _zip_at(time)
				if time > 1.12 and time < 2.75:
					at = MIDDLE
					tilt = -0.25 if time < 1.4 else (0.25 if time < 1.68 else 0.0)
					if time > 1.75 and time < 2.3:
						at += Vector2(roundf(sin(time * 95.0)) * 8.0, roundf(cos(time * 77.0)) * 4.0)
				elif time >= 2.75:
					var v := pow(PerfectFx.phase(time, 2.75, 3.1), 2.0)
					at = MIDDLE.lerp(Vector2(1500, 160), v)
				else:
					tilt = 0.22 if _zip_at(time + 0.02).x > at.x else -0.22
			&"saint":
				at.y = lerpf(-190.0, MIDDLE.y, PerfectFx.ease_out(PerfectFx.phase(time, 0.0, 1.5)))
				at.y += sin(PerfectFx.phase(time, 1.7, 1.95) * PI) * 22.0
				at.y -= pow(PerfectFx.phase(time, 2.9, SECONDS), 2.0) * 460.0
			&"sexy":
				var come := PerfectFx.ease_out(PerfectFx.phase(time, 0.0, 0.5))
				at.x = lerpf(-140.0, MIDDLE.x, come)
				at.y += sin(time * 10.0) * 24.0 * (1.0 - come)
				if time > 0.55 and time < CHANGE:
					tilt = -0.2 # Chin up, pleased with himself.
				var off := pow(PerfectFx.phase(time, 3.75, SEXY_SECONDS), 2.0)
				at = at.lerp(Vector2(1430, 130), off)
				tilt += off * 0.35
	_figure.zoom = zoom
	_figure.tilt = tilt
	_figure.position = (at - HaloWispFigure.size_at(zoom) * 0.5).round()
	_figure.modulate.a = _fade()
	_figure.visible = not is_disguised()


func _fade() -> float:
	if kind == &"saint" and not is_small():
		return 1.0 - PerfectFx.phase(time, 3.15, SECONDS)
	if kind == &"sexy":
		return minf(PerfectFx.phase(time, 0.0, 0.2), 1.0 - PerfectFx.phase(time, 4.05, SEXY_SECONDS))
	return 1.0


func _zip_at(t: float) -> Vector2:
	for i in range(1, ZIPS.size()):
		if t <= ZIPS[i].x:
			var from := ZIPS[i - 1]
			var v := PerfectFx.phase(t, from.x, ZIPS[i].x)
			return Vector2(lerpf(from.y, ZIPS[i].y, v), lerpf(from.z, ZIPS[i].z, v))
	return MIDDLE


## A pixel of his frame, on the screen.
func _on_him(art: Vector2) -> Vector2:
	return _figure.position + _figure.art_to_local(art)


# --- behind him ---

func _draw() -> void:
	if is_small():
		return
	match kind:
		&"adhd":
			_draw_speed()
		&"saint":
			_draw_beam()
		&"sexy":
			_draw_shadow()


func _draw_speed() -> void:
	var zipping := time < 1.2 or time > 2.78
	if not zipping:
		return
	for i in range(5, 0, -1):
		var then := time - i * 0.035
		var at := _zip_at(then) if time < 1.2 else MIDDLE.lerp(Vector2(1500, 160),
				pow(PerfectFx.phase(then, 2.75, 3.1), 2.0))
		if then < 0.0:
			continue
		_figure.paint(self, (at - _figure.size * 0.5).round(), Color(0.7, 0.9, 1.0, 0.42 - i * 0.065))
	var here := _figure.position + _figure.size * 0.5
	var was := _zip_at(time - 0.05) if time < 1.2 else here - Vector2(100, 0)
	var back := signf(was.x - here.x)
	for i in 9:
		var y := here.y - 80.0 + i * 20.0
		var x := here.x + back * (90.0 + fposmod(i * 67.0 + time * 900.0, 130.0))
		var length := 60.0 + (i * 37) % 90
		_block(self, Rect2(minf(x, x + back * length), y, length, DOT), Color(1, 1, 1, 0.75))


func _draw_beam() -> void:
	var there := PerfectFx.phase(time, 0.0, 0.4) * (1.0 - PerfectFx.phase(time, 2.9, SECONDS))
	for ring in [[150.0, 0.10], [105.0, 0.12], [60.0, 0.14]]:
		var wide: float = ring[0]
		draw_colored_polygon(PackedVector2Array([Vector2(640 - wide * 0.45, 0),
				Vector2(640 + wide * 0.45, 0), Vector2(640 + wide, 362), Vector2(640 - wide, 362)]),
				Color(1.0, 0.92, 0.55, float(ring[1]) * there))
	_oval(self, Vector2(640, 356), Vector2(150, 26), Color(1.0, 0.9, 0.45, 0.35 * there))
	for i in 22:
		var y := fposmod(i * 71.0 + time * (40.0 + i % 4 * 18.0), 350.0)
		var x := 640.0 + sin(i * 12.9) * (50.0 + y * 0.25)
		_block(self, Rect2(x, y, DOT, DOT), Color(1.0, 0.97, 0.75, there))
	var halo := _on_him(Vector2(46, 27))
	for i in 10:
		var way := Vector2.from_angle(i * TAU / 10.0 + time * 0.8)
		var reach := 62.0 + 16.0 * sin(time * 9.0 + i * 2.0)
		for step in range(48, int(reach) + 12, 8):
			_block(self, Rect2(halo + way * Vector2(step, step * 0.55), Vector2(DOT, DOT)),
					Color(1.0, 0.9, 0.4, there))


func _draw_shadow() -> void:
	if is_disguised():
		_oval(self, LADY_AT + Vector2(40, 117) * LADY_ZOOM, Vector2(46, 9), Color(0, 0, 0, 0.35))


# --- in front of him ---

func _draw_front() -> void:
	for bolt in _bolts:
		_draw_bolt(bolt)
	if not is_small():
		match kind:
			&"drunk":
				_draw_drunk()
			&"adhd":
				_draw_hyper()
			&"saint":
				_draw_blessing()
			&"sexy":
				_draw_disguise()
		_draw_line()


func _draw_line() -> void:
	var say := 1.5 if kind == &"sexy" else SAY
	var gone := 3.6 if kind == &"sexy" else GONE
	if time < say:
		return
	var middle := PixelLine.rect_of(WispLine.balanced(line, MOST_IN_A_ROW), LINE_AT).get_center()
	var look := KINDS.find(kind) * 2 % WispLine.LOOKS
	_text.paint((time - say) * TYPE_SPEED, func(at: Vector2, luck: float, drift: float) -> Vector3:
		return Looks.leave(look, at, luck, drift, time, gone, middle))
	_text.draw(_front)


func _draw_bolt(bolt: Dictionary) -> void:
	var from := _on_him(Vector2(63, 48))
	var to: Vector2 = bolt["to"]
	var color: Color = bolt["color"]
	var v: float = bolt["age"] / BOLT_SECONDS
	var head := minf(v / 0.6, 1.0)
	for i in 14:
		var u := head - i * 0.035
		if u < 0.0:
			break
		var at := from.lerp(to, u) + Vector2(0, -sin(u * PI) * 60.0 + sin(u * 22.0) * 10.0)
		var big := _tail_size(i)
		_block(_front, Rect2(at - Vector2(big, big) * 0.5, Vector2(big, big)),
				Color(color if i > 1 else Color.WHITE, 1.0 - PerfectFx.phase(v, 0.75, 1.0)))
	if v > 0.6:
		var burst := PerfectFx.phase(v, 0.6, 1.0)
		for i in 10:
			var at := to + Vector2.from_angle(i * TAU / 10.0) * (10.0 + burst * 50.0)
			_block(_front, Rect2(at, Vector2(8, 8)), Color(color, 1.0 - burst))


static func _tail_size(i: int) -> float:
	return maxf(DOT, 20.0 - i * 1.5)


func _draw_drunk() -> void:
	var head := _on_him(Vector2(46, 27))
	for i in 4:
		var turn := time * 3.4 + i * TAU / 4.0
		var at := head + Vector2(cos(turn) * 84.0, sin(turn) * 22.0 - 6.0)
		if time > 0.7:
			_stamp(_front, STAR, at, DOT, Color("ffe36b"))
	var mouth := _on_him(Vector2(36, 54))
	for born in [1.15, 1.25, 1.35, 1.7, 1.82, 1.94]:
		var age: float = time - born
		if age < 0.0 or age > 0.9:
			continue
		var at := mouth + Vector2(-40.0 - age * 40.0 + sin(age * 12.0 + born * 30.0) * 10.0,
				-age * 120.0)
		_stamp(_front, BUBBLE, at, DOT if born in [1.15, 1.7] else 3.0,
				Color(0.82, 0.95, 1.0, 1.0 - PerfectFx.phase(age, 0.65, 0.9)))
	var flash := PerfectFx.phase(time, 2.3, 2.85)
	if flash > 0.0 and flash < 1.0:
		var tip := _on_him(Vector2(63, 46))
		_front.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.9, 0.6, 0.22 * (1.0 - flash)))
		for i in 11:
			var color := BOLT_COLORS[i % BOLT_COLORS.size()]
			var angle := i * TAU / 11.0 + sin(i * 7.0) + flash * (3.0 if i % 2 == 0 else -2.0)
			for k in 7:
				var u := flash * 330.0 - k * 16.0
				if u < 0.0:
					break
				var at := tip + Vector2.from_angle(angle + u * 0.006) * u
				var big := _tail_size(k * 2)
				_block(_front, Rect2(at, Vector2(big, big)), Color(color, 1.0 - flash * flash))


func _draw_hyper() -> void:
	var still := time > 1.12 and time < 2.75
	if _figure.facing == "south":
		var dart := Vector2(-2, 0) if time < 1.4 else (Vector2(2, 0) if time < 1.68 else Vector2(
				roundf(sin(time * 41.0)), roundf(cos(time * 53.0))))
		for eye in [Vector2(39, 49), Vector2(53, 49)]:
			var at := _on_him(eye + dart)
			_block(_front, Rect2(at - Vector2(4, 4), Vector2(12, 12)), EDGE)
			_block(_front, Rect2(at - Vector2(4, 4), Vector2(4, 4)), Color.WHITE)
	if still and time > 1.2 and time < 1.68:
		_stamp(_front, ["###", "..#", ".#.", "...", ".#."], _on_him(Vector2(66, 25)), 8.0, Color.WHITE)
	for i in 14:
		var age := time - 1.75 - i * 0.055
		if age < 0.0 or age > 0.8:
			continue
		var v := age / 0.8
		var from := _on_him(Vector2(46, 45))
		var to := Vector2(470.0 + (i * 5 % 14) * 27.0, 668.0)
		var at := from.lerp(to, v * v) + Vector2(sin(i * 2.4) * 190.0, -90.0) * sin(v * PI)
		var digit := i * 2 % 3
		_stamp(_front, DIGITS[digit], at, 7.0, DIGIT_COLORS[digit])


func _draw_blessing() -> void:
	var foot := _on_him(Vector2(67, 75))
	var ring := PerfectFx.phase(time, 1.82, 2.5)
	if ring > 0.0 and ring < 1.0:
		for wave in [1.0, 0.72]:
			var wide: float = PerfectFx.ease_out(ring) * 430.0 * wave
			for i in 72:
				var at := foot + Vector2.from_angle(i * TAU / 72.0) * Vector2(wide, wide * 0.3)
				_block(_front, Rect2(at, Vector2(8, 8)), Color(GOLD, 1.0 - ring))
		_front.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.95, 0.6, 0.2 * (1.0 - ring)))
	for i in 5:
		var v := PerfectFx.phase(time, 2.0 + i * 0.09, 2.75 + i * 0.09)
		if v <= 0.0 or time > 3.4:
			continue
		var to := Vector2(440.0 + i * 100.0, 640.0)
		var at := Vector2(440.0 + i * 100.0 + sin(v * 6.0 + i) * 40.0, lerpf(60.0, to.y, v * v))
		var alpha := 1.0 - PerfectFx.phase(time, 3.1, 3.4)
		var wide := _card_width(v, i)
		_block(_front, Rect2(at - Vector2(wide * 0.5 + 8, 40), Vector2(wide + 16, 80)),
				Color(1.0, 0.85, 0.3, 0.3 * alpha))
		_block(_front, Rect2(at - Vector2(wide * 0.5, 34), Vector2(wide, 68)), Color(EDGE, alpha))
		_block(_front, Rect2(at - Vector2(wide * 0.5 - 4, 30), Vector2(wide - 8, 60)), Color(GOLD, alpha))
		_block(_front, Rect2(at - Vector2(wide * 0.5 - 8, 26), Vector2(wide - 16, 52)),
				Color(Color("fff3c0"), alpha))
		_stamp(_front, STAR, at, DOT if wide > 32.0 else 2.0, Color(GOLD, alpha))


## A falling card turns: its width goes to and fro, flat again when it lands.
static func _card_width(v: float, i: int) -> float:
	return maxf(18.0, 48.0 * absf(cos((1.0 - v) * 5.0 + i * 0.3 * (1.0 - v))))


func _draw_disguise() -> void:
	if time > 0.55 and time < CHANGE:
		_draw_smug()
	if is_disguised():
		_front.draw_texture_rect_region(_lady, Rect2(LADY_AT, LADY_CELL * LADY_ZOOM),
				Rect2(Vector2(_lady_frame() * LADY_CELL.x, 0), LADY_CELL))
	var hand := LADY_AT + Vector2(70, 30) * LADY_ZOOM
	for i in 6:
		var v := PerfectFx.phase(time, 2.75 + i * 0.07, 3.25 + i * 0.07)
		if v <= 0.0 or v >= 1.0:
			continue
		var at := hand.lerp(target, v) + Vector2(0, -sin(v * PI) * (40.0 + i % 3 * 30.0)
				+ sin(v * 14.0 + i) * 10.0)
		_stamp(_front, HEART, at, 6.0 if i == 0 else 4.0, PINK if i % 2 == 0 else Color("ff2f6e"))
	var pop := PerfectFx.phase(time, 3.25, 3.95)
	if pop > 0.0 and pop < 1.0:
		var big := 6.0 + roundf(sin(minf(pop * 2.0, 1.0) * PI * 0.5) * 6.0)
		_stamp(_front, HEART, target, big, Color(PINK, 1.0 - PerfectFx.phase(pop, 0.6, 1.0)))
		for i in 9:
			var at := target + Vector2.from_angle(i * TAU / 9.0) * (30.0 + PerfectFx.ease_out(pop) * 80.0)
			_stamp(_front, HEART, at, 3.0, Color(Color("ff8fc0"), 1.0 - pop))
	for start in [CHANGE - 0.2, BACK - 0.2]:
		_draw_puff(PerfectFx.phase(time, start, start + PUFF_SECONDS))


func _lady_frame() -> int:
	if time >= 2.75:
		return 5
	if time >= 2.5:
		return 4
	if time >= 2.1:
		return 3
	if time >= 1.45:
		return 1 + int((time - 1.45) / 0.16) % 2
	return 0


## Half-shut eyes and a grin on one side, over his own face, and a glint.
func _draw_smug() -> void:
	var corner := Vector2(36, 46) # The top left of his face in the frame.
	_front.draw_set_transform(_on_him(corner), _figure.tilt, Vector2(_figure.zoom, _figure.zoom))
	for eye in [Vector2(36, 46), Vector2(49, 46)]:
		_front.draw_rect(Rect2(eye - corner, Vector2(8, 4)), Color("eef3ea"))
		_front.draw_rect(Rect2(eye - corner + Vector2(0, 4), Vector2(8, 1)), EDGE)
	_front.draw_rect(Rect2(Vector2(43, 54) - corner, Vector2(7, 3)), Color("e4eee8"))
	for at in [Vector2(43, 55), Vector2(44, 56), Vector2(45, 56), Vector2(46, 56), Vector2(47, 56),
			Vector2(48, 55), Vector2(49, 54)]:
		_front.draw_rect(Rect2(at - corner, Vector2.ONE), EDGE)
	_front.draw_set_transform(Vector2.ZERO)
	if time > 0.7 and time < 0.95:
		_stamp(_front, STAR, _on_him(Vector2(62, 40)), DOT * 1.5, Color.WHITE)


## Smoke from head to foot, thickest at the change, with sparkles thrown out of it.
func _draw_puff(v: float) -> void:
	if v <= 0.0 or v >= 1.0:
		return
	var middle := Vector2(640, 262)
	var grow := PerfectFx.ease_out(minf(v / 0.35, 1.0))
	var thin := 1.0 - PerfectFx.phase(v, 0.45, 1.0)
	for i in 34:
		var way := Vector2.from_angle(i * 2.4)
		var reach := sqrt((i + 0.5) / 34.0)
		var at := middle + way * reach * Vector2(72, 122) * (0.4 + 0.6 * grow + 0.5 * v)
		var half := (20.0 + i * 7 % 17) * grow * (0.35 + 0.65 * thin)
		var color := Color.WHITE if i % 3 == 0 else (Color("ffd0e4") if i % 3 == 1 else Color("ff9cc6"))
		_puff_ball(at, half, Color(color, minf(thin * 1.6, 1.0)))
	for i in 14:
		var at := middle + Vector2.from_angle(i * TAU / 14.0 + 0.2) * Vector2(110, 140) * (0.5 + v)
		_stamp(_front, STAR, at, 4.0 if i % 2 == 0 else 3.0,
				Color(Color("fff3a0"), 1.0 - PerfectFx.phase(v, 0.6, 1.0)))


## A round of smoke in whole pixels.
func _puff_ball(at: Vector2, half: float, color: Color) -> void:
	var rows := int(half / DOT)
	for y in range(-rows, rows + 1):
		var wide := roundf(sqrt(maxf(half * half - y * DOT * y * DOT, 0.0)) / DOT) * DOT
		_block(_front, Rect2(at.x - wide, at.y + y * DOT, wide * 2.0, DOT), color)


# --- pixels ---

func _block(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	canvas.draw_rect(Rect2((rect.position / DOT).round() * DOT, rect.size.round()), color)


func _oval(canvas: CanvasItem, at: Vector2, half: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		points.append(at + Vector2.from_angle(i * TAU / 24.0) * half)
	canvas.draw_colored_polygon(points, color)


## A small bitmap centred on `at`, `dot` screen pixels per pixel, with a dark edge.
func _stamp(canvas: CanvasItem, rows: Array, at: Vector2, dot: float, color: Color) -> void:
	var from := (at - Vector2(String(rows[0]).length(), rows.size()) * dot * 0.5).round()
	for edge in [true, false]:
		for y in rows.size():
			var row: String = rows[y]
			for x in row.length():
				if row[x] == ".":
					continue
				var rect := Rect2(from + Vector2(x, y) * dot, Vector2(dot, dot))
				if edge:
					canvas.draw_rect(rect.grow(2.0), Color(EDGE, color.a))
				else:
					canvas.draw_rect(rect, Color.WHITE if row[x] == "+" else color)
