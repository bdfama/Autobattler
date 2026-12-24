class_name BossChampionExtra
extends BossExtraAct
## The First Champion: Shatter Chain (a sword of light through your Mult), Challenge (a spotlight
## and three cuts) and Burning Wings (white fire).

const GOLD := Color("ffd860")
const RED := Color("ff3b3b")
const SWORD := 330.0
const CUT := Vector2(-0.82, 0.57) ## The way the big sword flies.
const CUTS: Array = [[0.62, Vector2(0.82, 0.57)], [0.8, Vector2(-0.82, 0.57)], [1.0, Vector2(1.0, -0.06)]]

var _number: Vector2
var _stumble: bool = false


func ready_up() -> void:
	_number = fx.mult_point()
	_stumble = event.get("result", &"") == &"stumble"


func step(_delta: float) -> void:
	match kind:
		&"duel":
			for cut: Array in CUTS:
				if passed(cut[0]):
					fx.burst(marks[0], 9, 260.0, 0.35, [Color.WHITE, RED, GOLD], 4.0)
					fx.shake(6.0, 0.15)
		&"burning_wings":
			if t < impact + 0.2:
				var at := boss + Vector2(fx.rng.randf_range(-150, 150), fx.rng.randf_range(-120, 0))
				fx.emit(at, Vector2(0, fx.rng.randf_range(-130, -60)), 0.45, WHITE_FIRE[fx.rng.randi() % 3], 6.0)


func hit() -> void:
	match kind:
		&"shatter_chain":
			fx.shake(15.0, 0.4)
			if _stumble:
				fx.burst(_number + Vector2(20, 0), 24, 380.0, 0.45, [Color.WHITE, GOLD], 6.0)
				fx.burst(boss + Vector2(0, -60), 10, 180.0, 0.45, [GOLD, Color.WHITE], 6.0)
			else:
				fx.burst(_number, 46, 420.0, 0.5, [Color("f5eedd"), GOLD, RED, Color("fff6c8")], 8.0, 620.0)
		&"duel":
			fx.shake(12.0, 0.3)
		&"burning_wings":
			fx.shake(13.0, 0.4)
			fx.burst(boss, 40, 440.0, 0.5, WHITE_FIRE, 8.0, 0.0)


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	match kind:
		&"shatter_chain":
			_draw_shatter(layer, c)
		&"duel":
			_draw_duel(layer, c)
		&"burning_wings":
			_draw_wings(layer, c)


## Tip and turn of the big sword: it hangs, drives through the number, and bounces on a stumble.
func _blade() -> Array:
	var turn := CUT.angle() - PI / 2.0
	var hang := _number - CUT * (260.0 + 40.0 * part(0.3, 0.75))
	var fall := part(0.82, impact)
	var tip := hang.lerp(_number + CUT * (0.0 if _stumble else 90.0), fall * fall * fall)
	if _stumble and t > impact:
		var back := ease(part(impact, end), 0.4)
		tip += Vector2(230.0, -40.0) * back
		turn += 5.0 * back
	return [tip, turn]


func _draw_shatter(layer: StringName, c: CanvasItem) -> void:
	var texture := fx.art("light_sword")
	var born := part(0.12, 0.4)
	var blade := _blade()
	if layer == &"back_glow" or layer == &"glow":
		if layer == &"glow":
			BossFx.glow(c, _number, 110.0, Color(RED, 0.55 * part(0.4, 0.9) * fade()))
			var way := Vector2.from_angle(float(blade[1]) + PI / 2.0)
			BossFx.glow(c, blade[0] - way * SWORD * 0.5, SWORD * 0.45, Color(GOLD, 0.4 * born * fade()))
			var fall := part(0.82, impact)
			if fall > 0.0 and t < impact:
				var side := way.orthogonal() * 22.0
				c.draw_polygon(PackedVector2Array([blade[0] + side, blade[0] - way * 520.0 * fall, blade[0] - side]),
					PackedColorArray([Color(GOLD, 0.8), Color(GOLD, 0.0), Color(GOLD, 0.8)]))
			if t >= impact and not _stumble:
				slash(c, _number, CUT, 170.0, 1.0, GOLD, fade())
			if t >= impact and _stumble:
				BossFx.glint(c, _number + Vector2(30, 0), 90.0 * (1.0 - part(impact, impact + 0.3)), Color(1, 0.95, 0.7))
		return
	if layer == &"front" and born > 0.0:
		BossFx.sprite(c, texture, blade[0], Vector2.ONE * SWORD / texture.get_height() * (0.5 + 0.5 * ease(born, 0.4)),
			blade[1], Color(1, 1, 1, born * fade()), Vector2(0.5, 1.0))
	if layer == &"top":
		if t >= impact and not _stumble:
			# The crack through the number: a jagged row of dark blocks with a hot edge.
			for n in 16:
				var at := _number + Vector2((n - 7.5) * 9.0, (n % 4 - 1.5) * 9.0 - (n - 7.5) * 3.0)
				BossFx.block(c, at, 14.0, Color(0.06, 0.02, 0.02, fade()))
				BossFx.block(c, at, 6.0, Color(1.0, 0.5, 0.2, fade()))
		if t >= impact and _stumble:
			for i in 6:
				var a := TAU * i / 6.0 + t * 7.0
				BossFx.glint(c, boss + Vector2(cos(a) * 62.0, -96.0 + sin(a) * 20.0), 13.0, Color(GOLD, fade()))


func _draw_duel(layer: StringName, c: CanvasItem) -> void:
	var foot := mark_feet[0]
	var light := part(0.1, 0.35) * fade()
	match layer:
		&"floor_glow":
			c.draw_set_transform(foot, 0.0, Vector2(1.0, 0.5))
			c.draw_circle(Vector2.ZERO, 78.0, Color(1.0, 0.9, 0.6, 0.5 * light))
			c.draw_set_transform(Vector2.ZERO)
			# And one on him, the challenger.
			BossFx.floor_band(c, ground, 62.0, 16.0, Color(RED, 0.8 * light), 8.0)
		&"back_glow":
			var top := Vector2(foot.x, -20.0)
			for wide: float in [78.0, 48.0]:
				c.draw_polygon(PackedVector2Array([top + Vector2(-14, 0), top + Vector2(14, 0), foot + Vector2(wide, 0), foot + Vector2(-wide, 0)]),
					PackedColorArray([Color(1.0, 0.92, 0.65, 0.05 * light), Color(1.0, 0.92, 0.65, 0.05 * light),
						Color(1.0, 0.92, 0.65, 0.28 * light), Color(1.0, 0.92, 0.65, 0.28 * light)]))
		&"front":
			for cut: Array in CUTS:
				var since: float = t - float(cut[0]) + 0.07
				if since > 0.0:
					slash(c, marks[0], (cut[1] as Vector2).normalized(), 92.0, minf(since / 0.07, 1.0), RED,
						1.0 - clampf((since - 0.22) / 0.3, 0.0, 1.0))
		&"glow":
			BossFx.glow(c, marks[0], 130.0, Color(RED, 0.8 * (1.0 - part(impact, impact + 0.35)) * part(impact - 0.05, impact)))


func _draw_wings(layer: StringName, c: CanvasItem) -> void:
	var open := ease(part(0.1, impact - 0.1), 0.5)
	var burn := open * fade()
	if burn <= 0.0:
		return
	var flare := 1.0 + 0.4 * sin(part(impact - 0.05, impact + 0.3) * PI)
	if layer == &"back":
		for side: float in [-1.0, 1.0]:
			for i in 10:
				var u := i / 9.0
				var foot := boss + Vector2(side * (26.0 + 170.0 * u * open), 30.0 - 96.0 * sin(u * 2.3) * open)
				flame(c, foot, 34.0 - 10.0 * u, (60.0 + 90.0 * sin(u * 2.6)) * open * flare, WHITE_FIRE, i * 2 + int(side) + 2, burn)
	elif layer == &"back_glow":
		for side: float in [-1.0, 1.0]:
			BossFx.glow(c, boss + Vector2(side * 110.0 * open, -50.0), 150.0 * flare, Color(1.0, 0.8, 0.45, 0.5 * burn))
