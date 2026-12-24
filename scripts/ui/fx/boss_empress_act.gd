class_name BossEmpressAct
extends BossSkillAct
## "Prism Dust": giant wings of light, rainbow rays over the heroes, a swarm of butterflies and
## glittering dust; then poison on the heroes and a soft heal on her side.

const WING_WIDTH := 640.0
const BUTTERFLIES := 30
const COLORS: Array[Color] = [Color("ff5b6e"), Color("ffa63d"), Color("ffe95c"), Color("6fe37a"), Color("5ab4ff"), Color("c47bff")]
const POISON := Color("7ade3a")
const HEAL := Color("a8ffcc")

var _owed: float = 0.0
var _mates: Array[Vector2] = []


func prepare() -> void:
	for id in fx.enemy_ids():
		_mates.append(fx.feet(id))


func step(delta: float) -> void:
	if t > 0.8 and t < IMPACT + 0.35:
		_owed += delta * 60.0
		while _owed >= 1.0:
			_owed -= 1.0
			var at := middle + Vector2(fx.rng.randf_range(-260, 260), fx.rng.randf_range(-250, -30))
			var n := fx.rng.randi() % COLORS.size()
			fx.emit(at, Vector2(fx.rng.randf_range(-20, 20), fx.rng.randf_range(50, 130)), 1.0, COLORS[n], 4.0 if n % 2 else 6.0)


func hit() -> void:
	fx.shake(13.0, 0.4)
	for at in chests:
		fx.burst(at, 9, 220.0, 0.5, [POISON, Color("d6ff8a")], 6.0, 120.0)


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	match layer:
		&"back":
			_draw_wings(c, 1.0, 0.92)
		&"back_glow":
			_draw_wings(c, 1.07, 0.1)
		&"floor_glow":
			var light := part(0.8, 1.3) * (1.0 - part(IMPACT + 0.2, END))
			for i in COLORS.size():
				BossFx.floor_band(c, middle, 290.0 - i * 20.0, 16.0, Color(COLORS[(i + int(t * 8.0)) % COLORS.size()], 0.3 * light), 10.0)
		&"glow":
			_draw_rays(c)
			if t >= IMPACT:
				_draw_heal(c)
		&"front":
			_draw_swarm(c)
			if t >= IMPACT:
				_draw_puffs(c)


func _draw_wings(c: CanvasItem, grow: float, alpha: float) -> void:
	var open := part(0.1, 0.65)
	if open <= 0.0:
		return
	# Unfolds with a little too much, then two slow beats, and a last one on impact.
	var spread := ease(open, 0.4) + 0.14 * sin(open * PI)
	var beat := 0.0
	if t > 0.7 and t < IMPACT:
		beat = maxf(sin((t - 0.7) / 0.6 * TAU - PI / 2.0) * 0.5 + 0.5, 0.0)
	spread *= 1.0 - 0.34 * beat
	spread *= 1.0 + 0.15 * sin(part(IMPACT, IMPACT + 0.25) * PI)
	var texture := fx.art("moth_wings")
	var factor := WING_WIDTH / texture.get_width() * grow
	var tone := Color(1, 1, 1, alpha * (1.0 - part(END - 0.4, END)))
	BossFx.sprite(c, texture, boss + Vector2(0, -34.0 - 14.0 * beat), Vector2(factor * spread, factor * (0.75 + 0.25 * open)), 0.0, tone)


func _draw_rays(c: CanvasItem) -> void:
	var strength := part(0.7, 1.0) * (1.0 - part(IMPACT + 0.15, IMPACT + 0.6))
	if strength <= 0.0:
		return
	var from := boss + Vector2(0, -30)
	var base := (middle - from).angle()
	for i in COLORS.size():
		var a := base + (i - 2.5) * 0.16 + 0.45 * sin((t - 0.7) * 3.1)
		var far := from.distance_to(middle) + 260.0
		c.draw_polygon(PackedVector2Array([from, from + Vector2.from_angle(a - 0.055) * far, from + Vector2.from_angle(a + 0.055) * far]),
			PackedColorArray([Color(COLORS[i], 0.6 * strength), Color(COLORS[i], 0.11 * strength), Color(COLORS[i], 0.11 * strength)]))


func _draw_swarm(c: CanvasItem) -> void:
	var sheet := fx.art("butterfly")
	var frame := Vector2(sheet.get_width() / float(ArenaLife.BUTTERFLY_COLORS), sheet.get_height())
	for i in BUTTERFLIES:
		var since := t - 0.65 - i * 0.018
		if since <= 0.0:
			continue
		var out := ease(clampf(since / 1.1, 0.0, 1.0), 0.6)
		var a := i * 2.39996 + since * (3.6 - 1.2 * BossFx.pick(i, 2))
		var radius := (40.0 + 270.0 * out) * (0.45 + 0.55 * BossFx.pick(i, 1))
		var at := boss.lerp(middle + Vector2(0, -50), out) + Vector2(cos(a), sin(a) * 0.55) * radius
		at.y += 8.0 * sin(t * 13.0 + i)
		var fade := 1.0 - part(END - 0.45, END)
		var half := frame * 1.25
		half.x *= lerpf(0.25, 1.0, absf(cos(t * 16.0 + i * 1.3)))
		var tone := Color(COLORS[i % COLORS.size()].lightened(0.35), fade)
		c.draw_texture_rect_region(sheet, Rect2((at - half).snapped(Vector2(2, 2)), half * 2.0),
			Rect2(Vector2(frame.x * (i % ArenaLife.BUTTERFLY_COLORS), 0), frame), tone)


## Chunky clouds of poison that swell and drift up on every hero.
func _draw_puffs(c: CanvasItem) -> void:
	var since := t - IMPACT
	var fade := 1.0 - clampf((since - 0.3) / 0.45, 0.0, 1.0)
	for i in chests.size():
		for k in 9:
			var way := Vector2.from_angle(TAU * k / 9.0 + i)
			var at := chests[i] + Vector2(way.x, way.y * 0.6) * (12.0 + 46.0 * ease(minf(since / 0.35, 1.0), 0.4)) + Vector2(0, -36.0 * since)
			var side := (22.0 + 12.0 * BossFx.pick(k, i)) * fade
			var tone := Color(0.22, 0.5, 0.12, 0.85 * fade) if k % 2 else Color(0.42, 0.75, 0.18, 0.85 * fade)
			at = at.snapped(Vector2(4, 4))
			c.draw_rect(Rect2(at - Vector2(side, side * 0.5) / 2.0, Vector2(side, side * 0.5)), tone)
			c.draw_rect(Rect2(at - Vector2(side * 0.5, side) / 2.0, Vector2(side * 0.5, side)), tone)


func _draw_heal(c: CanvasItem) -> void:
	var since := t - IMPACT
	var fade := 1.0 - part(END - 0.35, END)
	for i in _mates.size():
		BossFx.glow(c, _mates[i] + Vector2(0, -40), 80.0, Color(HEAL, 0.5 * fade))
		for k in 5:
			var rise := fposmod(since * 1.3 + BossFx.pick(k, i + 9), 1.0)
			var at := _mates[i] + Vector2((k - 2) * 18.0, -20.0 - rise * 90.0)
			BossFx.glint(c, at, 10.0, Color(HEAL, (1.0 - rise) * fade))
