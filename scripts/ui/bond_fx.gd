class_name BondFx
extends Node2D
## What the shared skills of love and a catch look like in a fight, built from the sim events.
## Everything runs on one clock that the battle screen advances, like FusionFx.

const CALL_TIME := 1.8
const HALF := BoardView.CELL_SIZE / 2.0
const LIFT := 46.0
const LIFT_TIME := 0.35
const DROP_TIME := 0.15
const HIDDEN_ALPHA := 0.35
const FLAME := Color(1.0, 0.45, 0.1)
const LEAF := Color(0.55, 0.95, 0.45)
const STEEL := Color(0.62, 0.86, 1.0)
const GOLD_GLOW := Color(1.0, 0.86, 0.4)
const WIND := Color(0.6, 0.85, 1.0)
const VOID := Color(0.66, 0.4, 1.0)
const SPARK := Color(1.0, 0.75, 0.2)

var you_figure: PlayerFigure
var you_bar: YouBar
var _board: BoardView
var _tokens: Dictionary ## unit id -> UnitToken, shared with the battle screen.
var _clock: float = 0.0
## Short effects: {"start", "life", "draw": Callable(t from 0 to 1)}.
var _shots: Array[Dictionary] = []
## Running skills: the data of their "bond" event plus "start".
var _lasting: Array[Dictionary] = []
var _lifted: Dictionary = {} ## unit id -> {"start", "drop": clock or -1.0}
var _faded: Array[String] = [] ## Hidden heroes.
var _last: Dictionary = {} ## caster id -> where its last jump landed.
var _more := BondFxMore.new(self) ## The second batch of skills.


func setup(board: BoardView, tokens: Dictionary) -> BondFx:
	_board = board
	_tokens = tokens
	z_index = 46
	return self


## Plays an event of the sim; returns the line for the fight log, "" for none.
func handle(event: Dictionary) -> String:
	var line := ""
	match event["type"]:
		"bond":
			line = _on_bond(event)
		"bond_hit":
			_on_hit(event)
		"bond_end":
			_on_end(event)
		"bond_catch":
			line = _on_catch(event)
		"attack":
			_more.attack(event)
		"died":
			_on_died(event["unit"])
	queue_redraw()
	return line


func advance(delta: float) -> void:
	_clock += delta
	_shots = _shots.filter(func(s: Dictionary) -> bool: return _clock - s["start"] < s["life"])
	for id: String in _lifted.keys():
		_hold_up(id)
	_more.advance()
	queue_redraw()


## Nothing stays behind after a fight.
func clear() -> void:
	for id: String in _lifted.keys():
		_put_down(id)
	for id in _faded.duplicate():
		_show_again(id)
	_more.clear()
	_shots.clear()
	_lasting.clear()
	_last.clear()
	queue_redraw()


## True while a short effect plays.
func playing() -> bool:
	return not _shots.is_empty()


func busy() -> bool:
	return not (_shots.is_empty() and _lasting.is_empty() and _lifted.is_empty()) or _more.busy()


# ---------------------------------------------------------------- events

func _on_bond(event: Dictionary) -> String:
	var unit: String = event["unit"]
	var effect := event.duplicate()
	effect["start"] = _clock
	if event["seconds"] > 0.0:
		_lasting.append(effect)
	var from := _center(unit)
	var targets: Array = event["targets"]
	var said: String = event["name"]
	var color := UiKit.element_color(event["element"]).lightened(0.45)
	_shoot(CALL_TIME, func(t: float) -> void: _call(from - Vector2(0, 66.0 + 16.0 * t), said, color, t))
	BondHearts.float_up(self, from - Vector2(8, 30), 7, true)
	match event["id"]:
		"emberroot":
			for id: String in targets:
				_throw(from, _center(id), FLAME, 9.0)
		"briarwyn":
			for id: String in targets:
				_arrow(from, _center(id), 0.0)
				_arrow(_you(), _center(id), 0.15)
		"solpetal":
			for id: String in targets:
				_pillar(_center(id))
			_pillar(from)
			_pillar(_you())
		"nullwing":
			_faded.append(unit)
			_fade(unit, HIDDEN_ALPHA)
			_burst(from, VOID)
			_burst(_you(), VOID)
		"raincaller":
			for id: String in targets:
				_lifted[id] = {"start": _clock, "drop": -1.0}
		"wildspark":
			_last[unit] = from
			_burst(from, SPARK)
		_:
			if event["id"] in BondFxMore.IDS:
				_more.cast(effect)
			else:
				_burst(from, color)
	return "[color=#ff8b93]%s and %s: [b]%s[/b]![/color]" % [_name_of(unit), PlayerClassData.you_name(), said]


func _on_hit(event: Dictionary) -> void:
	var unit: String = event["unit"]
	var from := _center(unit)
	var targets: Array = event["targets"]
	if event["id"] in BondFxMore.IDS:
		_more.hit(event)
		return
	match event["id"]:
		"emberroot":
			for id: String in targets:
				_throw(from, _center(id), FLAME, 8.0)
		"briarwyn":
			var last := _center(targets[0]) if not targets.is_empty() else from
			for id: String in targets:
				_arrow(last, _center(id), 0.0)
		"wildspark":
			var was: Vector2 = _last.get(unit, from)
			for id: String in targets:
				_throw(was, _center(id), SPARK, 7.0)
				_burst(_center(id), SPARK)
				_last[unit] = _center(id)
		"raincaller":
			for id: String in _lifted.keys():
				_lifted[id]["drop"] = _clock
			for id: String in targets:
				_burst(_center(id) + Vector2(0, LIFT), WIND)
		"aegis_01":
			var cells: Array = event["cells"]
			if not cells.is_empty():
				var a := _cell(cells[0]) - Vector2(0, 26)
				var b := _cell(cells[-1]) - Vector2(0, 26)
				_glow_line(from, a, STEEL, 0.7, 10.0)
				_glow_line(a, b, STEEL, 0.7, 26.0)
			for id: String in targets:
				_burst(_center(id), STEEL)
		"nullwing":
			for id: String in targets:
				_throw(from, _center(id), VOID, 11.0)
				_burst(_center(id), VOID)
		_:
			for id: String in targets:
				_burst(_center(id), GOLD_GLOW)


func _on_end(event: Dictionary) -> void:
	for effect in _lasting.duplicate():
		if effect["unit"] == event["unit"] and effect["id"] == event["id"]:
			_lasting.erase(effect)
			_more.ended(effect)
	if event["id"] == "raincaller":
		for id: String in _lifted.keys():
			if _lifted[id]["drop"] < 0.0:
				_lifted[id]["drop"] = _clock
	elif event["id"] == "nullwing":
		_show_again(event["unit"])


## Whatever a fallen unit was doing or wearing goes with it.
func _on_died(unit: String) -> void:
	for effect in _lasting.duplicate():
		if effect["unit"] == unit:
			_on_end(effect)
	_more.died(unit)


## The hero (or its ghost) flashes in front of You.
func _on_catch(event: Dictionary) -> String:
	var unit: String = event["unit"]
	var token: UnitToken = _tokens.get(unit)
	var you := _you()
	var fallen := token == null or token.modulate.a < 0.5
	var body: Dictionary = token.body_picture() if token != null else {}
	_shoot(1.4, func(t: float) -> void:
		var alpha := clampf((1.0 - t) * 2.5, 0.0, 1.0)
		var bottom := you + (Vector2(64, 46) if you_figure != null else Vector2(0, -20)) # Beside the figure, towards the enemies.
		if not body.is_empty():
			var size: Vector2 = body["rect"].size
			var tint := Color(0.65, 0.85, 1.0, 0.7 * alpha) if fallen else Color(1.6, 1.4, 1.2, alpha) if t < 0.15 else Color(1, 1, 1, alpha)
			draw_texture_rect(body["texture"], Rect2(bottom - Vector2(size.x / 2.0, size.y), size), false, tint)
		_ring(bottom - Vector2(0, 30), 40.0 + 50.0 * t, Color(BondHearts.SHINE, alpha), 5.0)
		_call(bottom - Vector2(0, 110.0 + 14.0 * t), "Caught!", BondHearts.SHINE, t))
	BondHearts.float_up(self, you - Vector2(8, 60), 3, true)
	return "[color=#ff8b93]%s catches the hit for %s![/color]" % [_name_of(unit), PlayerClassData.you_name()]


# ---------------------------------------------------------------- lifting and fading

func _hold_up(id: String) -> void:
	var token: UnitToken = _tokens.get(id)
	var state: Dictionary = _lifted[id]
	var height := LIFT * minf((_clock - state["start"]) / LIFT_TIME, 1.0)
	if state["drop"] >= 0.0:
		height *= 1.0 - (_clock - state["drop"]) / DROP_TIME
	if token == null or height < 0.0:
		_put_down(id)
		return
	token.position = _board.token_position(token, token.cell) - Vector2(0, height + 4.0 * sin(_clock * 6.0))


func _put_down(id: String) -> void:
	var token: UnitToken = _tokens.get(id)
	if token != null:
		token.position = _board.token_position(token, token.cell)
	_lifted.erase(id)


func _fade(unit: String, alpha: float) -> void:
	var token: UnitToken = _tokens.get(unit)
	if token != null and token.modulate.a > 0.1:
		token.modulate.a = alpha
	if you_bar != null:
		you_bar.modulate.a = alpha
	if you_figure != null:
		you_figure.modulate.a = alpha


func _show_again(unit: String) -> void:
	_faded.erase(unit)
	_fade(unit, 1.0)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	_more.draw_under()
	for id: String in _lifted:
		var at := _center(id) + Vector2(0, 30)
		for i in 3:
			var phase := fmod(_clock * 1.6 + i / 3.0, 1.0)
			_ellipse(at + Vector2(0, 30.0 - 55.0 * phase), Vector2(14.0 + 30.0 * phase, 5.0 + 9.0 * phase),
				Color(WIND, 0.85 * (1.0 - phase)), 3.0)
	for effect in _lasting:
		if effect["id"] in BondFxMore.IDS:
			_more.draw_lasting(effect)
		else:
			_draw_lasting(effect)
	_more.draw_over()
	for shot in _shots:
		(shot["draw"] as Callable).call((_clock - shot["start"]) / shot["life"])


func _draw_lasting(effect: Dictionary) -> void:
	var unit: String = effect["unit"]
	var at := _center(unit)
	var age: float = _clock - effect["start"]
	var beat := 0.75 + 0.25 * sin(age * 6.0)
	match effect["id"]:
		"emberroot":
			for i in 3:
				_orb(at + Vector2.from_angle(age * 3.0 + TAU * i / 3.0) * Vector2(38, 16), 5.0, FLAME)
		"mosswarden":
			_link(at, _you(), LEAF, beat)
			for spot: Vector2 in [at, _you()]:
				_hexagon(spot, 40.0, Color(LEAF, beat), 3.0)
		"pyroclast":
			_link(at, _you(), FLAME, beat)
			_ellipse(at + Vector2(0, 30), Vector2(46, 20), Color(FLAME, beat), 5.0)
			BondHearts.draw_heart(self, at + Vector2(-11, -70 - 4.0 * sin(age * 8.0)), 2, 2)
		"aegis_01":
			_link(_you(), at, STEEL, beat)
			_hexagon(at, 52.0, Color(STEEL, beat), 5.0)
			_hexagon(at, 40.0, Color(STEEL, 0.4 * beat), 2.0)
		"nullwing":
			for i in 5:
				var phase := fmod(age * 0.8 + i / 5.0, 1.0)
				_orb(at + Vector2(-32 + i * 16, 30 - 70 * phase), 3.0 * (1.0 - phase), VOID)


func _link(a: Vector2, b: Vector2, color: Color, beat: float) -> void:
	draw_line(a, b, Color(color, 0.2 * beat), 10.0)
	draw_line(a, b, Color(color, 0.8 * beat), 2.5)


func _call(at: Vector2, text: String, color: Color, t: float) -> void:
	var font := UiKit.title_font()
	var size := roundi(30 * lerpf(1.5, 1.0, clampf(t * 8.0, 0.0, 1.0)))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var spot := Vector2(clampf(at.x - width / 2.0, 8.0, BoardView.SCREEN.x - width - 8.0), maxf(at.y, 80.0))
	var alpha := clampf((1.0 - t) * 3.0, 0.0, 1.0)
	draw_string_outline(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(UiKit.OUTLINE, alpha))
	draw_string(font, spot, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, alpha))


func _shoot(life: float, drawer: Callable) -> void:
	_shots.append({"start": _clock, "life": life, "draw": drawer})


func _throw(from: Vector2, to: Vector2, color: Color, radius: float) -> void:
	_shoot(0.6, func(t: float) -> void:
		var fly := minf(t / 0.7, 1.0)
		var at := from.lerp(to, fly) + Vector2(0, -60.0 * sin(PI * fly))
		if fly < 1.0:
			_orb(at, radius, color)
		else:
			_ring(to, 12.0 + 60.0 * (t - 0.7), Color(color, 1.0 - (t - 0.7) / 0.3), 6.0))


func _arrow(from: Vector2, to: Vector2, delay: float, color: Color = LEAF) -> void:
	var life := 0.5 + delay
	_shoot(life, func(t: float) -> void:
		var fly := clampf((t * life - delay) / 0.35, 0.0, 1.0)
		if t * life < delay:
			return
		var way := (to - from).normalized()
		var tip := from.lerp(to, fly)
		draw_line(tip - way * 46, tip, Color(color, 0.85), 5.0)
		draw_colored_polygon(PackedVector2Array([tip + way * 16, tip + way.orthogonal() * 8,
			tip - way.orthogonal() * 8]), color.lightened(0.75)))


func _glow_line(a: Vector2, b: Vector2, color: Color, life: float, width: float) -> void:
	_shoot(life, func(t: float) -> void:
		var fade := 1.0 - t
		draw_line(a, b, Color(color, 0.35 * fade), width * 2.0)
		draw_line(a, b, Color(color, 0.9 * fade), width * fade)
		draw_line(a, b, Color(1, 1, 1, fade), width * 0.35 * fade))


func _pillar(at: Vector2) -> void:
	_shoot(1.1, func(t: float) -> void:
		var alpha := sin(PI * t)
		draw_rect(Rect2(at.x - 22, at.y - 240, 44, 270), Color(GOLD_GLOW, 0.28 * alpha))
		draw_rect(Rect2(at.x - 8, at.y - 240, 16, 270), Color(1.0, 0.98, 0.85, 0.6 * alpha))
		_ellipse(at + Vector2(0, 30), Vector2(20.0 + 40.0 * t, 8.0 + 16.0 * t), Color(GOLD_GLOW, 1.0 - t), 4.0))


func _burst(at: Vector2, color: Color) -> void:
	_shoot(0.5, func(t: float) -> void:
		_ring(at, 10.0 + 46.0 * t, Color(color, 1.0 - t), 5.0)
		for i in 8:
			_orb(at + Vector2.from_angle(TAU * i / 8.0) * (8.0 + 48.0 * t), 4.0 * (1.0 - t), color))


func _ring(at: Vector2, radius: float, color: Color, width: float) -> void:
	_ellipse(at, Vector2(radius, radius * 0.7), color, width)


func _ellipse(at: Vector2, half: Vector2, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in 33:
		points.append(at + Vector2.from_angle(TAU * i / 32.0) * half)
	draw_polyline(points, color, width)


func _hexagon(at: Vector2, radius: float, color: Color, width: float) -> void:
	var points := PackedVector2Array()
	for i in 7:
		points.append(at + Vector2.from_angle(TAU * i / 6.0 + PI / 6.0) * Vector2(radius * 0.85, radius))
	draw_colored_polygon(points.slice(0, 6), Color(color, color.a * 0.16))
	draw_polyline(points, color, width)


func _orb(at: Vector2, radius: float, color: Color) -> void:
	if radius < 0.5:
		return
	draw_circle(at, radius * 1.8, Color(color, 0.3))
	draw_circle(at, radius, color)
	draw_circle(at, radius * 0.45, color.lightened(0.7))


# ---------------------------------------------------------------- places

func _cell(cell: Vector2i) -> Vector2:
	return to_local(_board.global_position + BoardView.cell_center(cell)) if is_inside_tree() else BoardView.cell_center(cell)


## The middle of a unit's body.
func _center(unit_id: String) -> Vector2:
	if unit_id == "player":
		return _you()
	var token: UnitToken = _tokens.get(unit_id)
	if token == null:
		return Vector2(640, 360)
	return token.position + token.size / 2.0 + (to_local(_board.global_position) if is_inside_tree() else Vector2.ZERO)


func _you() -> Vector2:
	if you_figure != null and is_inside_tree():
		return to_local(you_figure.chest())
	if you_bar == null or not is_inside_tree():
		return Vector2(150, 660)
	return to_local(you_bar.global_position + you_bar.size / 2.0)


func _name_of(unit_id: String) -> String:
	var token: UnitToken = _tokens.get(unit_id)
	return token.display_name if token != null else unit_id
