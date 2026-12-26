extends Node2D
## Dummy effects of the six Legendary cards, drawn in code (LegendShow).

enum Kind { STOLEN_HOUR, DEJA_VU, PRISM_NIGHT, ARMY, RECKONING, SHARED_FATE }

const SECONDS := 0.9
const RAINBOW: Array[Color] = [Color("ff5340"), Color("ff9a3c"), Color("ffd23f"), Color("7fd69c"), Color("5ab4ff"), Color("b58cff")]

var _kind: int
var _points: Array = []
var _age := 0.0


func setup(kind: int, points: Array) -> void:
	name = "LegendFx"
	_kind = kind
	_points = points
	z_index = 5


func _process(delta: float) -> void:
	_age += delta
	if _age >= SECONDS:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var part := _age / SECONDS
	var fade := 1.0 - part * part
	for at: Vector2 in _points:
		match _kind:
			Kind.STOLEN_HOUR:
				draw_circle(at, 64.0, Color(0.02, 0.05, 0.08, 0.6 * fade))
				draw_arc(at, 64.0, 0.0, TAU, 48, Color(1, 0.92, 0.6, fade), 4.0)
				for i in 12:
					var tick := Vector2.from_angle(i * TAU / 12.0)
					draw_line(at + tick * 52.0, at + tick * 60.0, Color(1, 0.92, 0.6, fade), 3.0)
				var hand := Vector2.from_angle(part * TAU * 2.0 - PI / 2.0)
				draw_line(at, at + hand * 48.0, Color(1, 1, 1, fade), 5.0)
			Kind.DEJA_VU:
				for i in 2:
					var start := part * TAU + i * PI
					draw_arc(at, 46.0, start, start + PI * 0.7, 24, Color(0.6, 0.8, 1.0, fade), 6.0)
					var tip := at + Vector2.from_angle(start + PI * 0.7) * 46.0
					draw_circle(tip, 8.0, Color(0.6, 0.8, 1.0, fade))
			Kind.PRISM_NIGHT:
				for i in RAINBOW.size():
					draw_arc(at, 20.0 + part * 90.0 + i * 6.0, PI, TAU, 32, Color(RAINBOW[i], fade), 5.0)
			Kind.ARMY:
				for i in 3:
					var ghost := at + Vector2((i - 1) * 22.0 + sin(part * 9.0 + i) * 6.0, 16.0 - part * 60.0 - i * 6.0)
					draw_circle(ghost, 9.0, Color(0.6, 1.0, 0.8, 0.7 * fade))
					draw_rect(Rect2(ghost + Vector2(-9, 0), Vector2(18, 14)), Color(0.6, 1.0, 0.8, 0.5 * fade))
			Kind.RECKONING:
				var top := at + Vector2(0, -90.0 + minf(part * 3.0, 1.0) * 70.0)
				draw_line(top + Vector2(0, -46), top + Vector2(0, 30), Color(1, 0.95, 0.7, fade), 7.0)
				draw_line(top + Vector2(-16, -30), top + Vector2(16, -30), Color(1, 0.95, 0.7, fade), 5.0)
				draw_arc(at, 10.0 + part * 36.0, 0.0, TAU, 32, Color(1, 0.85, 0.4, fade), 3.0)
			Kind.SHARED_FATE:
				draw_arc(at, 16.0 + sin(part * PI) * 16.0, 0.0, TAU, 32, Color(0.56, 0.89, 1.0, fade), 4.0)
	if _kind == Kind.SHARED_FATE and _points.size() == 2:
		draw_dashed_line(_points[0], _points[1], Color(0.56, 0.89, 1.0, fade), 3.0, 10.0)
