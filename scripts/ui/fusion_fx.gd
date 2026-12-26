class_name FusionFx
extends Node2D
## What the fusion skills and rule perks look like in a fight: the name called out over the
## hero, an effect per skill id (lasting ones stay until "fusion_end"), zones on the cells until
## "zone_end" and a short word for a perk. Everything is drawn from one clock that the battle
## screen advances, so it follows the fight speed and stands still when the fight does.
## The first skills are drawn here, the other batches in a FusionFxSet each.

const CALL_TIME := 1.8
const WORD_TIME := 1.3
## The same perk of a unit is named at most once in this time (some fire on every attack).
const WORD_PAUSE := 2.0
const HALF := BoardView.CELL_SIZE / 2.0
const GOLD_GLOW := Color(1.0, 0.86, 0.4)
const STEEL_GLOW := Color(0.62, 0.86, 1.0)
const THORN := Color("7a9a3a")
const FLAME := Color(1.0, 0.45, 0.1)
const RAIN := Color(0.5, 0.75, 1.0)
const VOID := Color(0.66, 0.4, 1.0)

var _board: BoardView
var _tokens: Dictionary ## unit id -> UnitToken, shared with the battle screen.
var _floor: Node2D
var _clock: float = 0.0
## Short effects: {"start", "life", "draw": Callable(t from 0 to 1)}.
var _shots: Array[Dictionary] = []
## Running fusion skills: the data of their "fusion" event plus "start".
var _lasting: Array[Dictionary] = []
var _zones: Dictionary = {} ## zone id -> {"kind", "cells", "start", "spell"}
## Spells that stay are not drawn while you plan, so cards can be aimed calmly.
var _spells_hidden: bool = false
var _calls: Array[Dictionary] = [] ## {"unit", "text", "color", "start", "life", "size", "slot"}
var _said: Dictionary = {} ## "unit|rule" -> clock
var _sets: Array[FusionFxSet] = [FusionFxNature.new(), FusionFxMech.new()]
var _elements: Dictionary = {} ## "unit|id" -> [element, part element] of its last cast.
var _queue: Dictionary = {} ## key -> clock at which the next staggered shot may start


func setup(board: BoardView, tokens: Dictionary) -> FusionFx:
	_board = board
	_tokens = tokens
	z_index = 45
	return self


## Plays an event of the sim; returns the line for the fight log, "" for none.
func handle(event: Dictionary) -> String:
	match event["type"]:
		"fusion":
			return _on_fusion(event)
		"fusion_end":
			for effect in _lasting:
				if effect["unit"] == event["unit"] and effect["id"] == event["id"]:
					_lasting.erase(effect) # The oldest: a new cast ends the previous one.
					var made := _set_of(event["id"])
					if made != null:
						made.ended(self, effect)
					break
		"fusion_step":
			var made := _set_of(event["id"])
			if made != null:
				made.step(self, event)
		"zone":
			_zones[event["id"]] = {"kind": event["kind"], "cells": event["cells"], "start": _clock,
				"spell": String(event["id"]).begins_with("spell_zone_")}
		"zone_end":
			_zones.erase(event["id"])
		"perk":
			_on_perk(event["unit"], StringName(event["rule"]))
		"attack":
			_on_attack(event)
	_redraw()
	return ""


func hide_spell_zones(hidden: bool) -> void:
	if hidden == _spells_hidden:
		return
	_spells_hidden = hidden
	_redraw()


## The zones on screen now.
func shown_zones() -> Array:
	return _zones.values().filter(func(z: Dictionary) -> bool: return not (_spells_hidden and z["spell"]))


## Moves the effects on by `delta` seconds of fight.
func advance(delta: float) -> void:
	_clock += delta
	_shots = _shots.filter(func(s: Dictionary) -> bool: return _clock - s["start"] < s["life"])
	_calls = _calls.filter(func(c: Dictionary) -> bool: return _clock - c["start"] < c["life"])
	for made in _sets:
		made.advance(self)
	_redraw()


## Nothing stays behind after a fight.
func clear() -> void:
	for made in _sets: # First: giving tokens back may start a shot.
		made.clear(self)
	_shots.clear()
	_lasting.clear()
	_zones.clear()
	_calls.clear()
	_said.clear()
	_elements.clear()
	_queue.clear()
	_redraw()


## True while a short effect or call-out plays (lasting ones and zones do not count).
func playing() -> bool:
	return not (_shots.is_empty() and _calls.is_empty())


## True while anything of this is still on screen.
func busy() -> bool:
	return not (_shots.is_empty() and _lasting.is_empty() and _zones.is_empty() and _calls.is_empty()) \
			or _sets.any(func(s: FusionFxSet) -> bool: return s.busy())


func _set_of(id: String) -> FusionFxSet:
	for made in _sets:
		if made.handles(id):
			return made
	return null


func _redraw() -> void:
	queue_redraw()
	if _floor == null and _board != null and busy():
		_floor = Node2D.new()
		_floor.name = "FusionZones"
		_floor.draw.connect(_draw_floor)
		_board.add_floor(_floor)
	if _floor != null:
		_floor.queue_redraw()


# ---------------------------------------------------------------- events

func _on_fusion(event: Dictionary) -> String:
	var effect := event.duplicate()
	effect["start"] = _clock
	_elements["%s|%s" % [event["unit"], event["id"]]] = [event["element"], event["part_element"]]
	var color := UiKit.element_color(event["element"]).lightened(0.45)
	_calls.append({"unit": event["unit"], "text": event["name"], "color": color, "start": _clock,
		"life": CALL_TIME, "size": 32, "slot": 0})
	if event["seconds"] > 0.0:
		_lasting.append(effect)
	var from := _center(event["unit"])
	var cells: Array = event["cells"]
	_shoot(0.6, func(t: float) -> void:
		# The burst of a fusion: two rings in the elements of both halves.
		_ring(from, 14.0 + 60.0 * t, Color(UiKit.element_color(event["element"]).lightened(0.3), 1.0 - t), 5.0)
		_ring(from, 6.0 + 44.0 * t, Color(UiKit.element_color(event["part_element"]).lightened(0.3), 1.0 - t), 4.0))
	match event["id"]:
		"briarwyn":
			if not cells.is_empty():
				var a := _cell(cells[0]) + Vector2(-HALF.x, -HALF.y - 14)
				var b := _cell(cells[-1]) + Vector2(HALF.x, HALF.y - 14)
				_shoot(0.45, func(t: float) -> void:
					var tip := a.lerp(b, t)
					var way := (b - a).normalized()
					draw_line(a.lerp(b, maxf(t - 0.45, 0.0)), tip, Color(0.8, 1.0, 0.5, 0.7), 7.0)
					draw_colored_polygon(PackedVector2Array([tip + way * 22, tip + way.orthogonal() * 10,
						tip - way.orthogonal() * 10]), Color(0.95, 1.0, 0.8)))
		"emberroot":
			if not cells.is_empty():
				var to := _cell(cells[0]) - Vector2(0, 30)
				_shoot(0.9, func(t: float) -> void:
					var fly := minf(t / 0.6, 1.0)
					var at := from.lerp(to, fly) + Vector2(0, -70.0 * sin(PI * fly))
					if fly < 1.0:
						_orb(at, 9.0, FLAME)
					else:
						var burst := (t - 0.6) / 0.4
						for i in 8:
							var out := Vector2.from_angle(TAU * i / 8.0) * (12.0 + 40.0 * burst)
							_orb(to + out * Vector2(1, 0.6), 6.0 * (1.0 - burst), THORN.lightened(0.4) if i % 2 == 0 else FLAME))
		"solpetal":
			for id: String in event["targets"]:
				var at := _center(id)
				_shoot(0.8, func(t: float) -> void:
					var width := 34.0 * sin(PI * t)
					draw_rect(Rect2(at.x - width / 2.0, at.y - 120, width, 150), Color(GOLD_GLOW, 0.45 * (1.0 - t))))
		"wildspark":
			var path := cells.duplicate()
			_shoot(0.7, func(t: float) -> void:
				for i in path.size():
					var age := t * 1.6 - float(i) / path.size()
					if age > 0.0 and age < 0.6:
						_flame(_cell(path[i]), 1.8, i, 1.0 - age / 0.6))
		"raincaller":
			_shoot(0.7, func(t: float) -> void:
				draw_rect(Rect2(Vector2.ZERO, BoardView.SCREEN), Color(0.25, 0.45, 0.9, 0.3 * (1.0 - t))))
		"mosswarden":
			_shoot(0.7, func(t: float) -> void:
				_ring(from, 110.0 * (1.0 - t) + 24.0, Color(THORN.lightened(0.4), t), 4.0))
		"aegis_01":
			_shoot(0.6, func(t: float) -> void:
				for id: String in event["targets"]:
					_hexagon(_center(id), 70.0 - 30.0 * t, Color(STEEL_GLOW, 1.0 - t), 6.0))
		_:
			var made := _set_of(event["id"])
			if made != null:
				made.cast(self, effect)
	_redraw()
	return "[color=#c9a6ff]%s casts [b]%s[/b]![/color]" % [_name_of(event["unit"]), event["name"]]


func _on_perk(unit: String, rule: StringName) -> void:
	var key := "%s|%s" % [unit, rule]
	if _clock - float(_said.get(key, -WORD_PAUSE)) < WORD_PAUSE:
		return
	_said[key] = _clock
	var perk: PerkData = CardDB.library.perks.get(rule)
	if perk == null:
		return
	var slot := _calls.filter(func(c: Dictionary) -> bool: return c["unit"] == unit and c["size"] < 20).size()
	_calls.append({"unit": unit, "text": perk.display_name, "color": UiKit.TRIM_LIGHT, "start": _clock,
		"life": WORD_TIME, "size": 15, "slot": slot})


## In Siege Mode the attacks of this unit have their own shot.
func fires_mortar(unit_id: String) -> bool:
	return _lasting.any(func(e: Dictionary) -> bool: return e["id"] == "pyroclast" and e["unit"] == unit_id)


## Siege Mode turns attacks into mortar shots that hit a 3x3 area.
func _on_attack(event: Dictionary) -> void:
	if not fires_mortar(event["unit"]):
		return
	var token: UnitToken = _tokens.get(event["target"])
	if token == null:
		return
	var cell: Vector2i = token.cell
	var from := _center(event["unit"]) - Vector2(0, 20)
	var to := _cell(cell)
	_shoot(0.55, func(t: float) -> void:
		if t < 0.6:
			var fly := t / 0.6
			_orb(from.lerp(to, fly) + Vector2(0, -110.0 * sin(PI * fly)), 8.0, FLAME)
		else:
			var fade := 1.0 - (t - 0.6) / 0.4
			var area := PackedVector2Array([to + Vector2(0, -3 * HALF.y), to + Vector2(3 * HALF.x, 0),
				to + Vector2(0, 3 * HALF.y), to + Vector2(-3 * HALF.x, 0)])
			draw_colored_polygon(area, Color(FLAME, 0.3 * fade))
			_ring(to, 30.0 + 80.0 * (1.0 - fade), Color(1.0, 0.8, 0.4, fade), 6.0))


func _shoot(life: float, drawer: Callable, delay: float = 0.0) -> void:
	_shots.append({"start": _clock + delay, "life": life, "draw": drawer})


## How long a shot waits so that those with the same key follow each other `gap` apart.
func _stagger(key: String, gap: float) -> float:
	var at := maxf(float(_queue.get(key, _clock)), _clock)
	_queue[key] = at + gap
	return at - _clock


## Color of a skill's element (or its other half), as its last cast had it.
func _tint(unit: String, id: String, half: int = 0) -> Color:
	var elements: Array = _elements.get("%s|%s" % [unit, id], [CardData.Element.NEUTRAL, CardData.Element.NEUTRAL])
	return UiKit.element_color(elements[half]).lightened(0.35)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if shown_zones().any(func(z: Dictionary) -> bool: return z["kind"] == "rain"):
		_draw_rain()
	for effect in _lasting:
		_draw_lasting(effect)
	for made in _sets:
		made.draw(self)
	for shot in _shots:
		if _clock >= shot["start"]:
			(shot["draw"] as Callable).call((_clock - shot["start"]) / shot["life"])
	for said in _calls:
		_draw_call(said)


func _draw_lasting(effect: Dictionary) -> void:
	var token: UnitToken = _tokens.get(effect["unit"])
	var shown := token != null and token.modulate.a > 0.5
	var age: float = _clock - effect["start"]
	var beat := 0.5 + 0.5 * sin(age * 6.0)
	match effect["id"]:
		"solpetal": # No hero drops below 1 HP: a halo over each.
			for id: String in effect["targets"]:
				if _alive(id):
					var head := _center(id) - Vector2(0, 30)
					_ellipse(head, Vector2(22, 8), Color(GOLD_GLOW, 0.65 + 0.35 * beat), 4.0)
					_orb(head + Vector2.from_angle(age * 3.0) * Vector2(22, 8), 3.5, Color.WHITE)
		"aegis_01": # A wall of light around every hero.
			for id: String in effect["targets"]:
				if _alive(id):
					var at := _center(id)
					_hexagon(at, 40.0, Color(STEEL_GLOW, 0.45 + 0.35 * beat), 3.0)
					var sheen := fposmod(age * 60.0, 80.0) - 40.0
					draw_line(at + Vector2(-22, sheen), at + Vector2(22, sheen), Color(1, 1, 1, 0.25), 3.0)
		"mosswarden": # Thick bark ring, the enemies pulled in.
			if shown:
				var foot := _cell(token.cell)
				_ellipse(foot, Vector2(52, 26) * BoardView.CAMERA, Color(THORN, 0.9), 7.0)
				var pull := 1.0 - fposmod(age * 0.9, 1.0)
				_ellipse(foot, Vector2(60, 30) * BoardView.CAMERA * (1.0 + pull), Color(THORN.lightened(0.4), 1.0 - pull), 3.0)
				for i in 6:
					var spot := foot + Vector2.from_angle(TAU * i / 6.0 + age * 0.4) * Vector2(52, 26) * BoardView.CAMERA
					draw_colored_polygon(PackedVector2Array([spot + Vector2(-5, 2), spot + Vector2(0, -16), spot + Vector2(5, 2)]),
						THORN.lightened(0.25))
		"pyroclast": # Dug in: a glowing reticle under it.
			if shown:
				var foot := _cell(token.cell)
				_ellipse(foot, Vector2(50, 25) * BoardView.CAMERA, Color(FLAME, 0.6 + 0.4 * beat), 4.0)
				for i in 4:
					var out := Vector2.from_angle(TAU * i / 4.0 + age) * Vector2(50, 25) * BoardView.CAMERA
					draw_line(foot + out * 0.65, foot + out * 1.35, Color(1.0, 0.8, 0.4), 4.0)
		"nullwing": # A see-through copy on the cell next to it.
			if shown and not (effect["cells"] as Array).is_empty():
				_draw_twin(token, effect["cells"][0], age, beat)
		_:
			var made := _set_of(effect["id"])
			if made != null:
				made.draw_lasting(self, effect, age)


func _draw_twin(token: UnitToken, cell: Vector2i, age: float, beat: float) -> void:
	var foot := _cell(cell)
	_ellipse(foot, Vector2(34, 17) * BoardView.CAMERA, Color(VOID, 0.5 + 0.3 * beat), 3.0)
	var body := token.body_picture()
	if body.is_empty():
		return
	var rect: Rect2 = body["rect"]
	rect.position += foot - token.foot() + Vector2(sin(age * 9.0) * 2.0, 0)
	var fade := clampf(age * 3.0, 0.0, 1.0)
	draw_texture_rect(body["texture"], Rect2(rect.position + Vector2(4, 0), rect.size), false, Color(VOID, 0.25 * fade))
	draw_texture_rect(body["texture"], rect, false, Color(0.55, 0.35, 0.9, (0.6 + 0.15 * beat) * fade))


func _draw_rain() -> void:
	for zone: Dictionary in shown_zones():
		if zone["kind"] != "rain":
			continue
		var i := 0
		for cell: Vector2i in zone["cells"]:
			for drop in 2:
				var seed_value := i * 0.618 + drop * 0.37
				var fall := fposmod(_clock * 1.7 + seed_value, 1.0)
				var at := _cell(cell) + Vector2((fposmod(seed_value * 7.3, 1.0) - 0.5) * HALF.x * 1.4, -90.0 * (1.0 - fall))
				draw_line(at, at + Vector2(-4, 14), Color(RAIN, 0.6), 2.0)
			i += 1


## On the floor, under the units.
func _draw_floor() -> void:
	for zone: Dictionary in shown_zones():
		var grow := clampf((_clock - zone["start"]) * 3.0, 0.0, 1.0)
		var n := 0
		for cell: Vector2i in zone["cells"]:
			var at := BoardView.cell_center(cell)
			var diamond := PackedVector2Array([at + Vector2(0, -HALF.y), at + Vector2(HALF.x, 0),
				at + Vector2(0, HALF.y), at + Vector2(-HALF.x, 0)])
			match zone["kind"]:
				"thorns":
					_floor.draw_colored_polygon(diamond, Color(0.2, 0.35, 0.08, 0.55 * grow))
					diamond.append(diamond[0])
					_floor.draw_polyline(diamond, Color(THORN.lightened(0.3), 0.9), 2.0)
					for offset: Vector2 in [Vector2(-28, -2), Vector2(0, -13), Vector2(4, 12), Vector2(28, 2)]:
						var base := at + offset * BoardView.CAMERA
						var tall := (18.0 + 2.0 * sin(_clock * 3.0 + n + offset.x)) * grow
						_floor.draw_colored_polygon(PackedVector2Array([base + Vector2(-6, 3), base + Vector2(3, -tall),
							base + Vector2(6, 3)]), THORN)
						_floor.draw_line(base + Vector2(1, -tall * 0.45), base + Vector2(-9, -tall * 0.7), Color("c8d878"), 2.0)
				"fire":
					_floor.draw_colored_polygon(diamond, Color(0.75, 0.2, 0.02, 0.5 * grow))
					diamond.append(diamond[0])
					_floor.draw_polyline(diamond, Color(FLAME, 0.9), 2.0)
					_flame(at, 1.0 * grow, n, 1.0, _floor)
				"rain":
					_floor.draw_colored_polygon(diamond, Color(0.25, 0.45, 0.85, 0.2 * grow))
					var ripple := fposmod(_clock * 1.1 + n * 0.381, 1.0)
					_floor.draw_set_transform(at + Vector2((n % 3 - 1) * 16, 0), 0.0, Vector2(1.0, 0.5))
					_floor.draw_arc(Vector2.ZERO, 4.0 + 18.0 * ripple, 0.0, TAU, 20, Color(RAIN, 0.8 * (1.0 - ripple)), 2.0)
					_floor.draw_set_transform(Vector2.ZERO)
				# DUMMY effect: replace with PixelLab art
				"poison":
					_fill(diamond, Color(0.3, 0.55, 0.1), Color(0.62, 0.9, 0.3), grow)
					for i in 3: # Bubbles that rise and pop.
						var rise := fposmod(_clock * 0.8 + n * 0.27 + i * 0.33, 1.0)
						var spot := at + Vector2((i - 1) * 20, 6 - 16.0 * rise + (i % 2) * 6)
						_floor.draw_arc(spot, (2.0 + 4.0 * rise) * grow, 0.0, TAU, 12, Color(0.75, 1.0, 0.4, 0.9 * (1.0 - rise)), 2.0)
				# DUMMY effect: replace with PixelLab art
				"storm":
					_fill(diamond, Color(0.3, 0.25, 0.55), Color(0.75, 0.7, 1.0), grow)
					if fposmod(_clock * 1.6 + n * 0.381, 1.0) < 0.35: # A spark now and then.
						var from := at + Vector2((n % 3 - 1) * 14, -12)
						_floor.draw_polyline(PackedVector2Array([from, from + Vector2(-7, 10), from + Vector2(5, 12),
							from + Vector2(-3, 24)]), Color(0.95, 0.95, 0.6, 0.9 * grow), 2.0)
				# DUMMY effect: replace with PixelLab art
				"light":
					_fill(diamond, Color(0.95, 0.8, 0.35), Color(1.0, 0.95, 0.65), grow * 0.8)
					var twinkle := 0.5 + 0.5 * sin(_clock * 3.0 + n * 1.7)
					var star := at + Vector2((n % 3 - 1) * 18, -4)
					for arm: Vector2 in [Vector2(9, 0), Vector2(0, 7)]:
						_floor.draw_line(star - arm * twinkle, star + arm * twinkle, Color(1, 1, 0.85, grow), 2.0)
				# DUMMY effect: replace with PixelLab art
				"dark":
					_fill(diamond, Color(0.16, 0.05, 0.28), VOID, grow)
					var turn := _clock * 1.4 + n
					_floor.draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
					for i in 2:
						_floor.draw_arc(Vector2.ZERO, 10.0 + 9.0 * i, turn + PI * i, turn + PI * i + 3.6, 16, Color(VOID, 0.85 * grow), 2.0)
					_floor.draw_set_transform(Vector2.ZERO)
			n += 1
	for made in _sets:
		made.draw_floor(self, _floor)


## The tinted cell with its rim.
func _fill(diamond: PackedVector2Array, inside: Color, rim: Color, grow: float) -> void:
	_floor.draw_colored_polygon(diamond, Color(inside, 0.45 * grow))
	diamond.append(diamond[0])
	_floor.draw_polyline(diamond, Color(rim, 0.75 * grow), 2.0)


## Three flickering tongues of fire standing on a cell.
func _flame(at: Vector2, size: float, seed_value: int, alpha: float, on: CanvasItem = self) -> void:
	for i in 3:
		var base := at + Vector2((i - 1) * 24, 6 if i != 1 else -4) * size
		var flicker := 0.7 + 0.3 * sin(_clock * 11.0 + seed_value * 2.1 + i * 2.7)
		for layer: Array in [[1.0, FLAME], [0.55, Color(1.0, 0.85, 0.3)]]:
			var width: float = 9.0 * size * layer[0]
			on.draw_colored_polygon(PackedVector2Array([base + Vector2(-width, 0),
				base + Vector2(sin(_clock * 7.0 + i) * 3.0, -28.0 * size * flicker * layer[0]),
				base + Vector2(width, 0), base + Vector2(0, 4)]), Color(layer[1], 0.9 * alpha))


func _draw_call(said: Dictionary) -> void:
	var t: float = (_clock - said["start"]) / said["life"]
	var big: bool = said["size"] >= 20
	var font := UiKit.title_font() if big else UiKit.heading_font()
	var size: int = said["size"]
	if big:
		size = roundi(size * lerpf(1.6, 1.0, clampf(t * 8.0, 0.0, 1.0)))
	var text: String = said["text"]
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := _center(said["unit"]) - Vector2(width / 2.0, 62.0 if big else 46.0 + 17.0 * said["slot"])
	at.y -= 16.0 * t
	at = Vector2(clampf(at.x, 8.0, BoardView.SCREEN.x - width - 8.0), maxf(at.y, 80.0))
	var alpha := clampf((1.0 - t) * 3.0, 0.0, 1.0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8 if big else 5, Color(UiKit.OUTLINE, alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(said["color"], alpha))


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
	draw_colored_polygon(points.slice(0, 6), Color(color, color.a * 0.18))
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
	var token: UnitToken = _tokens.get(unit_id)
	if token == null:
		return Vector2(640, 360)
	return token.position + token.size / 2.0 + (to_local(_board.global_position) if is_inside_tree() else Vector2.ZERO)


func _alive(unit_id: String) -> bool:
	var token: UnitToken = _tokens.get(unit_id)
	return token != null and token.modulate.a > 0.5


func _name_of(unit_id: String) -> String:
	var token: UnitToken = _tokens.get(unit_id)
	return token.display_name if token != null else unit_id
