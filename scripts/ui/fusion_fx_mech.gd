class_name FusionFxMech
extends FusionFxSet
## Absolute Zero, Eye of the Storm, Repair Swarm, Titanfall, Overheat, Hostile Takeover and
## Chain Blink.

const IDS: Array[String] = ["cryo_frame", "stormpiercer", "bloom_engine", "titan_relay", "hellcoil",
	"gravemind_unit", "voltstrider"]
const BLINK_GAP := 0.12
const ICE := Color("cdefff")
## The jump takes at least this long on screen (the sim lands after 0.6 s).
const RISE_TIME := 0.3
const DROP_TIME := 0.08
const AIR_TIME := 0.55
## Bosses halve a stun, so their ice goes first; "thaw" only comes at the end.
const BOSS_FREEZE := 1.0
## A titan that never gets its "land" comes back after this long.
const LOST_AFTER := 4.0

## Frozen enemies: id -> {"since", "by"}.
var _frozen: Dictionary = {}
## Taken over enemies: id -> {"since", "by"}.
var _owned: Dictionary = {}
## Titans in the air (their tokens are hidden): id -> {"since", "body", "from", "crater"}, plus
## "back" (when it touches down) once "land" came.
var _airborne: Dictionary = {}


func handles(id: String) -> bool:
	return IDS.has(id)


func cast(fx: FusionFx, effect: Dictionary) -> void:
	var unit: String = effect["unit"]
	var from := fx._center(unit)
	var color := fx._tint(unit, effect["id"])
	var other := fx._tint(unit, effect["id"], 1)
	var targets: Array = effect["targets"]
	match effect["id"]:
		"cryo_frame": # A cold front runs out and the ice closes around them.
			for id: String in targets:
				_frozen[id] = {"since": fx._clock, "by": unit, "seconds": maxf(effect["seconds"], 1.0)}
			fx._shoot(0.8, func(t: float) -> void:
				fx.draw_rect(Rect2(Vector2.ZERO, BoardView.SCREEN), Color(ICE, 0.3 * (1.0 - t)))
				fx._ring(from, 30.0 + 620.0 * t, Color(ICE, 1.0 - t), 10.0)
				fx._ring(from, 10.0 + 560.0 * t, Color(color, 1.0 - t), 5.0))
		"bloom_engine": # The swarm flies out to every hero.
			for hero: String in targets:
				var to := fx._center(hero)
				for i in 3:
					fx._shoot(0.6, func(t: float) -> void:
						var bend := Vector2(0, -60.0 + i * 25.0) * sin(PI * t)
						_drone(fx, from.lerp(to, t) + bend, fx._clock * 20.0 + i, color), i * 0.08)
		"hellcoil":
			fx._shoot(0.6, func(t: float) -> void:
				fx._ring(from, 70.0 * (1.0 - t) + 20.0, Color(color, t), 6.0)
				fx._ring(from, 100.0 * (1.0 - t) + 26.0, Color(other, t), 3.0))


func step(fx: FusionFx, event: Dictionary) -> void:
	var unit: String = event["unit"]
	var id: String = event["id"]
	var color := fx._tint(unit, id)
	var other := fx._tint(unit, id, 1)
	var targets: Array = event["targets"]
	var cells: Array = event["cells"]
	match [id, event["step"]]:
		["cryo_frame", "thaw"]:
			for target: String in targets:
				# A recast freezes anew before the old ice is thawed: that ice stays.
				if _frozen.has(target) and _frozen[target]["since"] < fx._clock and _frozen.erase(target):
					_shatter(fx, fx._center(target), color)
		["stormpiercer", "pull"]:
			if not cells.is_empty():
				var point := fx._cell(cells[0])
				for target: String in targets:
					var at := fx._center(target)
					fx._shoot(0.5, func(t: float) -> void:
						_bolt(fx, at, at.lerp(point + Vector2(0, -20), minf(t * 2.0, 1.0)), Color(other, 1.0 - t), 3.0))
				_storm(fx, point, color, other)
		["voltstrider", "blink"]:
			if cells.size() < 2:
				return
			var a := fx._cell(cells[0]) + Vector2(0, -28)
			var b := fx._cell(cells[1]) + Vector2(0, -28)
			var victim := b if targets.is_empty() else fx._center(targets[0])
			var body := _body_of(fx, unit)
			fx._shoot(0.7, func(t: float) -> void:
				var fade := 1.0 - t
				_bolt(fx, a, a.lerp(b, minf(t * 5.0, 1.0)), Color(color, minf(fade * 2.0, 1.0)), 8.0)
				_picture(fx, body, b + Vector2(-40, 36), Color(color, 0.8 * fade))
				if t > 0.15:
					fx._orb(victim, 14.0 * fade, other)
					for i in 6:
						var way := Vector2.from_angle(TAU * i / 6.0 + 0.4)
						fx.draw_line(victim + way * 8.0, victim + way * (16.0 + 30.0 * t), Color(1, 1, 1, fade), 3.0),
				fx._stagger("blink|" + unit, BLINK_GAP))
		["voltstrider", "home"]:
			var delay := fx._stagger("blink|" + unit, 0.0)
			fx._shoot(0.7, func(t: float) -> void:
				var at := fx._center(unit)
				fx._hexagon(at, 66.0 - 26.0 * minf(t * 3.0, 1.0), Color(color, 1.0 - t), 6.0)
				fx._ring(at + Vector2(0, 24), 20.0 + 50.0 * t, Color(other, 1.0 - t), 4.0), delay)
		["bloom_engine", "overheal"]:
			for target: String in targets:
				fx._shoot(0.7, func(t: float) -> void:
					var at := fx._center(target)
					fx._hexagon(at, 38.0 + 8.0 * sin(PI * t), Color(color, 1.0 - t), 4.0)
					for i in 3:
						var spot := at + Vector2((i - 1) * 20.0, 14.0 - 44.0 * t - (i % 2) * 10.0)
						var size := 7.0 * (1.0 - t)
						fx.draw_line(spot - Vector2(size, 0), spot + Vector2(size, 0), Color(other, 1.0 - t), 3.0)
						fx.draw_line(spot - Vector2(0, size), spot + Vector2(0, size), Color(other, 1.0 - t), 3.0))
		["titan_relay", "launch"]:
			_launch(fx, unit, cells)
		["titan_relay", "land"]:
			_land(fx, unit, cells, targets, color, other)
		["hellcoil", "cooldown"]:
			fx._shoot(1.0, func(t: float) -> void:
				var at := fx._center(unit)
				for i in 7:
					var spot := at + Vector2(sin(i * 2.1) * 30.0, 10.0 - 70.0 * t - (i % 3) * 9.0)
					fx.draw_circle(spot, 7.0 + 14.0 * t, Color(0.9, 0.92, 0.95, 0.5 * (1.0 - t))))
		["hellcoil", "refuel"]:
			fx._shoot(0.7, func(t: float) -> void:
				var at := fx._center(unit)
				fx._ring(at, 60.0 * (1.0 - t) + 10.0, Color(color, 1.0), 5.0)
				for i in 5:
					var spot := at + Vector2((i - 2) * 16.0, 30.0 - 80.0 * t - (i % 2) * 12.0)
					fx._orb(spot, 5.0 * (1.0 - t), other))
		["gravemind_unit", "takeover"]:
			for target: String in targets:
				_take(fx, unit, target)
		["gravemind_unit", "release"]:
			for target: String in targets:
				_give_back(fx, target)
		["gravemind_unit", "stun"]: # A boss only reels.
			for target: String in targets:
				fx._shoot(1.0, func(t: float) -> void:
					var head := fx._center(target) + Vector2(0, -44)
					fx.draw_line(fx._center(unit), head, Color(color, 0.7 * (1.0 - t * 3.0)), 4.0)
					for i in 4:
						var spot := head + Vector2.from_angle(fx._clock * 6.0 + TAU * i / 4.0) * Vector2(30, 11)
						fx._orb(spot, 5.0, Color(color if i % 2 == 0 else other, clampf((1.0 - t) * 3.0, 0.0, 1.0))))


func ended(fx: FusionFx, effect: Dictionary) -> void:
	var unit: String = effect["unit"]
	match effect["id"]:
		"cryo_frame":
			for id: String in _frozen.keys():
				if _frozen[id]["by"] == unit and _frozen[id]["since"] < fx._clock:
					_shatter(fx, fx._center(id), fx._tint(unit, "cryo_frame"))
					_frozen.erase(id)
		"gravemind_unit":
			for id: String in _owned.keys():
				if _owned[id]["by"] == unit:
					_give_back(fx, id)


func advance(fx: FusionFx) -> void:
	for id: String in _frozen.keys():
		var token: UnitToken = fx._tokens.get(id)
		if token != null and token.has_meta(&"boss") and fx._clock - _frozen[id]["since"] >= BOSS_FREEZE:
			_shatter(fx, fx._center(id), fx._tint(_frozen[id]["by"], "cryo_frame"))
			_frozen.erase(id)
		elif fx._clock - _frozen[id]["since"] > _frozen[id]["seconds"] + 0.5: # Should a "thaw" get lost.
			_frozen.erase(id)
	for id: String in _airborne.keys():
		var flight: Dictionary = _airborne[id]
		if fx._clock >= flight.get("back", flight["since"] + LOST_AFTER):
			_show_again(fx, id)


## Ice and ownership stay as long as they last, whether or not the cast said how long.
func draw(fx: FusionFx) -> void:
	for id: String in _frozen:
		if fx._alive(id):
			_ice_block(fx, id, fx._clock - _frozen[id]["since"])
	for id: String in _owned:
		if fx._alive(id):
			_puppet(fx, _owned[id]["by"], id, fx._clock - _owned[id]["since"])
	for id: String in _airborne:
		_flight(fx, id)


func draw_lasting(fx: FusionFx, effect: Dictionary, age: float) -> void:
	var unit: String = effect["unit"]
	var color := fx._tint(unit, effect["id"])
	var other := fx._tint(unit, effect["id"], 1)
	match effect["id"]:
		"bloom_engine":
			var n := 0
			for id: String in effect["targets"]:
				if fx._alive(id):
					var at := fx._center(id)
					for i in 3:
						var turn := age * 3.2 + TAU * i / 3.0 + n
						_drone(fx, at + Vector2(cos(turn) * 40.0, sin(turn) * 17.0 - 10.0 + sin(age * 7.0 + i) * 4.0),
							fx._clock * 24.0 + i, color if i != 1 else other)
				n += 1
		"hellcoil":
			var token: UnitToken = fx._tokens.get(unit)
			if fx._alive(unit):
				var foot := fx._cell(token.cell)
				_picture(fx, _body_of(fx, unit), _foot(fx, unit),
					Color(color, 0.3 + 0.2 * sin(age * 14.0)))
				fx._ellipse(foot, Vector2(46, 23) * BoardView.CAMERA, Color(color, 0.9), 4.0)
				for i in 8: # Heat rushing off it.
					var rise := fposmod(age * 2.4 + i * 0.137, 1.0)
					var at := foot + Vector2(sin(i * 2.7) * 40.0, 6.0 - 80.0 * rise)
					fx.draw_line(at, at + Vector2(0, -16.0 * (1.0 - rise)), Color(other if i % 2 == 0 else color, 1.0 - rise), 3.0)
				fx._flame(foot, 0.7, 1, 0.9)


func draw_floor(fx: FusionFx, on: Node2D) -> void:
	for id: String in _owned:
		if not fx._alive(id):
			continue
		var at := BoardView.cell_center((fx._tokens[id] as UnitToken).cell)
		var color := fx._tint(_owned[id]["by"], "gravemind_unit")
		var diamond := _diamond(at)
		on.draw_colored_polygon(diamond, Color(color, 0.5))
		diamond.append(diamond[0])
		on.draw_polyline(diamond, Color("7fd69c"), 5.0)
	for id: String in _airborne:
		var flight: Dictionary = _airborne[id]
		var crater: Vector2i = flight["crater"]
		if crater.x < 0:
			continue
		var grown := clampf((fx._clock - flight["since"]) * 2.0, 0.0, 1.0)
		var color := fx._tint(id, "titan_relay")
		on.draw_set_transform(BoardView.cell_center(crater), 0.0, Vector2(1.0, 0.5))
		on.draw_circle(Vector2.ZERO, 58.0 * grown, Color(0, 0, 0, 0.45))
		on.draw_arc(Vector2.ZERO, 110.0 - 40.0 * fposmod(fx._clock * 2.0, 1.0), 0.0, TAU, 40, color, 5.0)
		on.draw_set_transform(Vector2.ZERO)


func busy() -> bool:
	return not (_frozen.is_empty() and _owned.is_empty() and _airborne.is_empty())


func clear(fx: FusionFx) -> void:
	for id: String in _owned.keys():
		_give_back(fx, id)
	for id: String in _airborne.keys():
		_show_again(fx, id)
	_frozen.clear()


# ---------------------------------------------------------------- takeover

func _take(fx: FusionFx, by: String, target: String) -> void:
	_owned[target] = {"since": fx._clock, "by": by}
	var token: UnitToken = fx._tokens.get(target)
	if token != null:
		token.set_owned(true)
		token.pop_note("Yours!", Color("7fd69c"))
	var color := fx._tint(by, "gravemind_unit")
	fx._shoot(0.6, func(t: float) -> void:
		var from := fx._center(by)
		var to := fx._center(target)
		fx.draw_line(from, from.lerp(to, minf(t * 2.0, 1.0)), Color(color, 1.0 - t), 8.0)
		fx._ring(to, 70.0 * (1.0 - t) + 20.0, Color(color, 1.0), 5.0))


func _give_back(fx: FusionFx, target: String) -> void:
	if not _owned.has(target):
		return
	var color := fx._tint(_owned[target]["by"], "gravemind_unit")
	_owned.erase(target)
	var token: UnitToken = fx._tokens.get(target)
	if token != null:
		token.set_owned(false)
	if fx._alive(target):
		_shatter(fx, fx._center(target), color)


## Strings from above like a puppet, a glow over the body and a marker in your green.
func _puppet(fx: FusionFx, by: String, target: String, age: float) -> void:
	var token: UnitToken = fx._tokens[target]
	var color := fx._tint(by, "gravemind_unit")
	var at := fx._center(target)
	_picture(fx, _body_of(fx, target), _foot(fx, target), Color(color, 0.35 + 0.15 * sin(age * 5.0)))
	var hand := at + Vector2(sin(age * 2.0) * 6.0, -96)
	for x: float in [-22.0, 0.0, 22.0]:
		fx.draw_line(hand + Vector2(x * 0.7, 0), at + Vector2(x, -6), Color(color, 0.95), 3.0)
	fx.draw_line(hand - Vector2(22, 0), hand + Vector2(22, 0), color, 5.0)
	var mark := hand + Vector2(0, -12 + sin(age * 4.0) * 2.0)
	var shape := PackedVector2Array([mark + Vector2(-12, -8), mark + Vector2(12, -8), mark + Vector2(0, 9)])
	fx.draw_colored_polygon(shape, Color("7fd69c"))
	shape.append(shape[0])
	fx.draw_polyline(shape, UiKit.OUTLINE, 2.0)


# ---------------------------------------------------------------- titanfall

## The token is hidden and a copy of its body flies; "land" gives the token back.
func _launch(fx: FusionFx, unit: String, cells: Array) -> void:
	var token: UnitToken = fx._tokens.get(unit)
	if token == null:
		return
	var body := _body_of(fx, unit).merged({"fill": fx._tint(unit, "titan_relay").darkened(0.45)})
	_airborne[unit] = {"since": fx._clock, "body": body, "from": _foot(fx, unit),
		"crater": cells[0] if not cells.is_empty() else Vector2i(-1, -1)}
	token.visible = false
	var color := fx._tint(unit, "titan_relay")
	var ground := fx._cell(token.cell)
	fx._shoot(0.5, func(t: float) -> void:
		fx._ring(ground, 20.0 + 70.0 * t, Color(color, 1.0 - t), 6.0)
		for i in 8:
			var way := Vector2.from_angle(TAU * i / 8.0) * Vector2(1.0, 0.5)
			fx._orb(ground + way * (20.0 + 45.0 * t), 6.0 * (1.0 - t), Color(0.75, 0.68, 0.55)))


## Where the flying titan is: up fast, high over the crater, then down once it lands.
func _flight(fx: FusionFx, unit: String) -> void:
	var flight: Dictionary = _airborne[unit]
	var age: float = fx._clock - flight["since"]
	var up := 1.0 - pow(1.0 - clampf(age / RISE_TIME, 0.0, 1.0), 2.0)
	var from: Vector2 = flight["from"]
	var over: Vector2 = from if flight["crater"].x < 0 else fx._cell(flight["crater"])
	var drift := clampf(age / (AIR_TIME - DROP_TIME), 0.0, 1.0)
	var high := maxf(over.y - 260.0, 150.0)
	var at := Vector2(lerpf(from.x, over.x, drift), lerpf(from.y, high, up))
	if flight.has("back"):
		var fall: float = clampf((fx._clock - flight["back"]) / DROP_TIME + 1.0, 0.0, 1.0)
		var ground := fx._cell((fx._tokens[unit] as UnitToken).cell)
		at = at.lerp(ground, fall * fall)
	_picture(fx, flight["body"], at, Color.WHITE)
	var color := fx._tint(unit, "titan_relay")
	for x: float in [-14.0, 14.0]:
		fx.draw_line(at + Vector2(x, 4), at + Vector2(x, 28.0 + 8.0 * sin(fx._clock * 30.0)), Color(color, 0.9), 6.0)


func _land(fx: FusionFx, unit: String, cells: Array, targets: Array, color: Color, other: Color) -> void:
	var token: UnitToken = fx._tokens.get(unit)
	if cells.is_empty() and token == null:
		return
	var crater := fx._cell(cells[0]) if not cells.is_empty() else fx._cell(token.cell)
	var delay := 0.0
	if _airborne.has(unit):
		var flight: Dictionary = _airborne[unit]
		flight["back"] = maxf(flight["since"] + AIR_TIME, fx._clock + DROP_TIME)
		delay = flight["back"] - fx._clock
	fx._shoot(0.9, func(t: float) -> void:
		var fade := 1.0 - t
		fx._ring(crater, 30.0 + 150.0 * t, Color(color, fade), 10.0 * fade + 2.0)
		fx._ring(crater, 16.0 + 100.0 * t, Color(other, fade), 5.0)
		for i in 10:
			var way := Vector2.from_angle(TAU * i / 10.0 + 0.2) * Vector2(1.0, 0.5)
			fx.draw_line(crater + way * 24.0, crater + way * (60.0 + 25.0 * (i % 3)), Color(UiKit.OUTLINE, fade), 4.0)
			var chunk := crater + way * (30.0 + 100.0 * t) + Vector2(0, -60.0 * sin(PI * t))
			fx._orb(chunk, 6.0 * fade, Color(0.75, 0.68, 0.55))
		for target: String in targets:
			var at := fx._center(target)
			var way := (at - crater).normalized()
			fx.draw_line(at - way * 30.0, at - way * 4.0, Color(1, 1, 1, fade), 4.0), delay)


func _show_again(fx: FusionFx, unit: String) -> void:
	if not _airborne.erase(unit):
		return
	var token: UnitToken = fx._tokens.get(unit)
	if token != null:
		token.visible = true


# ---------------------------------------------------------------- shapes

func _body_of(fx: FusionFx, unit: String) -> Dictionary:
	var token: UnitToken = fx._tokens.get(unit)
	if token == null:
		return {}
	var body := token.body_picture()
	if body.is_empty(): # No art: the standee with its initials.
		body = {"rect": Rect2(Vector2.ZERO, token.size), "initials": token.display_name.left(2)}
	return body.merged({"foot": token.foot()})


## Where a unit's feet are drawn now.
func _foot(fx: FusionFx, unit: String) -> Vector2:
	return fx._center(unit) + Vector2(0, (fx._tokens[unit] as UnitToken).size.y / 2.0)


## A copy of a body with its feet at `foot`.
func _picture(fx: FusionFx, body: Dictionary, foot: Vector2, tint: Color) -> void:
	if body.is_empty():
		return
	var rect: Rect2 = body["rect"]
	rect.position += foot - body["foot"] # body_picture() is in token coordinates.
	if body.has("texture"):
		fx.draw_texture_rect(body["texture"], rect, false, tint)
		return
	var fill: Color = body.get("fill", tint)
	fx.draw_rect(rect, Color(fill, tint.a))
	fx.draw_rect(rect, Color(UiKit.TRIM, tint.a), false, 3.0)
	fx.draw_string(UiKit.heading_font(), rect.position + Vector2(0, rect.size.y / 2.0 + 8.0), body["initials"],
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 22, Color(UiKit.INK, tint.a))


func _ice_block(fx: FusionFx, id: String, age: float) -> void:
	var token: UnitToken = fx._tokens[id]
	var color := fx._tint(_frozen[id]["by"], "cryo_frame")
	var foot := _foot(fx, id)
	var grow := clampf(age * 6.0, 0.0, 1.0)
	_picture(fx, _body_of(fx, id), foot, Color(0.5, 0.8, 1.0, 0.75 * grow))
	var half := maxf(token.size.x / 2.0, 30.0) + 5.0
	var tall := (token.size.y + 14.0) * grow
	var block := PackedVector2Array([foot + Vector2(-half, -4), foot + Vector2(-half * 0.8, -tall * 0.85),
		foot + Vector2(-half * 0.2, -tall), foot + Vector2(half * 0.7, -tall * 0.9), foot + Vector2(half, -tall * 0.3),
		foot + Vector2(half * 0.6, 8), foot + Vector2(-half * 0.5, 9)])
	fx.draw_colored_polygon(block, Color(ICE, 0.34))
	block.append(block[0])
	fx.draw_polyline(block, Color(ICE.lerp(color, 0.3), 0.95), 3.0)
	fx.draw_line(foot + Vector2(-half * 0.6, -tall * 0.75), foot + Vector2(-half * 0.6, -tall * 0.25), Color(1, 1, 1, 0.8), 4.0)
	fx.draw_line(foot + Vector2(-half * 0.2, -tall), foot + Vector2(half * 0.1, -tall * 0.55), Color(1, 1, 1, 0.5), 2.0)
	for x: float in [-half, half * 0.9]: # Crystals at the feet.
		fx.draw_colored_polygon(PackedVector2Array([foot + Vector2(x - 8, 6), foot + Vector2(x, -18 * grow),
			foot + Vector2(x + 8, 6)]), Color(ICE, 0.95))


func _shatter(fx: FusionFx, at: Vector2, color: Color) -> void:
	fx._shoot(0.5, func(t: float) -> void:
		for i in 9:
			var way := Vector2.from_angle(TAU * i / 9.0 + 0.3)
			var spot := at + way * (16.0 + 44.0 * t) + Vector2(0, 40.0 * t * t)
			var size := 8.0 * (1.0 - t)
			if size > 1.0:
				fx.draw_colored_polygon(PackedVector2Array([spot + way * size, spot + way.orthogonal() * size * 0.5,
					spot - way * size, spot - way.orthogonal() * size * 0.5]), ICE if i % 2 == 0 else color))


## A whirlpool turning around one point of the floor.
func _storm(fx: FusionFx, point: Vector2, color: Color, other: Color) -> void:
	fx._shoot(1.3, func(t: float) -> void:
		var fade := clampf(sin(PI * t) * 1.6, 0.0, 1.0)
		for arm in 4:
			var points := PackedVector2Array()
			for i in 18:
				var out := i / 17.0
				var angle := TAU * arm / 4.0 + out * 4.2 + t * 11.0
				points.append(point + Vector2.from_angle(angle) * Vector2(150, 75) * out * (1.25 - 0.5 * t))
			fx.draw_polyline(points, Color(color if arm % 2 == 0 else other, fade), 6.0)
		for i in 12:
			var out := 1.0 - fposmod(t * 2.0 + i * 0.083, 1.0)
			var at := point + Vector2.from_angle(i * 2.4 + t * 13.0) * Vector2(150, 75) * out + Vector2(0, -30.0 * (1.0 - out))
			fx._orb(at, 4.0 * fade, Color(1, 1, 1, fade))
		fx._orb(point + Vector2(0, -12), 12.0 * fade, color))


func _bolt(fx: FusionFx, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	if a.distance_to(b) < 2.0 or color.a <= 0.01:
		return
	var side := (b - a).normalized().orthogonal()
	var points := PackedVector2Array([a])
	var parts := maxi(int(a.distance_to(b) / 28.0), 2)
	for i in range(1, parts):
		points.append(a.lerp(b, float(i) / parts) + side * sin(i * 12.9 + floorf(fx._clock * 20.0) * 4.1) * 11.0)
	points.append(b)
	fx.draw_polyline(points, Color(color, color.a * 0.45), width * 2.4)
	fx.draw_polyline(points, color, width)
	fx.draw_polyline(points, Color(1, 1, 1, color.a), width * 0.35)


func _drone(fx: FusionFx, at: Vector2, wing: float, color: Color) -> void:
	var flap := 3.0 + 3.0 * absf(sin(wing))
	for side: float in [-1.0, 1.0]:
		fx.draw_line(at, at + Vector2(side * 9.0, -flap), Color(1, 1, 1, 0.75), 3.0)
	fx.draw_circle(at, 8.0, UiKit.OUTLINE)
	fx.draw_circle(at, 6.0, color)
	fx.draw_circle(at, 2.5, Color.WHITE)


func _diamond(at: Vector2) -> PackedVector2Array:
	var half := BoardView.CELL_SIZE / 2.0
	return PackedVector2Array([at + Vector2(0, -half.y), at + Vector2(half.x, 0), at + Vector2(0, half.y),
		at + Vector2(-half.x, 0)])
