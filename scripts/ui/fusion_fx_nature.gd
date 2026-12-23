class_name FusionFxNature
extends FusionFxSet
## Tide of Life, Thousand Eyes, Orchid's Kiss, Prism Split and Spirit Kin.

const IDS: Array[String] = ["tidebloom", "nightivy", "gloomorchid", "lumenleaf", "sporeveil"]
const ARROW_GAP := 0.11

## Heroes whose next skill Prism Split doubles: id -> the hero that split it.
var _split: Dictionary = {}


func handles(id: String) -> bool:
	return IDS.has(id)


func cast(fx: FusionFx, effect: Dictionary) -> void:
	var from := fx._center(effect["unit"])
	var color := fx._tint(effect["unit"], effect["id"])
	var other := fx._tint(effect["unit"], effect["id"], 1)
	match effect["id"]:
		"sporeveil":
			_spirit_wave(fx, from, effect["targets"])
		"nightivy": # Eyes open in the dark around the archer.
			fx._shoot(0.9, func(t: float) -> void:
				var open := sin(PI * t)
				for i in 7:
					var at := from + Vector2.from_angle(TAU * i / 7.0 - PI / 2.0) * Vector2(66, 48)
					_eye(fx, at, 12.0, open, color if i % 2 == 0 else other))
		"lumenleaf": # One beam in, one to every other hero.
			for id: String in effect["targets"]:
				_split[id] = effect["unit"]
				var to := fx._center(id)
				fx._shoot(0.6, func(t: float) -> void:
					var tip := from.lerp(to, minf(t * 2.0, 1.0))
					var side := (to - from).normalized().orthogonal() * 5.0
					fx.draw_line(from + side, tip + side, Color(color, 1.0 - t), 4.0)
					fx.draw_line(from - side, tip - side, Color(other, 1.0 - t), 4.0)
					fx.draw_line(from, tip, Color(1, 1, 1, 0.8 * (1.0 - t)), 3.0))
			fx._shoot(0.6, func(t: float) -> void:
				_prism(fx, from + Vector2(0, -46), 26.0 * sin(PI * t), color, other, 1.0))


func step(fx: FusionFx, event: Dictionary) -> void:
	var unit: String = event["unit"]
	var color := fx._tint(unit, event["id"])
	var other := fx._tint(unit, event["id"], 1)
	var targets: Array = event["targets"]
	var cells: Array = event["cells"]
	match event["id"]:
		"sporeveil":
			if event["step"] != "sprout":
				return
			for cell: Vector2i in cells:
				var foot := fx._cell(cell)
				fx._shoot(0.7, func(t: float) -> void:
					fx._ring(foot, 10.0 + 40.0 * t, Color(SpiritArt.GLOW, 1.0 - t), 4.0)
					for i in 5:
						var at := foot + Vector2(sin(i * 2.4 + t * 8.0) * 22.0 * (1.0 - t), -70.0 * t - i * 5.0)
						fx._orb(at, 4.0 * (1.0 - t), SpiritArt.GLOW))
		"tidebloom":
			if event["step"] not in ["revive", "wave"]:
				return
			_wave(fx, color, other)
			if event["step"] == "revive" and not cells.is_empty():
				var foot := fx._cell(cells[0])
				fx._shoot(1.3, func(t: float) -> void:
					var fade := 1.0 - t
					var width := 56.0 * (1.0 - t * 0.5)
					fx.draw_rect(Rect2(foot.x - width / 2.0, foot.y - 150, width, 150), Color(color, 0.4 * fade))
					fx.draw_rect(Rect2(foot.x - width / 6.0, foot.y - 150, width / 3.0, 150), Color(1, 1, 1, 0.3 * fade))
					fx._ring(foot, 20.0 + 70.0 * t, Color(other, fade), 5.0)
					for i in 7: # Petals carried up.
						var rise := fposmod(t * 1.6 + i * 0.29, 1.0)
						var at := foot + Vector2(sin(i * 2.4 + t * 6.0) * 30.0, -130.0 * rise)
						_petal(fx, at, i * 1.7 + t * 5.0, 9.0, Color(other if i % 2 == 0 else color, fade)), 0.15)
			else:
				for id: String in targets:
					var at := fx._center(id)
					fx._shoot(0.9, func(t: float) -> void:
						fx._ring(at + Vector2(0, 26.0 - 50.0 * t), 34.0, Color(color, 1.0 - t), 4.0)
						for i in 3:
							fx._orb(at + Vector2((i - 1) * 18.0, 20.0 - 55.0 * t - i * 6.0), 4.0 * (1.0 - t), other), 0.25)
		"nightivy":
			if event["step"] != "arrow" or cells.is_empty():
				return
			var from := fx._center(unit) + Vector2(0, -16)
			var to := fx._cell(cells[0]) + Vector2(0, -28)
			fx._shoot(0.45, func(t: float) -> void:
				var way := (to - from).normalized()
				if t < 0.55:
					var tip := from.lerp(to, t / 0.55)
					fx.draw_line(tip - way * 62.0, tip, Color(color, 0.55), 7.0)
					fx.draw_line(tip - way * 34.0, tip, Color.WHITE, 2.0)
					fx.draw_colored_polygon(PackedVector2Array([tip + way * 14, tip + way.orthogonal() * 8,
						tip - way.orthogonal() * 8]), other)
				else:
					var burst := (t - 0.55) / 0.45
					_eye(fx, to + Vector2(0, -20), 11.0, 1.0 - burst, color)
					for i in 4:
						var out := Vector2.from_angle(TAU * i / 4.0 + PI / 4.0)
						fx.draw_line(to + out * (6.0 + 18.0 * burst), to + out * (14.0 + 26.0 * burst), Color(other, 1.0 - burst), 3.0),
				fx._stagger("arrow|" + unit, ARROW_GAP))
		"gloomorchid":
			if event["step"] != "bloom" or cells.is_empty():
				return
			var at := fx._cell(cells[0]) + Vector2(0, -34)
			fx._shoot(1.1, func(t: float) -> void:
				var fade := clampf((1.0 - t) * 2.0, 0.0, 1.0)
				var out := 1.0 - pow(1.0 - minf(t * 2.5, 1.0), 3.0)
				_orchid(fx, at, 66.0 * out, t * 0.8, color, other, fade)
				fx._ring(at, 30.0 + 90.0 * t, Color(other, 1.0 - t), 6.0)
				for i in 10:
					var way := Vector2.from_angle(TAU * i / 10.0)
					_petal(fx, at + way * (30.0 + 80.0 * t), way.angle(), 10.0 * fade, Color(color, fade)))
		"lumenleaf":
			if event["step"] != "split":
				return
			# The step names the Lumenleaf that split, `targets` the hero casting twice.
			var hero: String = unit if targets.is_empty() else targets[0]
			_split.erase(hero)
			var at := fx._center(hero)
			var token: UnitToken = fx._tokens.get(hero)
			var body: Dictionary = {} if token == null else token.body_picture()
			fx._shoot(0.8, func(t: float) -> void:
				var fade := 1.0 - t
				if not body.is_empty(): # Two images of the hero step apart.
					var rect: Rect2 = body["rect"]
					rect.position += at - token.size / 2.0
					for side: float in [-1.0, 1.0]:
						var copy := Rect2(rect.position + Vector2(side * 54.0 * sqrt(t), 0), rect.size)
						fx.draw_texture_rect(body["texture"], copy, false, Color(color if side < 0.0 else other, 0.85 * fade))
				_prism(fx, at + Vector2(0, -52), 20.0, color, other, fade))


func draw_lasting(fx: FusionFx, effect: Dictionary, age: float) -> void:
	if effect["id"] != "gloomorchid" or (effect["targets"] as Array).is_empty():
		return
	var victim: String = effect["targets"][0]
	if not fx._alive(victim):
		return
	# The bud over the marked enemy opens until it blooms.
	var grown := clampf(age / maxf(effect["seconds"], 0.1), 0.0, 1.0)
	var at := fx._center(victim) + Vector2(0, -62 + sin(age * 3.0) * 3.0)
	var color := fx._tint(effect["unit"], effect["id"])
	var other := fx._tint(effect["unit"], effect["id"], 1)
	_orchid(fx, at, 13.0 + 15.0 * grown, age * 0.6, color, other, 1.0, 0.35 + 0.65 * grown)
	fx.draw_arc(at, 34.0, -PI / 2.0, -PI / 2.0 + TAU * grown, 32, Color(other, 0.95), 4.0)


## The heroes still waiting for their second cast carry a small prism.
func draw(fx: FusionFx) -> void:
	for id: String in _split:
		if not fx._alive(id):
			continue
		var at := fx._center(id)
		var color := fx._tint(_split[id], "lumenleaf")
		var other := fx._tint(_split[id], "lumenleaf", 1)
		_prism(fx, at + Vector2(0, -54 + sin(fx._clock * 4.0) * 3.0), 13.0, color, other, 1.0)
		for i in 3:
			var spot := at + Vector2.from_angle(fx._clock * 2.2 + TAU * i / 3.0) * Vector2(34, 16) + Vector2(0, 14)
			fx._orb(spot, 3.5, color if i % 2 == 0 else other)


func busy() -> bool:
	return not _split.is_empty()


func clear(_fx: FusionFx) -> void:
	_split.clear()


## Turquoise spirit wisps sweep over the whole field to the far side, one through every enemy.
func _spirit_wave(fx: FusionFx, from: Vector2, targets: Array) -> void:
	fx._shoot(1.1, func(t: float) -> void:
		var row := lerpf(BattleSim.BOARD_HEIGHT - 0.5, -1.0, t)
		var fade := clampf(sin(PI * t) * 1.6, 0.0, 1.0)
		var points := PackedVector2Array()
		for i in BattleSim.BOARD_WIDTH * 4 + 1:
			var x := i / 4.0 - 0.5
			var at := fx._cell(Vector2i.ZERO) + Vector2((x - row) * fx.HALF.x, (x + row) * fx.HALF.y)
			points.append(at + Vector2(0, sin(i * 0.8 + t * 16.0) * 8.0 - 16.0))
		fx.draw_polyline(points, Color(SpiritArt.GLOW, 0.35 * fade), 22.0)
		fx.draw_polyline(points, Color(SpiritArt.GLOW.lightened(0.6), 0.9 * fade), 4.0)
		for i in range(2, points.size(), 4):
			_wisp(fx, points[i] + Vector2(0, sin(i + t * 12.0) * 10.0 - 14.0), Vector2(0, -1), fade))
	for id: String in targets:
		var to := fx._center(id)
		fx._shoot(0.7, func(t: float) -> void:
			var fly := minf(t / 0.65, 1.0)
			var at := from.lerp(to, fly) + Vector2(0, -60.0 * sin(PI * fly))
			if t < 0.65:
				_wisp(fx, at, (to - from).normalized(), 1.0)
			else:
				var burst := (t - 0.65) / 0.35
				fx._ring(to, 12.0 + 40.0 * burst, Color(SpiritArt.GLOW, 1.0 - burst), 5.0))


## A spirit flame flying `way`, its tail behind it.
func _wisp(fx: FusionFx, at: Vector2, way: Vector2, alpha: float) -> void:
	for i in range(3, 0, -1):
		fx._orb(at - way * (i * 9.0), 6.0 - i, Color(SpiritArt.GLOW, alpha * (1.0 - i * 0.22)))
	fx._orb(at, 6.5, Color(SpiritArt.GLOW, alpha))


## A wave rolling over your half of the field, from the back to the front.
func _wave(fx: FusionFx, color: Color, other: Color) -> void:
	fx._shoot(1.0, func(t: float) -> void:
		var row := lerpf(BattleSim.BOARD_HEIGHT - 0.5, BattleSim.PLAYER_FIRST_ROW - 1.0, t)
		var fade := sin(PI * clampf(t, 0.0, 1.0))
		for layer: Array in [[0.0, color, 14.0], [0.35, other, 8.0], [0.7, color, 5.0]]:
			var points := PackedVector2Array()
			for i in BattleSim.BOARD_WIDTH * 4 + 1:
				var x := i / 4.0 - 0.5
				var y: float = row + layer[0]
				var at := fx._cell(Vector2i.ZERO) + Vector2((x - y) * fx.HALF.x, (x + y) * fx.HALF.y)
				points.append(at + Vector2(0, sin(i * 0.9 + t * 14.0) * 6.0 - 8.0))
			fx.draw_polyline(points, Color(layer[1], 0.85 * fade), layer[2])
			for i in range(1, points.size(), 4):
				fx._orb(points[i] + Vector2(0, -10), 3.0 * fade, Color(1, 1, 1, 0.8 * fade)))


func _petal(fx: FusionFx, at: Vector2, angle: float, size: float, color: Color) -> void:
	if size < 1.0 or color.a <= 0.01:
		return
	var along := Vector2.from_angle(angle) * size
	var side := along.orthogonal() * 0.5
	fx.draw_colored_polygon(PackedVector2Array([at - along, at + side, at + along, at - side]), color)


func _orchid(fx: FusionFx, at: Vector2, size: float, turn: float, color: Color, other: Color, alpha: float,
		open: float = 1.0) -> void:
	if size < 2.0 or alpha <= 0.01:
		return
	for i in 5:
		var angle := turn * 0.3 - PI / 2.0 + TAU * i / 5.0 * open
		var way := Vector2.from_angle(angle)
		_petal(fx, at + way * size * 0.55, angle, size * 0.62, Color(UiKit.OUTLINE, alpha))
		_petal(fx, at + way * size * 0.55, angle, size * 0.52, Color(color.darkened(0.15) if i % 2 == 0 else color, alpha))
	fx._orb(at, size * 0.2, Color(other, alpha))


func _eye(fx: FusionFx, at: Vector2, size: float, open: float, color: Color) -> void:
	if open <= 0.05:
		return
	var lid := PackedVector2Array([at + Vector2(-size, 0), at + Vector2(0, -size * 0.65 * open), at + Vector2(size, 0),
		at + Vector2(0, size * 0.65 * open)])
	fx.draw_colored_polygon(lid, Color(UiKit.OUTLINE, 0.9 * open))
	lid.append(lid[0])
	fx.draw_polyline(lid, Color(color, open), 2.0)
	fx.draw_circle(at, size * 0.3 * open, Color(color.lightened(0.4), open))


func _prism(fx: FusionFx, at: Vector2, size: float, color: Color, other: Color, alpha: float) -> void:
	if size < 2.0 or alpha <= 0.01:
		return
	var top := at + Vector2(0, -size)
	var left := at + Vector2(-size * 0.8, size * 0.6)
	var right := at + Vector2(size * 0.8, size * 0.6)
	fx.draw_colored_polygon(PackedVector2Array([top, at, left]), Color(color, 0.9 * alpha))
	fx.draw_colored_polygon(PackedVector2Array([top, right, at]), Color(other, 0.9 * alpha))
	fx.draw_colored_polygon(PackedVector2Array([at, right, left]), Color(1, 1, 1, 0.75 * alpha))
	fx.draw_polyline(PackedVector2Array([top, right, left, top]), Color(UiKit.OUTLINE, alpha), 2.0)
