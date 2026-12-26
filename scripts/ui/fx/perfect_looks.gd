extends RefCounted
## The seven looks of PerfectFx. `letters`, `bang`, `trail` and `close` are the approved web page,
## `rain`, `slots` and `carry` came after. Everything is a function of the clock of the effect.
## `fx` is left untyped: PerfectFx loads this script.

const Letters := preload("res://scripts/ui/fx/perfect_letters.gd")

const GOLD_RAMP := ["#fff1a8", "#ffe27a", "#ffd050", "#ffb52e", "#f0901c", "#d86a14"]
const STYLES: Array[Dictionary] = [
	{"ramp": GOLD_RAMP},
	{"ramp": ["#ffffff", "#fff6d8", "#ffe49a", "#ffc04a", "#ff8a2a", "#ec4a24"], "deep": "#7c1420", "line": "#1c0a16"},
	{"ramp": ["#ffffff", "#f4fbff", "#d9efff", "#ffe9b0", "#ffd36b", "#f0a83a"], "deep": "#5b4a86", "line": "#1a1438", "drop": 1},
	{"ramp": ["#ffffff", "#fff8dc", "#ffefb0", "#ffe08a", "#ffd36b"], "deep": "#8a5a20", "gap": 4, "drop": 1},
	{"ramp": ["#ffffff", "#e4f8ff", "#b4e6ff", "#80c8ff", "#54a0f0", "#3a74d0"], "deep": "#27357a", "line": "#0e1030"},
	{"ramp": ["#ffffff", "#fff0b0", "#ffd34a", "#ffa62a", "#f4602a", "#d8342a"], "deep": "#6a1030", "line": "#220818"},
	{"ramp": ["#fff3d0", "#f6dca0", "#e6ba70", "#cc924a", "#a86a36", "#86502e"], "deep": "#45201c", "line": "#1e0c10"},
]
## Per look: seconds, line from and until it leaves, line middle (x 0 = starts left) and top,
## characters in a row, dusk in from, to, out from, to.
const PLAN: Array[Array] = [
	[5.3, 1.55, 3.95, 640, 512, 34, [0.1, 0.5, 4.3, 5.0]],
	[5.1, 1.3, 4.0, 640, 496, 34, [0.05, 0.35, 4.1, 4.8]],
	[5.8, 1.95, 4.35, 640, 456, 34, [0.05, 0.5, 4.7, 5.5]],
	[5.6, 1.65, 4.2, 0, 500, 26, [0.1, 0.5, 4.7, 5.4]],
	[5.4, 1.75, 4.1, 640, 500, 34, [0.1, 0.5, 4.4, 5.1]],
	[5.4, 1.85, 4.2, 640, 500, 34, [0.1, 0.5, 4.5, 5.2]],
	[5.5, 1.75, 4.15, 640, 500, 34, [0.1, 0.5, 4.6, 5.3]],
]
const RAIN_ORDER: Array[int] = [0, 4, 2, 6, 1, 5, 3, 7]
const REEL := "PERFCT!"

static var _words := {} ## look -> Letters.Word, built once.
static var _reel := {} ## character -> Letters.Word of that one letter.


static func build(look: int) -> Letters.Word:
	if not _words.has(look):
		var font: Dictionary = Letters.SERIF if look == 2 else (Letters.VT if look == 3 else Letters.BIG)
		_words[look] = Letters.word(font, STYLES[look])
	if look == 5 and _reel.is_empty():
		for c in REEL:
			_reel[c] = Letters.word(Letters.BIG, STYLES[5], c)
	return _words[look]


static func seconds(look: int) -> float:
	return PLAN[look][0]


static func say(look: int) -> Vector2:
	return Vector2(PLAN[look][1], PLAN[look][2])


static func line_at(look: int) -> Vector2:
	return Vector2(PLAN[look][3], PLAN[look][4])


static func most_in_a_row(look: int) -> int:
	return PLAN[look][5]


static func dim(look: int) -> Array:
	return PLAN[look][6]


static func shake(look: int, t: float) -> Vector2:
	var force := 0.0
	if look == 1 and t > 0.38 and t < 0.7:
		force = (1.0 - PerfectFx.phase(t, 0.38, 0.7)) * 14.0
	elif look == 5 and t > 1.68 and t < 1.95:
		force = (1.0 - PerfectFx.phase(t, 1.68, 1.95)) * 9.0
	elif look == 6 and t > 1.4 and t < 1.7:
		force = (1.0 - PerfectFx.phase(t, 1.4, 1.7)) * 12.0
	return Vector2(roundf(sin(t * 90.0) * force / 4.0), roundf(cos(t * 70.0) * force / 4.0)) * 4.0


static func flash(look: int, t: float) -> float:
	return 0.75 * (1.0 - PerfectFx.phase(t, 0.36, 0.62)) if look == 1 and t > 0.36 else 0.0


## A dot of the line after `gone`: where it is (x, y) and how much of it is left (z).
static func leave(look: int, at: Vector2, luck: float, drift: float, t: float, gone: float, middle: Vector2) -> Vector3:
	var x := at.x
	var y := at.y
	var alpha := 1.0
	if t <= gone - 0.001:
		return Vector3(x, y, 1.0)
	match look:
		0: # Rises in gold dust.
			var m := PerfectFx.phase(t, gone + luck * 0.5, gone + 0.6 + luck * 0.5)
			x += sin(m * 5.0 + drift * 6.0) * 18.0 * m
			y -= m * m * (90.0 + drift * 110.0)
			alpha = 1.0 - m
		1: # Away in blocks.
			var cell := (int(floorf(x / 6.0)) & 3) + (int(floorf(y / 6.0)) & 3) * 4
			if PerfectFx.phase(t, gone, gone + 0.6) * 17.0 > PerfectFx.BAYER[cell] + 0.5:
				alpha = 0.0
		2: # Blown away by the wind.
			var from := gone + (x - 250.0) / 800.0 * 0.55 + luck * 0.2
			var m := PerfectFx.phase(t, from, from + 0.6)
			x += m * m * (260.0 + drift * 260.0)
			y += sin(m * 6.0 + drift * 6.0) * 22.0 * m
			alpha = 1.0 - m
		3:
			var m := PerfectFx.phase(t, gone, gone + 0.7)
			y -= m * 50.0
			alpha = 1.0 - m
		4: # Melts and drips, column by column.
			var column := fposmod(sin(floorf(x / DRIP) * 12.9898) * 43758.5453, 1.0)
			var from := gone + column * 0.45
			var m := PerfectFx.phase(t, from, from + 0.65)
			y += m * m * (60.0 + column * 90.0)
			alpha = 1.0 - PerfectFx.phase(m, 0.45, 1.0)
		5: # Scanlines go dark from the outside in.
			var far := clampf(absf(y - middle.y) / 48.0, 0.0, 1.0)
			var off := gone + 0.55 * (1.0 - far) + float(int(y / 3.0) & 1) * 0.12
			alpha = 1.0 if t < off else 0.0
		6: # Crumbles from the edges to the middle.
			var far := clampf(absf(x - middle.x) / 420.0, 0.0, 1.0)
			var from := gone + 0.6 * (1.0 - far) + luck * 0.15
			var m := PerfectFx.phase(t, from, from + 0.4)
			x += (drift - 0.5) * 24.0 * m
			y += m * m * (50.0 + drift * 60.0)
			alpha = 1.0 - PerfectFx.phase(m, 0.5, 1.0)
	return Vector3(x, y, alpha)


const DRIP := 6.0 ## Width of one column of the melting line.


static func draw(fx) -> void:
	match fx.look:
		0: _letters(fx, fx.time, fx.word)
		1: _bang(fx, fx.time, fx.word)
		2: _trail(fx, fx.time, fx.word)
		3: _close(fx, fx.time, fx.word)
		4: _rain(fx, fx.time, fx.word)
		5: _slots(fx, fx.time, fx.word)
		6: _carry(fx, fx.time, fx.word)


# ---------------------------------------------------------------- shared


static func _left(w: Letters.Word) -> float:
	return 160.0 - w.width / 2.0


## A white band runs over the word from `from` on.
static func _shine_at(t: float, from: float) -> float:
	return (t - from) * 330.0 - 20.0 if t > from else -INF


static func _shining(t: float, from: float, w: Letters.Word) -> bool:
	return t > from and _shine_at(t, from) < w.width + 24.0


static func _shine(w: Letters.Word, i: int, band: float) -> Color:
	var d := w.x[i] + w.y[i] * 0.6 - band
	return Color.WHITE if d > 0.0 and d < 11.0 and w.color[i] != w.outline else w.color[i]


static func _spark(fx, count: int, from: float, t: float, area: Rect2) -> void:
	if t < from:
		return
	for i in count:
		var s := fmod(i * 0.618, 1.0)
		var u := fmod(i * 0.381 + 0.2, 1.0)
		var l := fmod((t - from) * 1.3 + s, 1.0)
		var at := area.position + Vector2(u, s) * area.size
		var a := sin(l * 3.14)
		fx.dot(at.x, at.y, Color.WHITE, a)
		if a > 0.6:
			for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				fx.dot(at.x + side.x, at.y + side.y, Color("ffe27a"), a)


static func _ring(fx, x: float, y: float, r: float, a: float, color: Color) -> void:
	if PerfectFx.stepped(a) <= 0.0:
		return
	var count := ceili(r * 7.0)
	for i in count:
		var angle := float(i) / count * TAU
		var px := x + cos(angle) * r
		var py := y + sin(angle) * r * 0.45
		if px > -2.0 and px < 320.0 and py > -2.0 and py < 180.0:
			fx.dot(px, py, color, a, 2)


# ---------------------------------------------------------------- 1. letter by letter


static func _letters(fx, t: float, w: Letters.Word) -> void:
	var x0 := _left(w)
	var y0 := 92.0
	var f := PerfectFx.ease_out(PerfectFx.phase(t, 0.0, 0.5))
	var e := pow(PerfectFx.phase(t, 4.45, 5.1), 2.0)
	var wx := 160.0 + (1.0 - f) * 190.0 - e * 200.0
	var wy := 52.0 - (1.0 - f) * 50.0 - e * 70.0 + sin(t * 5.0) * 2.0
	var cast := t > 0.5 and t < 1.35
	fx.glow(wx, wy, 36.0, PerfectFx.phase(t, 0.5, 0.7) * (1.0 - PerfectFx.phase(t, 1.5, 2.0)))
	fx.wisp(wx, wy, 0 if cast else (2 if t < 0.5 or t > 4.45 else 0),
		floori((t - 0.5) / 0.85 * 8.0) if cast else floori(t * 10.0), 1, cast)
	var shining := _shining(t, 1.45, w)
	var band := _shine_at(t, 1.45)
	var still := t > 1.45 and not shining and t < 3.95
	var image: Image = fx.paint("still" if still else "")
	if image != null:
		for i in w.count():
			var letter := w.letter[i]
			var s := 0.62 + letter * 0.075
			var v := PerfectFx.phase(t, s, s + 0.26)
			if v <= 0.0:
				continue
			var x := x0 + w.x[i]
			var y := y0 + w.y[i]
			var a := 1.0
			var c: Color
			if v < 1.0:
				var back := 1.0 + 2.7 * pow(v - 1.0, 3.0) + 1.7 * pow(v - 1.0, 2.0)
				var middle := x0 + w.left[letter] + w.wide[letter] / 2.0
				var k := clampf(v * 1.6, 0.0, 1.0)
				x = wx + (middle - wx) * back + (w.x[i] - w.left[letter] - w.wide[letter] / 2.0) * k
				y = wy + 14.0 + (y0 + 11.0 - wy - 14.0) * back + (w.y[i] - 11.0) * k
			c = Color("fffbe6") if v < 0.75 else _shine(w, i, band)
			if t > 3.95:
				var m := PerfectFx.phase(t, 3.95 + w.luck[i] * 0.55, 4.65 + w.luck[i] * 0.55)
				if m > 0.0:
					x += sin(m * 5.0 + w.drift[i] * 6.0) * 5.0 * m
					y -= m * m * (26.0 + w.drift[i] * 34.0)
					a = 1.0 - m
					if m > 0.25:
						c = Color("ffe27a") if w.drift[i] > 0.5 else Color("fffbe6")
			fx.put(x, y, c, a)
	fx.show_layer(image != null)
	if t < 4.0:
		_spark(fx, 12, 1.3, t, Rect2(x0 - 6, y0 - 6, w.width + 12, 36))


# ---------------------------------------------------------------- 2. bang


static func _bang(fx, t: float, w: Letters.Word) -> void:
	var x0 := _left(w)
	var y0 := 88.0
	var v := PerfectFx.phase(t, 0.1, 0.38)
	var k := 3.4 - 2.4 * v * v if v < 1.0 else 1.0 + 0.1 * sin(PerfectFx.phase(t, 0.38, 0.62) * 3.14)
	if t > 0.38:
		var r := PerfectFx.phase(t, 0.38, 1.0)
		_ring(fx, 160.0, 102.0, 30.0 + r * 190.0, 1.0 - r, PerfectFx.GOLD)
		_ring(fx, 160.0, 102.0, 14.0 + r * 140.0, 1.0 - r, Color("fff1c4"))
	var gone := PerfectFx.phase(t, 4.0, 4.6)
	var shining := _shining(t, 1.05, w)
	var band := _shine_at(t, 1.05)
	var still := t > 0.65 and not shining and t < 4.0
	var image: Image = fx.paint("still" if still else "")
	if image != null and t > 0.1:
		var side := ceili(k - 0.001)
		var alpha := 0.35 + v * 0.6 if v < 1.0 else 1.0
		for i in w.count():
			var x := x0 + w.x[i]
			var y := y0 + w.y[i]
			if gone > 0.0 and gone * 17.0 > PerfectFx.BAYER[(roundi(x) & 3) + (int(y) & 3) * 4] + 0.5:
				continue
			fx.put(160.0 + (w.x[i] - w.width / 2.0) * k, 102.0 + (w.y[i] - 14.0) * k,
				Color.WHITE if t < 0.46 else _shine(w, i, band), alpha, side)
	fx.show_layer(image != null)
	var land := PerfectFx.phase(t, 0.55, 0.85)
	var bounce := absf(sin((t - 0.85) * 7.0)) * 8.0 * exp(-(t - 0.85) * 3.0) if t > 0.85 else 0.0
	var e := pow(PerfectFx.phase(t, 4.3, 4.95), 2.0)
	var wy := -50.0 + land * land * 110.0 - bounce - e * 130.0
	var cast := t > 0.95 and t < 1.65
	if t > 0.95:
		fx.glow(160.0, wy, 34.0, (1.0 - PerfectFx.phase(t, 1.5, 2.0)) * PerfectFx.phase(t, 0.95, 1.1))
	if t > 0.55:
		fx.wisp(160.0, wy, 0, floori((t - 0.95) / 0.7 * 8.0) if cast else floori(t * 10.0), 1, cast)
	if t > 0.4:
		for i in 34:
			var angle := i * 2.4
			var s := 30.0 + (i * 37) % 60
			var r := PerfectFx.phase(t, 0.4, 1.2)
			fx.dot(160.0 + cos(angle) * (50.0 + s * 2.0 * PerfectFx.ease_out(r)),
				102.0 + sin(angle) * (12.0 + s * PerfectFx.ease_out(r)) + r * r * 30.0,
				Color("ffd050") if i & 1 else Color("ff8a2a"), 1.0 - r, 2)


# ---------------------------------------------------------------- 3. trail of light


static func _trail(fx, t: float, w: Letters.Word) -> void:
	var x0 := _left(w)
	var y0 := 78.0
	var f := PerfectFx.phase(t, 0.1, 1.15)
	var path := func(u: float) -> Vector2:
		return Vector2(-50.0 + u * 420.0, 92.0 - sin(u * 3.14) * 34.0 + sin(u * 14.0) * 4.0)
	var head: Vector2 = path.call(f)
	for i in 90:
		var u := i / 90.0
		var born := 0.1 + u * 1.05
		var l := PerfectFx.phase(t, born, born + 0.75)
		if l <= 0.0 or l >= 1.0:
			continue
		var at: Vector2 = path.call(u)
		fx.dot(at.x - 14.0 + (i * 7) % 11, at.y + (i * 13) % 30 - 9.0 + l * 16.0,
			Color("ffe27a") if i % 3 else Color.WHITE, 1.0 - l, 1 if i % 4 else 2)
	var band := _shine_at(t, 1.6)
	var image: Image = fx.paint()
	for i in w.count():
		var x := x0 + w.x[i]
		if head.x - 22.0 < x and f < 1.0:
			continue
		var age := t - (0.1 + 1.05 * (x + 72.0) / 420.0)
		var y := y0 + w.y[i] + roundf(sin(t * 5.0 - w.letter[i] * 0.75) * 2.2)
		var c := Color.WHITE if age < 0.16 else _shine(w, i, band)
		var a := 1.0
		if t > 4.35:
			var s := 4.35 + float(w.x[i]) / w.width * 0.55 + w.luck[i] * 0.2
			var m := PerfectFx.phase(t, s, s + 0.6)
			if m > 0.0:
				x += m * m * (70.0 + w.drift[i] * 70.0)
				y += sin(m * 6.0 + w.drift[i] * 6.0) * 6.0 * m - m * 14.0 * w.luck[i]
				a = 1.0 - m
				if m > 0.2:
					c = Color("d9efff") if w.drift[i] > 0.5 else Color("ffe9b0")
		fx.put(x, y, c, a)
	fx.show_layer(image != null)
	if f < 1.0:
		fx.glow(head.x, head.y, 34.0, 0.9)
		fx.wisp(head.x, head.y, 1, floori(t * 14.0))
	else:
		var back := PerfectFx.ease_out(PerfectFx.phase(t, 1.25, 1.8))
		var e := pow(PerfectFx.phase(t, 4.75, 5.45), 2.0)
		var cast := t > 1.9 and t < 2.6
		fx.wisp(160.0 + (1.0 - back) * 210.0 + e * 210.0, 38.0 + sin(t * 5.0) * 2.0 - e * 30.0,
			0 if cast else (2 if t < 1.8 else (1 if e > 0.0 else 0)),
			floori((t - 1.9) / 0.7 * 8.0) if cast else floori(t * 10.0), 1, cast)
	if t < 4.3:
		_spark(fx, 10, 1.2, t, Rect2(x0 - 4, y0 - 4, w.width + 8, 34))


# ---------------------------------------------------------------- 4. he says it


static func _close(fx, t: float, w: Letters.Word) -> void:
	var x0 := 26.0
	var y0 := 88.0
	var f := PerfectFx.ease_out(PerfectFx.phase(t, 0.0, 0.45))
	var e := pow(PerfectFx.phase(t, 4.8, 5.4), 2.0)
	var wx := 250.0 + (1.0 - f) * 150.0 + e * 150.0
	var wy := 92.0 + sin(t * 4.0) * 2.0
	var cast := t > 0.5 and t < 1.5
	fx.glow(wx, wy, 72.0, 0.8 * PerfectFx.phase(t, 0.4, 0.6) * (1.0 - PerfectFx.phase(t, 1.7, 2.4)))
	fx.wisp(wx, wy, 0, floori((t - 0.5) * 8.0) if cast else floori(t * 9.0), 2, cast)
	var m := PerfectFx.phase(t, 4.2, 5.2)
	var image: Image = fx.paint()
	for echo in range(3 if m > 0.0 else 0, -1, -1):
		var u := PerfectFx.phase(t, 4.2, 4.9 + echo * 0.16)
		var a := 1.0
		if m > 0.0:
			a = (0.55 - echo * 0.12) * (1.0 - u) * (1.0 if u > 0.0 else 0.0) if echo > 0 \
				else 1.0 - PerfectFx.phase(t, 4.2, 4.65)
		if PerfectFx.stepped(a) <= 0.0:
			continue
		for i in w.count():
			if echo > 0 and w.color[i] == w.outline:
				continue
			var letter := w.letter[i]
			var s := 0.55 + letter * 0.09
			var v := PerfectFx.phase(t, s, s + 0.16)
			if v <= 0.0:
				continue
			fx.put(x0 + w.x[i] + (1.0 - v) * 14.0,
				y0 + w.y[i] + sin(t * 4.0 - letter * 0.6) * 1.4 - u * (8.0 + echo * 13.0),
				Color.WHITE if v < 1.0 else (Color("fff1c4") if echo > 0 else w.color[i]), a * v)
	fx.show_layer(image != null)
	if t < 4.0:
		_spark(fx, 6, 1.3, t, Rect2(x0, y0 - 4, w.width, 30))


# ---------------------------------------------------------------- 5. rain


static func _lands(letter: int) -> float:
	return 0.55 + RAIN_ORDER.find(letter) * 0.12


static func _rain(fx, t: float, w: Letters.Word) -> void:
	var x0 := _left(w)
	var y0 := 90.0
	# He slips aside under every drop, then settles above the word.
	var wx := 160.0
	var at_time := 0.0
	for n in RAIN_ORDER.size():
		var letter := RAIN_ORDER[n]
		var middle := x0 + w.left[letter] + w.wide[letter] / 2.0
		var aside := middle + (54.0 if middle < 160.0 else -54.0)
		var from := _lands(letter) - 0.38
		wx = lerpf(wx, aside, smoothstep(from, from + 0.1, t))
		at_time = from
	wx = lerpf(wx, 160.0, smoothstep(at_time + 0.4, at_time + 0.75, t))
	var f := PerfectFx.ease_out(PerfectFx.phase(t, 0.0, 0.3))
	var e := pow(PerfectFx.phase(t, 4.5, 5.2), 2.0)
	var wy := 48.0 - (1.0 - f) * 100.0 - e * 110.0 + sin(t * 6.0) * 2.0
	var cast := t > 1.75 and t < 2.45
	fx.glow(wx, wy, 34.0, PerfectFx.phase(t, 1.55, 1.75) * (1.0 - PerfectFx.phase(t, 2.2, 2.7)))
	fx.wisp(wx, wy, 0, floori((t - 1.75) / 0.7 * 8.0) if cast else floori(t * 12.0), 1, cast)
	# Thin rain while the letters fall.
	if t < 1.8:
		for i in 46:
			var y := fmod(t * (210.0 + (i % 5) * 25.0) + i * 53.0, 200.0) - 20.0
			var x := fmod(i * 71.0, 320.0)
			var a := (1.0 - PerfectFx.phase(t, 1.4, 1.8)) * 0.6
			fx.dot(x, y, Color("80c8ff"), a)
			fx.dot(x, y + 1, Color("b4e6ff"), a)
			fx.dot(x, y + 2, Color.WHITE, a)
	var shining := _shining(t, 1.7, w)
	var band := _shine_at(t, 1.7)
	var still := t > 1.8 and not shining and t < 4.1
	var image: Image = fx.paint("still" if still else "")
	if image != null:
		for i in w.count():
			var letter := w.letter[i]
			var land := _lands(letter)
			if t < land - 0.3:
				continue
			var x := x0 + w.x[i]
			var y := y0 + w.y[i]
			var since := t - land
			if since < 0.0:
				y -= (1.0 - pow(PerfectFx.phase(t, land - 0.3, land), 2.0)) * 130.0
			elif since < 0.6:
				y -= absf(sin(since * 11.0)) * 11.0 * exp(-since * 6.0)
				if since < 0.07: # Squashed by its own weight.
					y += (1.0 - float(w.y[i]) / w.height) * 4.0
			var c := _shine(w, i, band)
			var a := 1.0
			var tail := false
			if t > 4.3:
				# Column by column, the lowest first.
				var column := fposmod(sin((w.x[i] / 2) * 12.9898) * 43758.5453, 1.0)
				var from := 4.3 + column * 0.4 + (1.0 - float(w.y[i]) / w.height) * 0.22
				var m := PerfectFx.phase(t, from, from + 0.6)
				if m > 0.0:
					y += m * m * (30.0 + column * 40.0)
					a = 1.0 - PerfectFx.phase(m, 0.4, 1.0)
					tail = true
			fx.put(x, y, c, a)
			if tail:
				fx.put(x, y - 1.0, c, a)
	fx.show_layer(image != null)
	for letter in w.left.size():
		var since := t - _lands(letter)
		if since < 0.0 or since > 0.35:
			continue
		var r := since / 0.35
		var middle := x0 + w.left[letter] + w.wide[letter] / 2.0
		for i in 8:
			var side := -1.0 if i < 4 else 1.0
			fx.dot(middle + side * (7.0 + (i % 4) * 4.0 * r + 8.0 * r), y0 + w.height - sin(r * 3.14) * (4.0 + (i % 4) * 3.0),
				Color("e4f8ff") if i & 1 else Color("80c8ff"), 1.0 - r, 1 + (i & 1))
	if t < 4.2:
		_spark(fx, 10, 1.75, t, Rect2(x0 - 6, y0 - 6, w.width + 12, 36))


# ---------------------------------------------------------------- 6. slot machine


static func _locks(letter: int) -> float:
	return 0.7 + letter * 0.14


static func _slots(fx, t: float, w: Letters.Word) -> void:
	var x0 := _left(w)
	var y0 := 90.0
	var last := _locks(w.left.size() - 1)
	var f := PerfectFx.ease_out(PerfectFx.phase(t, 0.0, 0.5))
	var e := pow(PerfectFx.phase(t, 4.5, 5.2), 2.0)
	var wy := 48.0 - (1.0 - f) * 100.0 - e * 110.0 + sin(t * 5.0) * 2.0
	var cast := t > last and t < last + 0.7
	var blink := t > last and t < last + 0.56 and int((t - last) / 0.08) % 2 == 0
	fx.glow(160.0, wy, 40.0, PerfectFx.phase(t, last, last + 0.05) * (1.0 - PerfectFx.phase(t, last + 0.5, last + 1.0)))
	fx.wisp(160.0, wy, 0, floori((t - last) / 0.7 * 8.0) if cast else floori(t * 9.0), 1, cast,
		Color(2.0, 1.55, 0.45) if blink else Color.WHITE)
	if t > last:
		var r := PerfectFx.phase(t, last, last + 0.6)
		_ring(fx, 160.0, wy, 20.0 + r * 120.0, 1.0 - r, PerfectFx.GOLD)
	# The windows of the reels.
	var shown := PerfectFx.phase(t, 0.15, 0.3) * (1.0 - PerfectFx.phase(t, last + 0.15, last + 0.55))
	if shown > 0.0:
		for letter in w.left.size():
			var at := Vector2(x0 + w.left[letter] - 1.0, y0 - 4.0)
			var box := Vector2(w.wide[letter] + 2.0, w.height + 9.0)
			fx.draw_rect(Rect2(at * 4.0, box * 4.0), Color(0.08, 0.02, 0.08, PerfectFx.stepped(shown * 0.8)))
			fx.draw_rect(Rect2(at * 4.0, box * 4.0), Color(PerfectFx.GOLD, PerfectFx.stepped(shown)), false, 4.0)
	var shining := _shining(t, last + 0.25, w)
	var band := _shine_at(t, last + 0.25)
	var still := t > last + 0.35 and not shining and t < 4.2
	var image: Image = fx.paint("still" if still else "")
	if image != null and t > 0.2:
		var middle := y0 + w.height / 2.0
		for letter in w.left.size():
			if t < _locks(letter):
				_roll(fx, t, w, letter, Vector2(x0 + w.left[letter], y0))
		for i in w.count():
			var letter := w.letter[i]
			var since := t - _locks(letter)
			if since < 0.0:
				continue
			var y := y0 + w.y[i] + roundf(sin(since * 30.0) * 3.0 * exp(-since * 12.0))
			var c := Color.WHITE if since < 0.09 and w.color[i] != w.outline else _shine(w, i, band)
			if t > 4.2:
				var far := clampf(absf(y - middle) / (w.height / 2.0 + 2.0), 0.0, 1.0)
				var off := 4.2 + 0.6 * (1.0 - far) + float(int(y) & 1) * 0.14
				if t >= off:
					continue
				if t > off - 0.07:
					c = Color.WHITE
			fx.put(x0 + w.x[i], y, c)
	fx.show_layer(image != null)
	if t > last and t < 4.2:
		_spark(fx, 14, last, t, Rect2(x0 - 8, y0 - 8, w.width + 16, 40))


## A reel still turning: two letters of the strip, cut off at its window.
static func _roll(fx, t: float, w: Letters.Word, letter: int, at: Vector2) -> void:
	var step := w.height + 8.0
	var run := t * 190.0 + letter * 17.0
	var offset := fmod(run, step)
	for n in 2:
		var glyph: Letters.Word = _reel[REEL[(int(run / step) + letter + 7 - n) % REEL.length()]]
		var drop := offset - n * step
		var shift := (w.wide[letter] - glyph.width) / 2.0
		for i in glyph.count():
			var y := glyph.y[i] + drop
			if y >= -3.0 and y < w.height + 4.0:
				fx.put(at.x + glyph.x[i] + shift, at.y + y, glyph.color[i], 0.6 if y < 2.0 or y > w.height - 2.0 else 1.0)


# ---------------------------------------------------------------- 7. he carries it in


## How far right of its place the word still is: two bored heaves.
static func _haul(t: float) -> float:
	return 260.0 - 140.0 * smoothstep(0.05, 0.55, t) - 120.0 * smoothstep(0.7, 1.2, t)


static func _carry(fx, t: float, w: Letters.Word) -> void:
	var x0 := _left(w)
	var y0 := 90.0
	var dx := _haul(t)
	var drop := pow(PerfectFx.phase(t, 1.28, 1.4), 2.0)
	var lift := 14.0 * (1.0 - drop)
	var rise := smoothstep(1.55, 2.0, t)
	var e := pow(PerfectFx.phase(t, 4.6, 5.4), 2.0)
	var hauling := Vector2(x0 + dx - 22.0, y0 - 40.0 + sin(t * 9.0) * 1.5)
	var at := hauling.lerp(Vector2(160.0, 46.0 + sin(t * 2.5) * 2.0), rise) + Vector2(-e * 220.0, -e * 40.0)
	# The rope, from him to the first letter.
	if t < 1.3:
		var from := at + Vector2(8.0, 12.0)
		var to := Vector2(x0 + dx + 8.0, y0 - lift + 1.0)
		for i in 24:
			var u := i / 23.0
			var p := from.lerp(to, u) + Vector2(0.0, sin(u * 3.14) * 3.0)
			fx.dot(p.x, p.y, Color("1e0c10"), 1.0, 2)
			fx.dot(p.x, p.y, Color("e6ba70"))
	fx.wisp(at.x, at.y, 2 if t < 1.55 or e > 0.0 else 0, floori(t * (8.0 if t < 1.55 else 5.0)))
	var shining := _shining(t, 1.9, w)
	var band := _shine_at(t, 1.9)
	var still := t > 1.6 and not shining and t < 4.15
	var image: Image = fx.paint("still" if still else "")
	if image != null:
		var squash := sin(PerfectFx.phase(t, 1.4, 1.56) * 3.14) * 4.0
		for i in w.count():
			var x := x0 + w.x[i] + dx
			# The far end drags behind, lower.
			var sag := float(w.x[i]) / w.width * 10.0 * (1.0 - drop)
			var y := y0 + w.y[i] - lift + sag + squash * (1.0 - float(w.y[i]) / w.height)
			var c := _shine(w, i, band)
			var a := 1.0
			if t > 4.15:
				var far := absf(w.x[i] - w.width / 2.0) / (w.width / 2.0)
				var from := 4.15 + 0.6 * (1.0 - clampf(far, 0.0, 1.0)) + w.luck[i] * 0.15
				var m := PerfectFx.phase(t, from, from + 0.4)
				if m > 0.0:
					x += (w.drift[i] - 0.5) * 10.0 * m
					y += m * m * (16.0 + w.drift[i] * 22.0)
					a = 1.0 - PerfectFx.phase(m, 0.5, 1.0)
					c = c.darkened(0.3 * m)
			fx.put(x, y, c, a)
	fx.show_layer(image != null)
	# Sparks of the dragged end, then the dust of the thud.
	if t > 0.05 and t < 1.2 and dx < 150.0:
		for i in 10:
			var l := fmod(t * 4.0 + i * 0.1, 1.0)
			fx.dot(x0 + dx + w.width + l * 18.0, y0 + w.height - 4.0 - sin(l * 3.14) * (i % 4) * 2.0,
				Color("ffd050") if i & 1 else Color("c9b49a"), 1.0 - l)
	if t > 1.4:
		var r := PerfectFx.phase(t, 1.4, 2.15)
		if r < 1.0:
			for i in 56:
				var u := fmod(i * 0.618, 1.0)
				var side := signf(u - 0.5)
				fx.dot(160.0 + (u - 0.5) * w.width * 1.05 + side * PerfectFx.ease_out(r) * (8.0 + (i % 7) * 4.0),
					y0 + w.height + 2.0 - PerfectFx.ease_out(r) * ((i * 5) % 11),
					Color("c9b49a") if i % 3 else Color("fff3d0"), 1.0 - r, 3 - i % 3 if r < 0.5 else 1)
	if t > 1.9 and t < 4.15:
		_spark(fx, 8, 1.9, t, Rect2(x0 - 6, y0 - 6, w.width + 12, 36))
