class_name BossChampionAct
extends BossSkillAct
## "Thousand Blades": swords of light fan out like a second pair of wings, turn, rain down on the
## heroes, and one giant sword slams into the middle of them.

const SWORDS := 18
const HEIGHT := 118.0 ## Of a small sword on screen.
const GIANT := 350.0
const FIRST := 0.12
const APART := 0.045
const TURN := 1.02
const LAUNCH := 1.3
const STAGGER := 0.022
const FLIGHT := 0.17
const FEATHERS := 26
const GOLD := Color("ffd860")
const SUNK := 0.86 ## Share of a stuck sword above the floor.

var _targets: Array[Vector2] = []
var _cracks: Array[PackedVector2Array] = []


func prepare() -> void:
	for i in SWORDS:
		_targets.append(heroes[i % heroes.size()] + Vector2((BossFx.pick(i, 4) - 0.5) * 64.0, (BossFx.pick(i, 5) - 0.5) * 30.0))
	for i in 9:
		var at := middle
		var turn := TAU * i / 9.0 + BossFx.pick(i, 6) * 0.5
		var path := PackedVector2Array([at])
		for k in 7:
			var bend := turn + (BossFx.pick(i * 7 + k, 7) - 0.5) * 1.3
			at += Vector2(cos(bend), sin(bend) * 0.5) * 34.0
			path.append(at)
		_cracks.append(path)


## Where sword `i` hangs in the fan and how it points (tip outward).
func _fan(i: int) -> Array:
	var k := i / 2
	var a := lerpf(-1.5, 0.55, k / float(SWORDS / 2 - 1))
	if i % 2 == 1:
		a = PI - a
	var way := Vector2.from_angle(a)
	var at := boss + Vector2(0, 4) + Vector2(way.x * 1.3, way.y) * (104.0 + 16.0 * (k % 2))
	return [at, way.angle() - PI / 2.0]


## Middle and turn of sword `i` now; "stuck" once it is in the floor.
func _sword(i: int) -> Dictionary:
	var fan := _fan(i)
	var at: Vector2 = fan[0]
	var turn: float = fan[1]
	var aim: float = (_targets[i] - at).angle() - PI / 2.0
	var turning := ease(part(TURN + i * 0.006, TURN + 0.24 + i * 0.006), -2.0)
	turn = lerp_angle(turn, aim, turning)
	at -= Vector2.from_angle(aim + PI / 2.0) * 22.0 * turning
	var from := LAUNCH + i * STAGGER
	if t >= from:
		var go := part(from, from + FLIGHT)
		var goal := _targets[i] - Vector2.from_angle(aim + PI / 2.0) * HEIGHT / 2.0
		at = at.lerp(goal, go * go)
		if go >= 1.0:
			return {"at": _targets[i], "turn": lerp_angle(aim, (BossFx.pick(i, 8) - 0.5) * 0.5, 0.6), "stuck": true}
	return {"at": at, "turn": turn, "stuck": false}


func step(delta: float) -> void:
	for i in SWORDS:
		if passed(LAUNCH + i * STAGGER + FLIGHT):
			fx.burst(_targets[i], 4, 190.0, 0.35, [Color.WHITE, GOLD], 4.0)
			fx.shake(2.5, 0.1)
	if t > IMPACT + 0.3 and t < END - 0.15:
		for n in int(delta * 220.0) + 1:
			var i := fx.rng.randi() % SWORDS
			var at: Vector2 = _targets[i] + Vector2(fx.rng.randf_range(-6, 6), -fx.rng.randf() * HEIGHT * 0.8)
			fx.emit(at, Vector2(fx.rng.randf_range(-30, 30), fx.rng.randf_range(-90, -30)), 0.4, GOLD if n % 2 else Color.WHITE, 4.0)


func hit() -> void:
	fx.shake(18.0, 0.5)
	fx.burst(middle, 36, 420.0, 0.7, [Color.WHITE, GOLD, Color("ff6b4a")], 6.0)


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	var texture := fx.art("light_sword")
	var factor := HEIGHT / texture.get_height()
	var fade := 1.0 - part(IMPACT + 0.3, END - 0.1)
	match layer:
		&"floor":
			# Dark scorch so the gold reads on a bright floor.
			if t >= IMPACT:
				c.draw_set_transform(middle, 0.0, Vector2(1.0, 0.5))
				c.draw_circle(Vector2.ZERO, 190.0 * part(IMPACT, IMPACT + 0.1), Color(0.2, 0.08, 0.02, 0.55 * fade))
				c.draw_set_transform(Vector2.ZERO)
		&"floor_glow":
			# Marks where the blades will fall.
			var warn := part(TURN, LAUNCH) * (1.0 - part(IMPACT, IMPACT + 0.1))
			if warn > 0.0:
				for at in heroes:
					BossFx.floor_band(c, at, 30.0 + 26.0 * (1.0 - part(TURN, IMPACT)), 8.0, Color(GOLD, 0.7 * warn), 6.0)
			if t >= IMPACT:
				var wave := ease(part(IMPACT, IMPACT + 0.55), 0.45)
				BossFx.glow(c, middle, 260.0, Color(GOLD, 0.8 * (1.0 - part(IMPACT, IMPACT + 0.5))))
				BossFx.floor_band(c, middle, 40.0 + 460.0 * wave, 54.0, Color(GOLD, 0.95 * (1.0 - wave)), 14.0)
				BossFx.floor_band(c, middle, 20.0 + 300.0 * wave, 24.0, Color(1, 1, 0.9, 0.8 * (1.0 - wave)), 10.0)
				_draw_cracks(c, fade)
		&"back_glow":
			for i in SWORDS:
				var born := part(FIRST + i * APART, FIRST + i * APART + 0.15)
				if born > 0.0 and t < LAUNCH + i * STAGGER:
					var sword := _sword(i)
					BossFx.glow(c, sword["at"], 40.0 * born, Color(GOLD, 0.28))
		&"back":
			# The wings of swords hang behind him.
			for i in SWORDS:
				if t < TURN:
					_draw_sword(c, texture, factor, i)
		&"front":
			for i in SWORDS:
				if t >= TURN:
					_draw_sword(c, texture, factor, i, fade)
			_draw_giant(c, texture, fade)
		&"glow":
			for i in SWORDS:
				var since := t - (FIRST + i * APART)
				if since > 0.0 and since < 0.22:
					var sword := _sword(i)
					var tip: Vector2 = sword["at"] + Vector2.from_angle(sword["turn"] + PI / 2.0) * HEIGHT / 2.0
					BossFx.glint(c, tip, 30.0 * sin(since / 0.22 * PI), Color(1, 0.95, 0.7))
				var go := part(LAUNCH + i * STAGGER, LAUNCH + i * STAGGER + FLIGHT)
				if go > 0.05 and go < 1.0:
					var sword := _sword(i)
					var back := -Vector2.from_angle(sword["turn"] + PI / 2.0)
					var side := back.orthogonal() * 9.0
					var head: Vector2 = sword["at"]
					c.draw_polygon(PackedVector2Array([head + side, head + back * 190.0 * go, head - side]),
						PackedColorArray([Color(GOLD, 0.8), Color(GOLD, 0.0), Color(GOLD, 0.8)]))
				var down := t - (LAUNCH + i * STAGGER + FLIGHT)
				if down > 0.0 and down < 0.16:
					BossFx.glint(c, _targets[i], 34.0 * (1.0 - down / 0.16), Color(1, 0.9, 0.6))
					BossFx.glow(c, _targets[i], 55.0, Color(GOLD, 1.0 - down / 0.16))
			var charge := part(LAUNCH + 0.05, IMPACT)
			if charge > 0.0 and t < IMPACT + 0.5:
				var tip := _giant_tip()
				var strength := (1.0 - part(IMPACT + 0.1, IMPACT + 0.5)) * charge
				BossFx.glow(c, tip + Vector2(0, -GIANT * 0.5), GIANT * 0.55, Color(GOLD, 0.55 * strength))
				if t < IMPACT:
					BossFx.glint(c, tip + Vector2(0, -GIANT * 0.72), 70.0 * sin(part(1.45, 1.75) * PI), Color(1, 0.95, 0.7))
		&"top":
			if t >= IMPACT:
				_draw_feathers(c)


func _draw_sword(c: CanvasItem, texture: Texture2D, factor: float, i: int, fade: float = 1.0) -> void:
	var born := part(FIRST + i * APART, FIRST + i * APART + 0.15)
	if born <= 0.0 or fade <= 0.0:
		return
	var sword := _sword(i)
	var grow := factor * (0.4 + 0.6 * ease(born, 0.4) + 0.25 * sin(born * PI))
	if sword["stuck"]:
		BossFx.sprite(c, texture, sword["at"], Vector2.ONE * factor, sword["turn"], Color(1, 1, 1, fade), Vector2(0.5, 1.0), SUNK)
	else:
		BossFx.sprite(c, texture, sword["at"], Vector2.ONE * grow, sword["turn"])


func _giant_tip() -> Vector2:
	var hang := middle + Vector2(0, -250.0 - 26.0 * part(1.5, 1.75))
	var fall := part(1.76, IMPACT)
	return hang.lerp(middle + Vector2(0, 14), fall * fall * fall)


func _draw_giant(c: CanvasItem, texture: Texture2D, fade: float) -> void:
	var born := part(1.4, 1.6)
	if born <= 0.0 or fade <= 0.0:
		return
	var factor := GIANT / texture.get_height()
	var shown := SUNK + 0.04 if t >= IMPACT else 1.0
	BossFx.sprite(c, texture, _giant_tip(), Vector2(factor * (0.2 + 0.8 * ease(born, 0.4)), factor), 0.0,
		Color(1, 1, 1, born * fade), Vector2(0.5, 1.0), shown)


func _draw_cracks(c: CanvasItem, fade: float) -> void:
	var reach := part(IMPACT, IMPACT + 0.14)
	for path in _cracks:
		for k in path.size() - 1:
			if float(k) / (path.size() - 1) > reach:
				break
			var side := 14.0 - k * 1.5
			for n in 6:
				var at := path[k].lerp(path[k + 1], n / 6.0)
				BossFx.block(c, at, side, Color(1.0, 0.6, 0.15, 0.85 * fade))
				BossFx.block(c, at, maxf(side - 8.0, 2.0), Color(1.0, 1.0, 0.8, fade))


func _draw_feathers(c: CanvasItem) -> void:
	var texture := fx.art("feather")
	var since := t - IMPACT
	for i in FEATHERS:
		var turn := -PI * BossFx.pick(i, 11)
		var speed := 180.0 + 300.0 * BossFx.pick(i, 12)
		var drag := 1.0 - exp(-since * 4.0)
		var at := middle + Vector2.from_angle(turn) * speed * drag / 4.0 * 1.8 + Vector2(24.0 * sin(since * 7.0 + i), 120.0 * since * since)
		var tone := Color(1, 1, 1) if i % 3 else Color(1.0, 0.25, 0.22)
		tone.a = 1.0 - part(END - 0.35, END)
		BossFx.sprite(c, texture, at, Vector2.ONE * (2.0 if i % 3 else 1.5), sin(since * 6.0 + i * 2.0), tone)
