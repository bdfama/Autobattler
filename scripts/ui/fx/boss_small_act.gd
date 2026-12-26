class_name BossSmallAct
extends BossAct
## The short boss effects that hold nothing: a basic attack (`kind` = the boss) or a moment of
## the boss rule (`kind` = the step of the "boss_rule" event).

const LENGTHS: Dictionary[StringName, float] = {&"first_champion": 0.34, &"worldeater": 0.5, &"hollow_queen": 0.45,
	&"moth_empress": 0.2, &"bite": 0.68, &"choke": 0.65, &"hand_open": 0.65, &"hand_close": 0.65, &"strike": 0.5, &"dizzy": 0.68,
	&"grow": 0.6}
const RED := Color("ff3b3b")
const GREEN := Color("6fe08a")

var kind: StringName
var at: Vector2 ## Middle of the target (basic) or the boss (rule).
var ground: Vector2
var from: Vector2 ## The Mult number.


func start() -> void:
	end = LENGTHS.get(kind, 0.4)
	match kind:
		&"first_champion":
			fx.burst(at, 10, 300.0, 0.3, [Color.WHITE, RED], 4.0)
			fx.shake(4.0, 0.15)
		&"worldeater":
			fx.burst(at, 12, 260.0, 0.45, [Color("fff2a0"), Color("ff7a1a")], 4.0)
			fx.shake(5.0, 0.2)
		&"moth_empress":
			fx.burst(at, 7, 160.0, 0.3, BossEmpressAct.COLORS, 4.0, 60.0)
		&"strike":
			fx.shake(8.0, 0.25)
		&"choke":
			fx.burst(at + Vector2(-20, -40), 14, 240.0, 0.45, [Color("ffd070"), Color("ff8a2a")], 4.0)
			fx.shake(5.0, 0.2)


func step(_delta: float) -> void:
	if kind == &"hand_open" and passed(0.28):
		fx.burst(_hand_spot() + Vector2(0, -60), 24, 320.0, 0.35, [color, Color.WHITE, color.lightened(0.4)], 6.0)
		fx.shake(5.0, 0.2)
	if kind == &"bite" and passed(0.3):
		fx.shake(9.0, 0.25)
		fx.burst(at, 16, 260.0, 0.35, [Color("ffd23f"), Color.WHITE], 6.0)


func _hand_spot() -> Vector2:
	return ground + Vector2(-96, 4)


func draw(layer: StringName, c: CanvasItem) -> void:
	var left := 1.0 - part(end * 0.65, end)
	match kind:
		&"first_champion":
			if layer == &"front":
				_draw_crescent(c, left)
			elif layer == &"glow":
				BossFx.glow(c, at, 70.0, Color(RED, 0.6 * left))
		&"worldeater":
			if layer == &"front":
				BossFx.explosion_frame(c, at + Vector2(0, -8), t, 2.3)
			elif layer == &"glow":
				BossFx.glow(c, at, 100.0, Color(1.0, 0.5, 0.1, 1.0 - part(0.05, 0.35)))
		&"hollow_queen":
			if layer == &"front":
				var texture := fx.art("ghost_fist" if t > 0.18 else "ghost_hand")
				var rise := ease(part(0.0, 0.16), 0.4)
				BossFx.sprite(c, texture, ground + Vector2(0, 14.0 - 24.0 * part(0.16, 0.24)), Vector2.ONE * 96.0 / texture.get_height(),
					lerpf(0.3, -0.25, part(0.14, 0.26)), Color(1, 1, 1, 0.95 * left), Vector2(0.5, 1.0), rise)
			elif layer == &"glow":
				BossFx.glow(c, at, 60.0, Color(0.6, 0.3, 1.0, 0.6 * left))
		&"moth_empress":
			if layer == &"glow":
				BossFx.glow(c, at, 44.0, Color(BossEmpressAct.COLORS[int(t * 40.0) % 6], 0.7 * left))
				BossFx.glint(c, at, 18.0 * sin(part(0.0, end) * PI), Color(1, 1, 1))
		&"bite":
			_draw_bite(layer, c, left)
		&"choke":
			if layer == &"front":
				for i in 18:
					var go := part(i * 0.012, 0.4 + i * 0.012)
					var way := Vector2(-110.0 - 90.0 * BossFx.pick(i, 1), (BossFx.pick(i, 2) - 0.4) * 110.0)
					var side := snappedf((18.0 + 34.0 * go) * (0.6 + 0.6 * BossFx.pick(i, 3)), 4.0)
					if go <= 0.0:
						continue
					# Each puff is a plus of two blocks, so it reads as a cloud.
					var spot := (at + Vector2(-14, -40) + way * ease(go, 0.4)).snapped(Vector2(4, 4))
					var tone := Color(Color("b4aca6") if i % 2 else Color("6c6462"), 0.9 * left)
					c.draw_rect(Rect2(spot - Vector2(side, side * 0.6) / 2.0, Vector2(side, side * 0.6)), tone)
					c.draw_rect(Rect2(spot - Vector2(side * 0.6, side) / 2.0, Vector2(side * 0.6, side)), tone)
		&"hand_open":
			_draw_hand_open(layer, c, left)
		&"hand_close":
			if layer == &"front":
				var texture := fx.art("ghost_fist" if t > 0.24 else "ghost_hand")
				var pop := 1.0 + 0.3 * sin(part(0.24, 0.4) * PI)
				BossFx.sprite(c, texture, _hand_spot(), Vector2.ONE * 130.0 / texture.get_height() * pop, 0.0,
					Color(color.lightened(0.45), left), Vector2(0.5, 1.0), ease(part(0.0, 0.18), 0.4))
			elif layer == &"glow":
				BossFx.glow(c, _hand_spot() + Vector2(0, -60), 90.0, Color(color, 0.7 * left))
				BossFx.glint(c, _hand_spot() + Vector2(0, -80), 34.0 * sin(part(0.24, 0.45) * PI), color.lightened(0.5))
		&"strike":
			if layer == &"front":
				var grow := ease(part(0.0, 0.1), 0.3)
				for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1)]:
					for n in range(-11, 12):
						var u := n / 11.0 * grow
						var side := snappedf(26.0 * (1.0 - absf(n) / 13.0) * left, 2.0)
						BossFx.block(c, at + way * u * 96.0, side, Color(RED, 0.95))
						BossFx.block(c, at + way * u * 96.0, side * 0.45, Color(1, 1, 1))
			elif layer == &"glow":
				BossFx.glow(c, at, 150.0, Color(RED, 0.8 * left))
		&"grow":
			if layer == &"glow":
				var pulse := sin(part(0.0, end) * PI)
				BossFx.glow(c, at, 50.0 + 50.0 * pulse, Color(GREEN, 0.7 * pulse))
				for i in 8:
					var spot := at + Vector2((i - 3.5) * 14.0, 30.0 - 80.0 * part(0.0, end) - 18.0 * BossFx.pick(i, 1))
					BossFx.block(c, spot, 6.0, Color(GREEN.lightened(0.3), left))
		&"dizzy":
			if layer == &"glow":
				for i in 24:
					var a := i * TAU / 24.0 + t * 9.0
					var radius := 58.0 + 26.0 * BossFx.pick(i, 1)
					var spot := from + Vector2(cos(a) * radius * 1.15, sin(a) * radius * 0.6)
					BossFx.block(c, spot, 6.0 if i % 3 else 10.0, Color(BossEmpressAct.COLORS[i % 6], left * part(0.0, 0.1)))
				BossFx.glow(c, from, 90.0, Color(BossEmpressAct.COLORS[int(t * 14.0) % 6], 0.5 * left))


## A wide white-red crescent that sweeps across the target.
func _draw_crescent(c: CanvasItem, left: float) -> void:
	var sweep := ease(part(0.0, 0.1), 0.4)
	var tail := part(0.08, end)
	for n in 26:
		var u := n / 25.0
		if u > sweep or u < tail * 0.8:
			continue
		var a := lerpf(-2.5, 0.9, u)
		var thick := sin(u * PI)
		var spot := at + Vector2(cos(a) * 62.0, sin(a) * 50.0)
		var out := Vector2(cos(a), sin(a))
		BossFx.block(c, spot + out * 8.0 * thick, snappedf(22.0 * thick + 4.0, 2.0), Color(RED, left))
		BossFx.block(c, spot, snappedf(16.0 * thick + 2.0, 2.0), Color(1, 1, 1, left))


## Jaws snap at him while a glowing piece flies from the Mult into his mouth.
func _draw_bite(layer: StringName, c: CanvasItem, left: float) -> void:
	var mouth := at + Vector2(0, -6)
	if layer == &"front":
		var snap := part(0.2, 0.3)
		var gap := lerpf(70.0, -16.0, snap * snap)
		for upper: bool in [true, false]:
			var texture := fx.art("jaws_top" if upper else "jaws_bottom")
			BossFx.sprite(c, texture, mouth + Vector2(0, -gap if upper else gap), Vector2.ONE * 190.0 / texture.get_width(), 0.0,
				Color(1, 1, 1, left * part(0.0, 0.08)), Vector2(0.5, 1.0 if upper else 0.0))
	elif layer == &"glow" and t < 0.32:
		var control := from.lerp(mouth, 0.5) + Vector2(0, -130)
		for n in 9:
			var u := ease(part(0.0, 0.3), -1.6) - n * 0.035
			if u < 0.0:
				continue
			var spot := from.lerp(control, u).lerp(control.lerp(mouth, u), u)
			BossFx.block(c, spot, 18.0 - n * 1.6, Color(1.0, 0.82, 0.25, 1.0 - n * 0.1))
			if n == 0:
				BossFx.glow(c, spot, 46.0, Color(1.0, 0.8, 0.2, 0.9))
				BossFx.glint(c, spot, 18.0, Color(1, 0.95, 0.7))


## A ghost hand by her opens and bursts into shards of the element.
func _draw_hand_open(layer: StringName, c: CanvasItem, left: float) -> void:
	var spot := _hand_spot()
	if layer == &"front" and t < 0.28:
		var texture := fx.art("ghost_fist" if t < 0.2 else "ghost_hand")
		var shiver := Vector2(3.0 * sin(t * 90.0), 0) * part(0.1, 0.28)
		BossFx.sprite(c, texture, spot + shiver, Vector2.ONE * 130.0 / texture.get_height(), 0.0,
			Color(color.lightened(0.45), 1.0), Vector2(0.5, 1.0), ease(part(0.0, 0.14), 0.4))
	elif layer == &"front":
		var go := part(0.28, end)
		for i in 14:
			var way := Vector2.from_angle(TAU * i / 14.0 + BossFx.pick(i, 1))
			var tip := spot + Vector2(0, -62) + way * (16.0 + 100.0 * ease(go, 0.4) * (0.6 + 0.7 * BossFx.pick(i, 2)))
			var side := way.orthogonal() * 8.0 * (1.0 - go)
			if go < 0.98:
				c.draw_colored_polygon(PackedVector2Array([tip + way * 20.0 * (1.0 - go), tip + side, tip - side]), Color(color.lightened(0.25), left))
	elif layer == &"glow":
		BossFx.glow(c, spot + Vector2(0, -60), 90.0, Color(color, 0.7 * left))
