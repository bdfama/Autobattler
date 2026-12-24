class_name BossWorldeaterAct
extends BossSkillAct
## "Swallow the Sun": a sun rises, huge jaws snap shut on it, darkness, then fire bursts up under
## every hero and streams back to him.

const SUN_AT := Vector2(610, 330)
const SUN_SIZE := 290.0
const JAW_WIDTH := 940.0
const SNAP := 1.52
const SHUT := 1.64
## Where the edges of the shut jaws are, from the sun: the fangs cross each other.
const SHUT_TOP := 100.0
const SHUT_BOTTOM := -153.0
const EYES: Array[Vector2] = [Vector2(-198, -82), Vector2(191, -82)]
const DARK := 1.75 ## The shut head stays in sight this long.
const PILLAR_APART := 0.07
const PILLAR_HEIGHT := 270.0
const ORANGE := Color(1.0, 0.48, 0.08)


func prepare() -> void:
	end = IMPACT + 0.85 + PILLAR_APART * maxi(heroes.size() - 5, 0)


func step(delta: float) -> void:
	if passed(SHUT):
		fx.shake(14.0, 0.3)
		fx.burst(SUN_AT, 40, 560.0, 0.5, [Color("fff2a0"), ORANGE], 8.0)
	for i in heroes.size():
		var at := IMPACT + i * PILLAR_APART
		if passed(at + 0.001):
			fx.shake(9.0, 0.25)
			fx.burst(heroes[i], 10, 300.0, 0.55, [Color("fff2a0"), ORANGE, Color("d8381c")], 6.0)
		# What he drinks flows back.
		if passed(at + 0.2) or passed(at + 0.3):
			for n in 6:
				fx.emit(heroes[i] + Vector2(fx.rng.randf_range(-20, 20), -fx.rng.randf() * 80.0),
					Vector2(fx.rng.randf_range(-160, 160), fx.rng.randf_range(-260, -60)), 0.55,
					Color("ffd060") if n % 2 else Color("ff6a2a"), 8.0, 0.0, true, boss)
	if t < SHUT and fx.rng.randf() < delta * 60.0:
		var at := _sun_at() + Vector2.from_angle(fx.rng.randf() * TAU) * _sun_size() * 0.6
		fx.emit(at, (at - _sun_at()) * 0.5 + Vector2(0, -40), 0.6, ORANGE, 6.0)


func hit() -> void:
	fx.shake(18.0, 0.5)


func _sun_at() -> Vector2:
	return (SUN_AT + Vector2(0, 170)).lerp(SUN_AT, ease(part(0.05, 1.2), 0.4))


func _sun_size() -> float:
	return SUN_SIZE * (0.15 + 0.85 * ease(part(0.05, 1.3), 0.5)) * (1.0 + 0.03 * sin(t * 11.0)) * (1.0 - 0.3 * part(SNAP, SHUT))


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	var heat := part(0.1, 1.2) * (1.0 - part(SNAP + 0.04, SHUT))
	match layer:
		&"front":
			# The sun hangs over the field, in front of everyone.
			if t < SHUT:
				_draw_corona(c)
				var sun := fx.art("sun")
				BossFx.sprite(c, sun, _sun_at(), Vector2.ONE * _sun_size() / sun.get_width(), t * 0.3)
			_draw_jaws(c)
		&"glow":
			if heat > 0.0:
				c.draw_rect(BossFx.SCREEN, Color(ORANGE, 0.13 * heat))
				BossFx.glow(c, _sun_at(), _sun_size() * 1.1, Color(ORANGE, 0.45 * heat))
		&"top":
			var dark := part(DARK, DARK + 0.05) * (1.0 - part(IMPACT - 0.03, IMPACT + 0.02))
			if dark > 0.0:
				c.draw_rect(BossFx.SCREEN, Color(0.04, 0.0, 0.0, 0.94 * dark))
				# Light leaks between the teeth.
				for i in 40:
					var x := -200.0 + i * 10.0
					var high := 6.0 + 14.0 * BossFx.pick(i, 3) * (1.0 - absf(x) / 220.0)
					BossFx.block(c, SUN_AT + Vector2(x + 5, sin(i * 2.4) * 8.0), maxf(high, 4.0), Color(1.0, 0.55, 0.1, dark * (1.0 - absf(x) / 240.0)))
				# His eyes keep burning in the dark.
				for eye in EYES:
					BossFx.glow(c, SUN_AT + eye, 60.0, Color(ORANGE, 0.9 * dark))
					for row in 3:
						BossFx.block(c, SUN_AT + eye + Vector2(signf(eye.x) * (row - 1) * 14.0, (1 - row) * 7.0), 22.0, Color(1.0, 0.62, 0.12, dark))
			if t >= IMPACT:
				_draw_pillars(c)


func _draw_corona(c: CanvasItem) -> void:
	var at := _sun_at()
	var radius := _sun_size() / 2.0
	for i in 14:
		var a := TAU * i / 14.0 + t * 0.8
		var reach := radius * (1.45 + 0.35 * sin(t * 9.0 + i * 2.0))
		var side := Vector2.from_angle(a).orthogonal() * radius * 0.17
		var base := at + Vector2.from_angle(a) * radius * 0.82
		c.draw_polygon(PackedVector2Array([base + side, at + Vector2.from_angle(a) * reach, base - side]),
			PackedColorArray([Color(ORANGE, 0.85), Color(1.0, 0.2, 0.0, 0.0), Color(ORANGE, 0.85)]))
	BossFx.glow(c, at, radius * 2.2, Color(1.0, 0.45, 0.05, 0.7))


func _draw_jaws(c: CanvasItem) -> void:
	var come := ease(part(0.75, 1.15), 0.4)
	var gone := part(IMPACT, IMPACT + 0.13)
	if come <= 0.0 or gone >= 1.0:
		return
	var snap := part(SNAP, SHUT)
	var breathe := 34.0 * part(1.15, SNAP) # Opens wider before the bite.
	if snap >= 1.0: # Nothing to see between the shut teeth.
		c.draw_rect(Rect2(SUN_AT + Vector2(-165, -20), Vector2(330, 190)), Color(0.05, 0.01, 0.01, 1.0 - gone))
	for upper: bool in [false, true]: # The fangs of the upper jaw go in front.
		var texture := fx.art("jaws_top" if upper else "jaws_bottom")
		var factor := JAW_WIDTH / texture.get_width()
		var open := lerpf(-60.0, 205.0, come) - breathe if upper else lerpf(780.0, 440.0, come) + breathe
		var shut := SUN_AT.y + (SHUT_TOP if upper else SHUT_BOTTOM)
		var edge := lerpf(open, shut, snap * snap * snap)
		edge += (-260.0 if upper else 260.0) * gone * gone
		BossFx.sprite(c, texture, Vector2(SUN_AT.x, edge), Vector2.ONE * factor, 0.0, Color(1, 1, 1, 1.0 - gone),
			Vector2(0.5, 1.0 if upper else 0.0))


func _draw_pillars(c: CanvasItem) -> void:
	for i in heroes.size():
		var since := t - IMPACT - i * PILLAR_APART
		if since < 0.0 or since > 0.6:
			continue
		var rise := ease(clampf(since / 0.12, 0.0, 1.0), 0.3)
		var thin := 1.0 - clampf((since - 0.25) / 0.35, 0.0, 1.0)
		var foot := heroes[i] + Vector2(0, 8)
		# Three tongues inside each other, in blocks of 8.
		for layer_at: Array in [[78.0, 1.0, Color(0.85, 0.16, 0.05, 0.8)], [50.0, 0.86, Color(1.0, 0.52, 0.06, 0.9)], [24.0, 0.68, Color(1.0, 0.95, 0.55)]]:
			var height: float = PILLAR_HEIGHT * layer_at[1] * rise
			var rows := int(height / 8.0)
			for row in rows:
				var up := row / float(maxi(rows, 1))
				var wide: float = layer_at[0] * thin * (1.0 - up * up) * (0.8 + 0.4 * BossFx.pick(row + int(t * 20.0) * 3, i))
				wide = snappedf(wide, 4.0)
				var sway := snappedf(9.0 * sin(t * 18.0 - row * 0.6 + i) * up, 4.0)
				c.draw_rect(Rect2(foot + Vector2(sway - wide / 2.0, -8.0 * (row + 1)), Vector2(wide, 8)), layer_at[2])
		BossFx.explosion_frame(c, heroes[i] + Vector2(0, -14), since, 1.8)
