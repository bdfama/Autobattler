class_name BossEmpressExtra
extends BossExtraAct
## The Moth Empress: Kaleidoscope (the element at your Mult turns into the next), Toxic Bloom
## (flowers burst on the poisoned) and Metamorphosis (a cocoon of butterflies bursts into wings).

## The order in which Kaleidoscope turns.
const CYCLE: Array[int] = [CardData.Element.FIRE, CardData.Element.WATER, CardData.Element.EARTH,
	CardData.Element.LIGHTNING, CardData.Element.LIGHT, CardData.Element.DARK]
const PETAL := Color("6fe34a")
const LEAF := Color("2f7a24")
const COCOON := 54

var _icon_at: Vector2


func ready_up() -> void:
	_icon_at = fx.mult_point() + Vector2(140, 100)


func step(delta: float) -> void:
	if kind == &"kaleidoscope" and t < impact and fx.rng.randf() < delta * 50.0:
		var way := Vector2.from_angle(fx.rng.randf() * TAU)
		fx.emit(_icon_at + way * 90.0, -way * 110.0, 0.5, BossEmpressAct.COLORS[fx.rng.randi() % 6], 6.0)


func hit() -> void:
	match kind:
		&"kaleidoscope":
			fx.shake(9.0, 0.3)
			fx.burst(_icon_at, 30, 340.0, 0.45, BossEmpressAct.COLORS, 6.0)
		&"toxic_bloom":
			fx.shake(12.0, 0.35)
			if not nothing:
				for at in marks:
					fx.burst(at, 16, 300.0, 0.45, [PETAL, Color("d6ff8a"), Color("ffe95c")], 8.0, 200.0)
		&"metamorphosis":
			fx.shake(14.0, 0.4)
			fx.burst(boss, 44, 460.0, 0.5, BossEmpressAct.COLORS, 8.0, 0.0)


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	match kind:
		&"kaleidoscope":
			_draw_kaleidoscope(layer, c)
		&"toxic_bloom":
			_draw_bloom(layer, c)
		&"metamorphosis":
			_draw_change(layer, c)


func _butterfly(c: CanvasItem, at: Vector2, i: int, scale: float, alpha: float) -> void:
	var sheet := fx.art("butterfly")
	var frame := Vector2(sheet.get_width() / float(ArenaLife.BUTTERFLY_COLORS), sheet.get_height())
	var half := frame * scale / 2.0
	half.x *= lerpf(0.25, 1.0, absf(cos(t * 18.0 + i * 1.3)))
	c.draw_texture_rect_region(sheet, Rect2((at - half).snapped(Vector2(2, 2)), half * 2.0),
		Rect2(Vector2(frame.x * (i % ArenaLife.BUTTERFLY_COLORS), 0), frame),
		Color(BossEmpressAct.COLORS[i % 6].lightened(0.35), alpha))


func _draw_kaleidoscope(layer: StringName, c: CanvasItem) -> void:
	var element: int = event.get("element", CardData.Element.NEUTRAL)
	var born := part(0.05, 0.25)
	var left := fade()
	var turns := ease(part(0.2, impact), 1.8)
	if layer == &"front":
		for i in 10:
			var a := TAU * i / 10.0 + t * 3.0
			var radius := 130.0 - 40.0 * turns + 150.0 * part(impact, end)
			_butterfly(c, _icon_at + Vector2(cos(a), sin(a) * 0.8) * radius, i, 2.0, born * left)
	if nothing or element == CardData.Element.NEUTRAL:
		return
	match layer:
		&"back":
			# Prism shards, mirrored like in a kaleidoscope.
			for i in 12:
				var a := TAU * i / 12.0 + t * (1.5 + 4.0 * turns)
				var reach := 105.0 + 30.0 * sin(t * 7.0 + i % 2)
				var tone: Color = BossEmpressAct.COLORS[(i + int(t * 12.0)) % 6]
				c.draw_colored_polygon(PackedVector2Array([_icon_at + Vector2.from_angle(a - 0.24) * reach * born,
					_icon_at, _icon_at + Vector2.from_angle(a + 0.02) * reach * born * 0.7]), Color(tone, 0.75 * left))
		&"glow":
			BossFx.glow(c, _icon_at, 110.0, Color(BossEmpressAct.COLORS[int(t * 16.0) % 6], 0.55 * born * left))
		&"top":
			# It spins on its axis: after the last half turn it is the new one.
			var spin := turns * PI * 5.0
			var shown := element
			if t < impact - 0.12:
				shown = CYCLE[posmod(CYCLE.find(element) - 1, CYCLE.size())]
			var squeeze := maxf(absf(cos(spin)), 0.12) if t < impact else 1.0
			var side := 96.0 * ease(born, 0.4) * (1.0 + 0.3 * sin(part(impact, impact + 0.25) * PI))
			draw_element(c, shown, _icon_at, side, Color(1, 1, 1, born * left), squeeze)


func _draw_bloom(layer: StringName, c: CanvasItem) -> void:
	if nothing:
		if layer == &"front":
			for i in 16:
				var at := boss + Vector2((BossFx.pick(i, 1) - 0.5) * 260.0, -120.0 + fposmod(t * 90.0 + BossFx.pick(i, 2) * 180.0, 180.0))
				BossFx.block(c, at, 10.0, Color(PETAL, fade() * part(0.1, 0.4)))
		return
	var grow := ease(part(0.15, impact - 0.1), 0.6)
	var burst := ease(part(impact, end), 0.4)
	match layer:
		&"floor_glow":
			for foot in mark_feet:
				BossFx.floor_band(c, foot, 60.0 * grow, 16.0, Color(PETAL, 0.6 * fade()), 8.0)
		&"front":
			for i in marks.size():
				var middle_at := marks[i] + Vector2(0, -6)
				var swell := 1.0 + 0.25 * sin(t * 30.0) * part(impact - 0.3, impact)
				var left := 1.0 - part(impact + 0.15, end)
				for k in 5:
					var way := Vector2.from_angle(TAU * k / 5.0 - PI / 2.0 + t * 0.9 + i)
					var side := way.orthogonal()
					var far := 34.0 * grow * swell + 60.0 * burst
					# A petal: thin at the heart, round at the tip, with a dark edge.
					for step_at: Array in [[0.45, 10.0], [0.72, 17.0], [1.0, 14.0]]:
						var at := middle_at + way * far * float(step_at[0])
						var wide: float = float(step_at[1]) * grow
						BossFx.block(c, at, wide + 6.0, Color(LEAF, left))
						BossFx.block(c, at, wide, Color(PETAL, left))
					BossFx.block(c, middle_at + way * far * 0.8 + side * 3.0, 6.0 * grow, Color(PETAL.lightened(0.55), left))
				BossFx.block(c, middle_at, 20.0 * grow * swell, Color("8a5a10", left))
				BossFx.block(c, middle_at, 12.0 * grow * swell, Color("ffe95c", left))
		&"glow":
			for at in marks:
				BossFx.glow(c, at, 70.0, Color(0.45, 1.0, 0.25, 0.45 * grow * fade()))
		&"top":
			var frames: SpriteFrames = BattleFx.COMBO_FRAMES["plague"]
			var index := int((t - impact) * 20.0)
			if t >= impact and index < frames.get_frame_count(&"default"):
				for at in marks:
					BossFx.sprite(c, frames.get_frame_texture(&"default", index), at, Vector2.ONE * 1.6, 0.0, Color(1, 1, 1, 0.8))


func _draw_change(layer: StringName, c: CanvasItem) -> void:
	var gather := ease(part(0.05, impact - 0.1), 0.6)
	var burst := ease(part(impact, end), 0.4)
	var left := fade()
	match layer:
		&"back":
			var open := part(impact - 0.02, impact + 0.2)
			if open > 0.0:
				var texture := fx.art("moth_wings")
				var factor := 640.0 / texture.get_width()
				var spread := ease(open, 0.4) + 0.14 * sin(open * PI)
				BossFx.sprite(c, texture, boss + Vector2(0, -34), Vector2(factor * spread, factor), 0.0, Color(1, 1, 1, 1.0 - part(end - 0.2, end)))
		&"front":
			# An egg of butterflies round her, tighter and tighter, then thrown apart.
			for i in COCOON:
				var up := (i + 0.5) / COCOON * 2.0 - 1.0
				var wide := sqrt(1.0 - up * up)
				var a := i * 2.39996 + t * (5.0 + 5.0 * gather)
				var spot := Vector2(cos(a) * wide * 78.0, up * 100.0)
				spot *= lerpf(2.8, 1.0, gather) + 3.2 * burst
				_butterfly(c, boss + Vector2(0, -16) + spot, i, 2.0 if sin(a) > 0.0 else 1.5, part(0.05, 0.3) * left)
		&"glow":
			BossFx.glow(c, boss, 140.0 + 100.0 * burst, Color(1.0, 0.9, 1.0, 0.75 * gather * (1.0 - burst)))
