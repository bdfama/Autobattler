class_name BossQueenAct
extends BossSkillAct
## "Six Hands": black-violet mist, six giant ghost hands around the heroes that clench at once,
## then the mana is drawn out of them to her.

const HANDS := 6
const HAND_HEIGHT := 184.0
const MIST := Color(0.13, 0.03, 0.22)
const VIOLET := Color("b06aff")
const MANA := Color("4aa8ff")

var _ring: Vector2 ## Half axes of the circle of hands.


func prepare() -> void:
	var reach := 0.0
	for at in heroes:
		reach = maxf(reach, absf(at.x - middle.x) + absf(at.y - middle.y))
	var x := clampf(reach + 110.0, 180.0, 330.0)
	_ring = Vector2(x, x * 0.52)


func _hand_at(i: int) -> Vector2:
	var a := TAU * i / HANDS
	return middle + Vector2(cos(a) * _ring.x, sin(a) * _ring.y)


func step(delta: float) -> void:
	if t > 0.2 and t < IMPACT and fx.rng.randf() < delta * 40.0:
		var at := _hand_at(fx.rng.randi() % HANDS) + Vector2(fx.rng.randf_range(-40, 40), 0)
		fx.emit(at, Vector2(0, fx.rng.randf_range(-90, -40)), 0.8, VIOLET, 4.0)


func hit() -> void:
	fx.shake(17.0, 0.45)
	for at in chests:
		fx.burst(at, 8, 260.0, 0.5, [VIOLET, Color.WHITE, MANA], 6.0)


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	var fade := 1.0 - part(IMPACT + 0.35, END)
	match layer:
		&"floor":
			_draw_mist(c, part(0.05, 0.6) * fade)
		&"floor_glow":
			var warn := part(0.4, 1.0) * fade
			for i in HANDS:
				BossFx.floor_band(c, _hand_at(i), 48.0 + 5.0 * sin(t * 8.0 + i), 10.0, Color(VIOLET, 0.5 * warn), 8.0)
		&"back":
			_draw_hands(c, false, fade)
		&"front":
			_draw_hands(c, true, fade)
		&"glow":
			for i in HANDS:
				var strength := part(0.45 + i * 0.05, 0.9) * fade
				BossFx.glow(c, _hand_at(i) + Vector2(0, -HAND_HEIGHT * 0.5), 90.0, Color(0.45, 0.2, 0.9, 0.28 * strength))
			if t >= IMPACT:
				_draw_drain(c)


func _draw_mist(c: CanvasItem, strength: float) -> void:
	if strength <= 0.0:
		return
	for i in 70:
		var a := BossFx.pick(i, 1) * TAU + t * (0.25 if i % 2 else -0.2)
		var r := sqrt(BossFx.pick(i, 2)) * 1.12
		var at := middle + Vector2(cos(a) * _ring.x, sin(a) * _ring.y) * r
		var half := (26.0 + 30.0 * BossFx.pick(i, 3)) * (0.4 + 0.6 * part(0.05, 0.6))
		var tone := MIST if i % 4 else Color(0.34, 0.1, 0.52)
		# Stepped iso blobs.
		for step_at in 3:
			var wide := half * (1.0 - step_at * 0.3)
			for side: float in [-1.0, 1.0]:
				c.draw_rect(Rect2((at + Vector2(-wide, side * step_at * 6.0 - 3.0)).snapped(Vector2(4, 4)), Vector2(wide * 2.0, 6).snapped(Vector2(4, 2))),
					Color(tone, 0.62 * strength))


## The hands behind the heroes are drawn under them, the others over them.
func _draw_hands(c: CanvasItem, in_front: bool, fade: float) -> void:
	var clenched := t >= IMPACT
	var texture := fx.art("ghost_fist" if clenched else "ghost_hand")
	var factor := HAND_HEIGHT / texture.get_height()
	for i in HANDS:
		var at := _hand_at(i)
		if (at.y > middle.y + 4.0) != in_front:
			continue
		var rise := ease(part(0.35 + i * 0.05, 0.95 + i * 0.05), 0.4)
		if rise <= 0.0:
			continue
		var inward := (middle - at).normalized()
		var mirror := -1.0 if at.x < middle.x - 4.0 else 1.0
		# Fingers move while they hang there, then they reach back and strike.
		var sway := 0.11 * sin(t * 5.0 + i * 1.7)
		var stretch := Vector2(1.0 + 0.07 * sin(t * 11.0 + i * 2.0), 1.0 + 0.05 * sin(t * 9.0 + i))
		var back := part(1.62, 1.86) * (0.0 if clenched else 1.0)
		var lean := inward.x * (-0.25 * back)
		var goal := at - inward * 34.0 * back + Vector2(0, -18.0 * back)
		var grow := 1.0 + 0.18 * back
		if clenched:
			var lunge := ease(part(IMPACT, IMPACT + 0.07), 0.3)
			goal = at + inward * minf(at.distance_to(middle) * 0.3, 62.0) * lunge
			lean = inward.x * 0.55 * lunge
			sway = 0.02 * sin(t * 30.0 + i)
			stretch = Vector2.ONE
			grow = 1.0 + 0.22 * sin(part(IMPACT, IMPACT + 0.25) * PI)
		var size := Vector2(mirror, 1.0) * stretch * factor * grow
		BossFx.sprite(c, texture, goal + Vector2(0, 6), size, lean + sway, Color(1, 1, 1, 0.93 * fade), Vector2(0.5, 1.0), rise)


## Ribbons of blue mana from every hero to her, and violet flames where they stand.
func _draw_drain(c: CanvasItem) -> void:
	var since := t - IMPACT
	var fade := 1.0 - part(END - 0.25, END)
	for i in chests.size():
		var from := chests[i]
		var control := from.lerp(boss, 0.45) + Vector2(0, -150.0 - 30.0 * (i % 3))
		var head := clampf(since / 0.45, 0.0, 1.0)
		var tail := clampf((since - 0.3) / 0.5, 0.0, 1.0)
		for n in 34:
			var u := lerpf(tail, head, n / 33.0)
			var at := from.lerp(control, u).lerp(control.lerp(boss, u), u)
			at += Vector2(0, 9.0 * sin(u * 16.0 - t * 22.0 + i))
			var side := 6.0 + 9.0 * (n / 33.0)
			BossFx.block(c, at, side, Color(MANA, 0.75 * fade))
			BossFx.block(c, at, side * 0.4, Color(0.85, 0.95, 1.0, fade))
		for k in 7:
			var rise := fposmod(since * 2.4 + BossFx.pick(k, i + 1), 1.0)
			var at := heroes[i] + Vector2((k - 3) * 9.0, -rise * 62.0)
			BossFx.block(c, at, 16.0 * (1.0 - rise) + 2.0, Color(VIOLET, 0.8 * (1.0 - rise) * fade))
