class_name BondFxMore
extends RefCounted
## The shared skills of the second batch of heroes, a part of BondFx: same clock and the same
## building blocks. Everything it does to a token is given back on end, death and clear().

const IDS: Array[String] = ["bloom_engine", "cryo_frame", "gloomorchid", "gravemind_unit", "hellcoil",
	"lumenleaf", "nightivy", "sporeveil", "stormpiercer", "tidebloom", "titan_relay", "voltstrider"]
const FROST := Color(0.7, 0.94, 1.0)
const ORCHID := Color(0.93, 0.45, 0.85)
const THREAD := Color(0.74, 0.45, 1.0)
const FOXFIRE := Color(0.3, 0.95, 0.85)
const BOLT := Color(1.0, 0.9, 0.3)
const TIDE := Color(0.35, 0.75, 1.0)
const BRASS := Color(0.95, 0.75, 0.35)
const SILHOUETTE := Color(0.2, 0.08, 0.28, 0.85)
const GIANT := 1.6
const GROW_TIME := 0.35
const DIM := 0.3
## Where the cards in your hand are.
const HAND_AT := Vector2(640, 650)

var fx: BondFx
var _marks: Array[Dictionary] = [] ## Ice on frozen enemies: {"unit", "until"}.
var _dancers: Dictionary = {} ## unit id -> {"owner", "side", "start", "until", "middle"}
var _giants: Dictionary = {} ## unit id -> {"start", "stop": clock or -1.0}


func _init(p_fx: BondFx) -> void:
	fx = p_fx


func busy() -> bool:
	return not (_marks.is_empty() and _dancers.is_empty() and _giants.is_empty())


# ---------------------------------------------------------------- events

## `effect` is the "bond" event plus "start"; it is also in fx._lasting while it lasts.
func cast(effect: Dictionary) -> void:
	var unit: String = effect["unit"]
	var from := fx._center(unit)
	# The sim names the heroes; these two skills reach You as well.
	if effect["id"] in ["bloom_engine", "tidebloom"] and not "player" in effect["targets"]:
		effect["targets"] = effect["targets"] + ["player"]
	var targets: Array = effect["targets"]
	match effect["id"]:
		"bloom_engine":
			for id: String in targets:
				fx._burst(fx._center(id), BondFx.LEAF)
		"cryo_frame":
			fx._burst(from, FROST)
		"gloomorchid":
			if not targets.is_empty():
				_dance(effect, unit, targets[0])
		"gravemind_unit":
			for id: String in targets:
				fx._burst(fx._center(id), THREAD)
		"hellcoil":
			effect["heat"] = 0
			fx._burst(from, BondFx.FLAME)
		"lumenleaf":
			var delay := 0.0
			for id: String in targets:
				_notes(from, fx._center(id), delay)
				delay += 0.12
		"nightivy":
			fx._burst(from, THREAD)
		"sporeveil":
			effect["left"] = int(_value("sporeveil", "count"))
			fx._burst(from, FOXFIRE)
		"stormpiercer":
			effect["aim"] = targets[0] if not targets.is_empty() and _is_enemy(targets[0]) else ""
			fx._burst(from, BondFx.STEEL)
		"tidebloom":
			_wave()
			for id: String in targets:
				_rise(fx._center(id), TIDE, 0.5)
		"titan_relay":
			_giants[unit] = {"start": fx._clock, "stop": -1.0}
			fx._burst(from, BondFx.GOLD_GLOW)
		"voltstrider":
			_lightning(from, fx._you(), 0.0)
			_lightning(fx._you(), HAND_AT, 0.18)
			fx._burst(from, BOLT)


func hit(event: Dictionary) -> void:
	var unit: String = event["unit"]
	var from := fx._center(unit)
	var targets: Array = event["targets"]
	match event["id"]:
		"cryo_frame":
			for id: String in targets:
				var token: UnitToken = fx._tokens.get(id)
				var time := _value("cryo_frame", "freeze") * (0.5 if token != null and token.body_scale > 1.0 else 1.0)
				_marks.append({"unit": id, "until": fx._clock + time})
				fx._burst(fx._center(id), FROST)
		"gloomorchid":
			for id: String in targets:
				_release(id)
				_petal_burst(fx._center(id))
		"gravemind_unit":
			for id: String in targets:
				fx._burst(fx._center(id), THREAD)
		"nightivy":
			for id: String in targets:
				fx._arrow(from, fx._center(id), 0.0, THREAD)
		"sporeveil":
			for effect in fx._lasting:
				if effect["unit"] == unit and effect["id"] == "sporeveil":
					for id: String in targets:
						var was := _flame_spot(effect, maxi(effect["left"] - 1, 0))
						fx._throw(was, fx._center(id), FOXFIRE, 8.0)
						effect["left"] = maxi(effect["left"] - 1, 0)
		"stormpiercer":
			for id: String in targets:
				var aimed := _aim_of(unit)
				fx._glow_line(fx._center(aimed) if aimed != "" else from, fx._center(id), BondFx.STEEL, 0.35, 6.0)
				fx._burst(fx._center(id), BondFx.STEEL)
		"titan_relay":
			for id: String in targets:
				fx._burst(fx._center(id), BondFx.GOLD_GLOW)
		_:
			for id: String in targets:
				fx._burst(fx._center(id), BondFx.GOLD_GLOW)


## Basic attacks: the coil heats up and the crosshair follows the target.
func attack(event: Dictionary) -> void:
	for effect in fx._lasting:
		if effect["unit"] != event["unit"]:
			continue
		if effect["id"] == "hellcoil":
			effect["heat"] += 1
		elif effect["id"] == "stormpiercer":
			effect["aim"] = event["target"]


## A lasting effect is over (its "bond_end", or its hero fell).
func ended(effect: Dictionary) -> void:
	match effect["id"]:
		"bloom_engine":
			for id: String in effect["targets"]:
				_rise(fx._center(id), BondFx.LEAF, 0.0)
		"cryo_frame":
			_marks.clear()
		"gloomorchid":
			for id: String in _dancers.keys():
				if _dancers[id]["owner"] == effect["unit"]:
					_release(id)
		"titan_relay":
			if _giants.has(effect["unit"]) and _giants[effect["unit"]]["stop"] < 0.0:
				_giants[effect["unit"]]["stop"] = fx._clock


func died(id: String) -> void:
	_marks = _marks.filter(func(m: Dictionary) -> bool: return m["unit"] != id)
	_release(id)
	if _giants.has(id):
		_shrink(id)


func advance() -> void:
	_marks = _marks.filter(func(m: Dictionary) -> bool: return fx._clock < m["until"])
	for id: String in _dancers.keys():
		_step_dancer(id)
	for id: String in _giants.keys():
		_step_giant(id)


func clear() -> void:
	for id: String in _dancers.keys():
		_release(id)
	for id: String in _giants.keys():
		_shrink(id)
	_marks.clear()


# ---------------------------------------------------------------- tokens

func _dance(effect: Dictionary, unit: String, foe: String) -> void:
	var middle := (_home(unit) + _home(foe)) / 2.0
	var seconds: float = effect["seconds"] # Already half for a boss.
	for entry: Array in [[unit, 0.0], [foe, PI]]:
		var token: UnitToken = fx._tokens.get(entry[0])
		if token == null:
			continue
		token.set_body_tint(SILHOUETTE)
		_dancers[entry[0]] = {"owner": unit, "side": entry[1], "start": fx._clock, "until": fx._clock + seconds, "middle": middle}


## Where the middle of a token is when it stands on its cell, on the board.
func _home(id: String) -> Vector2:
	var token: UnitToken = fx._tokens.get(id)
	return Vector2.ZERO if token == null else fx._board.token_position(token, token.cell) + token.size / 2.0


func _step_dancer(id: String) -> void:
	var state: Dictionary = _dancers[id]
	var token: UnitToken = fx._tokens.get(id)
	if token == null or fx._clock >= state["until"]:
		_release(id)
		return
	var age: float = fx._clock - state["start"]
	var at: Vector2 = state["middle"] + Vector2.from_angle(age * 2.6 + state["side"]) * Vector2(52, 22)
	token.position = token.position.lerp(at - token.size / 2.0, minf(age * 3.0, 1.0))


func _release(id: String) -> void:
	if not _dancers.has(id):
		return
	_dancers.erase(id)
	var token: UnitToken = fx._tokens.get(id)
	if token != null:
		token.set_body_tint(Color.WHITE)
		token.position = fx._board.token_position(token, token.cell)


func _step_giant(id: String) -> void:
	var state: Dictionary = _giants[id]
	var token: UnitToken = fx._tokens.get(id)
	var size := minf((fx._clock - state["start"]) / GROW_TIME, 1.0)
	if state["stop"] >= 0.0:
		size *= 1.0 - (fx._clock - state["stop"]) / GROW_TIME
	if token == null or size < 0.0:
		_shrink(id)
		return
	token.set_grow(lerpf(1.0, GIANT, size))


func _shrink(id: String) -> void:
	_giants.erase(id)
	var token: UnitToken = fx._tokens.get(id)
	if token != null:
		token.set_grow(1.0)


# ---------------------------------------------------------------- drawing

## Under everything else BondFx draws.
func draw_under() -> void:
	for effect in fx._lasting:
		if effect["id"] == "nightivy":
			var fade := clampf((fx._clock - effect["start"]) * 5.0, 0.0, 1.0)
			fx.draw_rect(Rect2(-fx.position, BoardView.SCREEN), Color(0.03, 0.0, 0.1, DIM * fade))


func draw_over() -> void:
	for mark in _marks:
		var at := fx._center(mark["unit"])
		fx._hexagon(at, 40.0, Color(FROST, 0.95), 3.0)
		for i in 3:
			var arm := Vector2.from_angle(PI * i / 3.0 + PI / 2.0) * 13.0
			fx.draw_line(at + Vector2(0, -44) - arm, at + Vector2(0, -44) + arm, Color.WHITE, 2.0)
	for id: String in _dancers:
		var state: Dictionary = _dancers[id]
		var age: float = fx._clock - state["start"]
		for i in 5:
			var angle: float = age * 1.8 + state["side"] + TAU * i / 5.0
			_petal(fx._center(id) + Vector2.from_angle(angle) * Vector2(38, 30), angle * 2.0, ORCHID)


func draw_lasting(effect: Dictionary) -> void:
	var unit: String = effect["unit"]
	var at := fx._center(unit)
	var age: float = fx._clock - effect["start"]
	var beat := 0.75 + 0.25 * sin(age * 6.0)
	match effect["id"]:
		"bloom_engine":
			for id: String in effect["targets"]:
				var spot := fx._center(id)
				for i in 2:
					_gear(spot + Vector2.from_angle(age * 1.7 + PI * i) * Vector2(40, 18), 9.0, age * (3.0 if i == 0 else -3.0))
					var angle := age * 1.7 + PI * i + PI / 2.0
					_petal(spot + Vector2.from_angle(angle) * Vector2(40, 18), angle, BondFx.LEAF)
		"cryo_frame":
			var team := _team_area()
			fx._ellipse(team.get_center(), team.size / 2.0, Color(FROST, 0.35 * beat), 14.0)
			fx._ellipse(team.get_center(), team.size / 2.0, Color(FROST, 0.9 * beat), 3.0)
			fx._ellipse(fx._you() + Vector2(0, 30), Vector2(46, 20), Color(FROST, 0.9 * beat), 3.0)
			for i in 14:
				fx._orb(team.get_center() + Vector2.from_angle(age * 0.6 + TAU * i / 14.0) * team.size / 2.0, 3.0, FROST)
		"gravemind_unit":
			_threads(effect["targets"], age, beat)
		"hellcoil":
			var heat := clampf(0.3 + 0.07 * effect["heat"], 0.3, 1.0)
			var color := BondFx.FLAME.lerp(Color(1.0, 0.95, 0.6), heat - 0.3)
			var points := PackedVector2Array()
			for i in 40:
				var turn := age * 8.0 - i * 0.28
				points.append(at + Vector2(cos(turn) * 34.0, 32.0 - i * 1.7 + sin(turn) * 9.0))
			fx.draw_polyline(points, Color(color, 0.35 * heat), 6.0 + 10.0 * heat)
			fx.draw_polyline(points, Color(color, 0.5 + 0.5 * heat), 2.0 + 2.0 * heat)
			fx._orb(points[0], 3.0 + 5.0 * heat, color)
		"sporeveil":
			for i in int(effect["left"]):
				var spot := _flame_spot(effect, i)
				fx.draw_colored_polygon(PackedVector2Array([spot + Vector2(-6, 0), spot + Vector2(-7, -9),
					spot + Vector2(-2, -5), spot + Vector2(0, -15 - 3.0 * sin(age * 9.0 + i)), spot + Vector2(2, -5),
					spot + Vector2(7, -9), spot + Vector2(6, 0)]), Color(FOXFIRE, 0.85))
				fx._orb(spot, 6.0, FOXFIRE)
		"stormpiercer":
			var aim := _aim_of(unit)
			if aim != "":
				var spot := fx._center(aim)
				var radius := 30.0 + 4.0 * sin(age * 8.0)
				fx.draw_arc(spot, radius, 0.0, TAU, 40, Color(UiKit.OUTLINE, 0.9), 6.0)
				fx.draw_arc(spot, radius, 0.0, TAU, 40, Color(1.0, 0.35, 0.3), 3.0)
				for i in 4:
					var way := Vector2.from_angle(PI / 2.0 * i)
					fx.draw_line(spot + way * (radius - 10.0), spot + way * (radius + 9.0), Color(1.0, 0.35, 0.3), 3.0)
		"titan_relay":
			fx._ellipse(at + Vector2(0, 32), Vector2(52, 22), Color(BondFx.GOLD_GLOW, 0.7 * beat), 3.0)


## The living enemy under the crosshair, "" for none.
func _aim_of(unit: String) -> String:
	for effect in fx._lasting:
		if effect["unit"] == unit and effect["id"] == "stormpiercer":
			var token: UnitToken = fx._tokens.get(effect["aim"])
			return effect["aim"] if token != null and token.modulate.a > 0.5 else ""
	return ""


func _is_enemy(id: String) -> bool:
	var token: UnitToken = fx._tokens.get(id)
	return token != null and token.is_enemy()


## An ellipse around your living heroes.
func _team_area() -> Rect2:
	var area := Rect2()
	for id: String in fx._tokens:
		var token: UnitToken = fx._tokens[id]
		if token.is_enemy() or token.modulate.a < 0.2:
			continue
		var body := Rect2(fx._center(id) - Vector2(20, 10), Vector2(40, 40))
		area = body if not area.has_area() else area.merge(body)
	if not area.has_area():
		return Rect2(fx._you() - Vector2(60, 30), Vector2(120, 60))
	return area.grow_individual(60, 34, 60, 34)


func _flame_spot(effect: Dictionary, index: int) -> Vector2:
	var team := _team_area()
	var angle: float = (fx._clock - effect["start"]) * 1.4 + TAU * index / maxf(_value("sporeveil", "count"), 1.0)
	return team.get_center() + Vector2.from_angle(angle) * team.size / 2.0


func _threads(targets: Array, age: float, beat: float) -> void:
	var ends: Array[Vector2] = []
	for id: String in targets:
		var token: UnitToken = fx._tokens.get(id)
		if token != null and token.modulate.a > 0.5:
			ends.append(fx._center(id))
	if ends.is_empty():
		return
	if ends.size() == 1: # Alone, it is tied to itself.
		fx._ellipse(ends[0], Vector2(36, 24), Color(THREAD, beat), 3.0)
		return
	var side := (ends[1] - ends[0]).orthogonal().normalized()
	for strand in 3:
		var points := PackedVector2Array()
		for i in 25:
			var along := i / 24.0
			points.append(ends[0].lerp(ends[1], along) + side * sin(PI * along) * (strand - 1) * 22.0
				+ side * sin(along * 14.0 - age * 9.0 + strand * 2.0) * 4.0)
		fx.draw_polyline(points, Color(THREAD, 0.25 * beat), 7.0)
		fx.draw_polyline(points, Color(THREAD.lightened(0.25), beat), 2.0)
	for end in ends:
		fx._ellipse(end, Vector2(28, 20), Color(THREAD, beat), 3.0)


func _gear(at: Vector2, radius: float, turn: float) -> void:
	for i in 8:
		var way := Vector2.from_angle(turn + TAU * i / 8.0)
		fx.draw_line(at + way * radius * 0.7, at + way * radius * 1.4, BRASS, 4.0)
	fx.draw_circle(at, radius, BRASS)
	fx.draw_circle(at, radius * 0.4, UiKit.OUTLINE)


## A leaf or a petal.
func _petal(at: Vector2, angle: float, color: Color) -> void:
	var long := Vector2.from_angle(angle) * 9.0
	var wide := long.orthogonal() * 0.5
	fx.draw_colored_polygon(PackedVector2Array([at - long, at + wide, at + long, at - wide]), color)
	fx.draw_line(at - long, at + long, color.lightened(0.5), 1.5)


func _petal_burst(at: Vector2) -> void:
	fx._shoot(0.8, func(t: float) -> void:
		fx._ring(at, 12.0 + 56.0 * t, Color(ORCHID, 1.0 - t), 5.0)
		for i in 10:
			var angle := TAU * i / 10.0 + t * 2.0
			_petal(at + Vector2.from_angle(angle) * (10.0 + 66.0 * t), angle, Color(ORCHID, 1.0 - t)))


## Small lights going up.
func _rise(at: Vector2, color: Color, wait: float) -> void:
	var life := 0.9 + wait
	fx._shoot(life, func(t: float) -> void:
		var time := t * life - wait
		if time < 0.0:
			return
		for i in 6:
			fx._orb(at + Vector2(-25 + i * 10, 30 - 80.0 * time - 8.0 * (i % 2)), 4.0 * (1.0 - time / 0.9), color))


## Golden notes that fly over to a hero.
func _notes(from: Vector2, to: Vector2, delay: float) -> void:
	var life := 1.0 + delay
	fx._shoot(life, func(t: float) -> void:
		var fly := (t * life - delay) / 0.8
		if fly < 0.0:
			return
		if fly >= 1.0:
			fx._ring(to, 20.0 + 100.0 * (fly - 1.0), Color(BondFx.GOLD_GLOW, 1.0 - (fly - 1.0) * 4.0), 4.0)
			return
		for i in 2:
			var part := clampf(fly - i * 0.12, 0.0, 1.0)
			var at := from.lerp(to, part) + Vector2(0, -(70.0 + 20.0 * i) * sin(PI * part))
			fx._orb(at, 5.0, BondFx.GOLD_GLOW)
			fx.draw_line(at + Vector2(4, 0), at + Vector2(4, -18), BondFx.GOLD_GLOW, 3.0)
			fx.draw_line(at + Vector2(4, -18), at + Vector2(12, -12), BondFx.GOLD_GLOW, 3.0))


func _lightning(from: Vector2, to: Vector2, delay: float) -> void:
	var life := 0.7 + delay
	fx._shoot(life, func(t: float) -> void:
		var time := t * life - delay
		if time < 0.0:
			return
		var side := (to - from).orthogonal().normalized()
		var points := PackedVector2Array()
		for i in 13:
			var zig := 0.0 if i == 0 or i == 12 else (14.0 if i % 2 == 0 else -14.0)
			points.append(from.lerp(to, i / 12.0 * minf(time / 0.2, 1.0)) + side * zig)
		var alpha := 1.0 - time / 0.7
		fx.draw_polyline(points, Color(BOLT, 0.35 * alpha), 14.0)
		fx.draw_polyline(points, Color(BOLT, alpha), 5.0)
		fx.draw_polyline(points, Color(1, 1, 1, alpha), 2.0))


## A wave that sweeps from the far side of the board back to yours.
func _wave() -> void:
	fx._shoot(1.3, func(t: float) -> void:
		var last := BattleSim.BOARD_HEIGHT - 1
		for trail in 3:
			var row := clampf(t * 1.25 - trail * 0.09, 0.0, 1.0)
			var points := PackedVector2Array()
			for x in BattleSim.BOARD_WIDTH:
				points.append(fx._cell(Vector2i(x, 0)).lerp(fx._cell(Vector2i(x, last)), row)
					+ Vector2(0, -12.0 * sin(t * 18.0 + x * 1.7) - 6.0))
			var alpha := (1.0 - t * t) * (1.0 - trail * 0.3)
			fx.draw_polyline(points, Color(TIDE, 0.4 * alpha), 18.0 - trail * 4.0)
			fx.draw_polyline(points, Color(0.85, 0.97, 1.0, alpha), 3.0))


func _value(id: String, key: String) -> float:
	return BondData.by_id(StringName(id)).value(key)
