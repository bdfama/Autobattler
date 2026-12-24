class_name BossQueenExtra
extends BossExtraAct
## The Hollow Queen: Silent Bell (a ghost fist takes an element and chains it), Cold Grip (a hand
## closes round one hero) and Last Toll (the closed hands slam one after another).

const VIOLET := Color("b06aff")
const ICE := Color("a9e4ff")
const SEAL_AT := Vector2(470, 300)
const ICON := 112.0

var closed_hands: int = 0
## Where the sealed element ends up: beside the Mult.
var seal_to: Vector2
var _slams: Array[float] = []
var _spots: Array[Vector2] = []


func ready_up() -> void:
	if kind != &"last_toll":
		return
	var count := 0 if nothing else clampi(closed_hands, 1, 6)
	for i in count:
		_slams.append(impact if count == 1 else lerpf(0.45, impact, i / float(count - 1)))
		# On the heroes in turn; more hands than heroes land beside them.
		var side := 0.0 if i < mark_feet.size() else (46.0 if i % 2 else -46.0)
		_spots.append(mark_feet[i % mark_feet.size()] + Vector2(side, 4))


func step(delta: float) -> void:
	for i in _slams.size():
		if passed(_slams[i] - 0.001):
			fx.shake(9.0 + i, 0.2)
			fx.burst(_spots[i], 9, 260.0, 0.35, [VIOLET, Color.WHITE], 6.0)
	if kind == &"cold_grip" and t > 0.3 and fx.rng.randf() < delta * 50.0:
		fx.emit(marks[0] + Vector2(fx.rng.randf_range(-50, 50), fx.rng.randf_range(-60, 30)), Vector2(0, 40), 0.5, ICE, 4.0)


func hit() -> void:
	match kind:
		&"seal_element":
			fx.shake(11.0, 0.35)
			fx.burst(SEAL_AT, 24, 320.0, 0.45, [VIOLET, Color.WHITE], 6.0)
		&"cold_grip":
			fx.shake(13.0, 0.35)
			fx.burst(marks[0], 28, 300.0, 0.45, [ICE, Color.WHITE, VIOLET], 8.0)


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	match kind:
		&"seal_element":
			_draw_seal(layer, c)
		&"cold_grip":
			_draw_grip(layer, c)
		&"last_toll":
			_draw_toll(layer, c)


func _hand(c: CanvasItem, clenched: bool, at: Vector2, high: float, tone: Color, turn: float = 0.0, shown: float = 1.0) -> void:
	var texture := fx.art("ghost_fist" if clenched else "ghost_hand")
	BossFx.sprite(c, texture, at, Vector2.ONE * high / texture.get_height(), turn, tone, Vector2(0.5, 1.0), shown)


func _draw_seal(layer: StringName, c: CanvasItem) -> void:
	var element: int = event.get("element", CardData.Element.NEUTRAL)
	if nothing or element == CardData.Element.NEUTRAL:
		if layer == &"front":
			_hand(c, false, SEAL_AT + Vector2(0, 110), 220.0, Color(1, 1, 1, fade()), 0.2 * sin(t * 12.0), ease(part(0.1, 0.5), 0.4))
		return
	var born := part(0.05, 0.25)
	var away := ease(part(impact + 0.1, end - 0.05), -2.0)
	var at := SEAL_AT.lerp(seal_to, away)
	var size := ICON * (0.4 + 0.6 * ease(born, 0.4)) * (1.0 - 0.7 * away)
	var grey := part(impact - 0.02, impact + 0.05)
	var left := 1.0 - part(end - 0.08, end)
	match layer:
		&"back_glow":
			BossFx.glow(c, at, size * 1.3, Color(UiKit.element_color(element as CardData.Element), 0.7 * born * (1.0 - grey)))
			BossFx.glow(c, at, size * 1.5, Color(VIOLET, 0.6 * grey * left))
		&"front":
			# The fist comes from below and takes hold of it.
			var reach := ease(part(0.2, 0.55), 0.4)
			_hand(c, t >= 0.55, at + Vector2(0, lerpf(300.0, size * 1.15, reach)), size * 1.9, Color(1, 1, 1, born * left))
			draw_element(c, element, at, size, Color(1, 1, 1, born * left).lerp(Color(0.4, 0.4, 0.45, left), grey))
		&"top":
			# Two chains of blocks across it.
			for chain in 2:
				var grow := part(0.55 + chain * 0.18, 0.75 + chain * 0.18)
				var way := Vector2(1.0, 0.72 if chain == 0 else -0.72).normalized()
				for k in int(14 * grow):
					var spot := at + way * (k - 6.5) * size * 0.11
					var side := size * (0.17 if k % 2 else 0.12)
					BossFx.block(c, spot, side, Color(0.1, 0.03, 0.18, left))
					BossFx.block(c, spot, side * 0.62, Color(VIOLET.lightened(0.2 * (k % 2)), left))
			if t >= impact:
				_draw_lock(c, at + Vector2(0, size * 0.05), size * 0.42, left)


static func _draw_lock(c: CanvasItem, at: Vector2, side: float, alpha: float) -> void:
	var dark := Color(0.08, 0.04, 0.12, alpha)
	c.draw_rect(Rect2(at + Vector2(-side * 0.36, -side * 0.62), Vector2(side * 0.72, side * 0.62)), dark, false, side * 0.2)
	c.draw_rect(Rect2(at + Vector2(-side * 0.55, -side * 0.12), Vector2(side * 1.1, side * 0.8)), dark)
	c.draw_rect(Rect2(at + Vector2(-side * 0.45, -side * 0.02), Vector2(side * 0.9, side * 0.6)), Color(VIOLET.lightened(0.35), alpha))
	c.draw_rect(Rect2(at + Vector2(-side * 0.09, side * 0.12), Vector2(side * 0.18, side * 0.3)), dark)


func _draw_grip(layer: StringName, c: CanvasItem) -> void:
	var at := marks[0]
	var foot := mark_feet[0]
	var rise := ease(part(0.2, 0.75), 0.4)
	var shut := t >= impact - 0.1
	var high := 230.0 if not shut else 190.0 + 20.0 * sin(part(impact, impact + 0.25) * PI)
	var cold := Color(0.75, 0.92, 1.0, fade())
	match layer:
		&"floor_glow":
			BossFx.floor_band(c, foot, 40.0 + 40.0 * (1.0 - part(0.2, impact)), 16.0, Color(ICE, 0.7 * part(0.15, 0.4) * fade()), 8.0)
		&"back":
			if not shut:
				_hand(c, false, foot + Vector2(0, 26), high, cold, 0.06 * sin(t * 24.0), rise)
		&"front":
			if shut:
				_hand(c, true, foot + Vector2(0, 34), high, Color(cold, 0.85 * fade()), 0.0)
			# Ice creeping up the hero.
			var ice := part(impact, impact + 0.12) * fade()
			for i in 9:
				var spot := foot + Vector2((i - 4) * 13.0, -4.0 - 16.0 * BossFx.pick(i, 3))
				c.draw_colored_polygon(PackedVector2Array([spot + Vector2(-9, 8), spot + Vector2(0, -18.0 - 22.0 * BossFx.pick(i, 4)), spot + Vector2(9, 8)]),
					Color(ICE.lightened(0.25 * (i % 2)), 0.9 * ice))
		&"glow":
			BossFx.glow(c, at, 120.0, Color(0.5, 0.75, 1.0, 0.6 * part(0.4, impact) * fade()))


func _draw_toll(layer: StringName, c: CanvasItem) -> void:
	if nothing:
		if layer == &"front":
			for i in 6:
				_hand(c, false, boss + Vector2((i - 2.5) * 78.0, 70.0 - 20.0 * absf(i - 2.5)), 110.0,
					Color(1, 1, 1, 0.9 * fade()), 0.25 * sin(t * 9.0 + i), ease(part(0.1 + i * 0.05, 0.5 + i * 0.05), 0.4))
		return
	for i in _slams.size():
		var at: float = _slams[i]
		var since := t - at
		var spot := _spots[i]
		if layer == &"floor_glow" and since > 0.0:
			var wave := ease(clampf(since / 0.35, 0.0, 1.0), 0.45)
			BossFx.floor_band(c, spot, 24.0 + 120.0 * wave, 20.0, Color(VIOLET, 0.95 * (1.0 - wave)), 10.0)
		elif layer == &"front" and since > -0.3:
			var drop := clampf((since + 0.12) / 0.12, 0.0, 1.0)
			var hang := clampf((since + 0.3) / 0.12, 0.0, 1.0)
			var high := 150.0 * (1.0 + 0.2 * sin(clampf(since / 0.2, 0.0, 1.0) * PI))
			_hand(c, true, spot + Vector2(0, lerpf(-190.0, 14.0, drop * drop * drop)), high, Color(1, 1, 1, hang * fade()))
		elif layer == &"glow" and since > 0.0 and since < 0.25:
			BossFx.glow(c, spot + Vector2(0, -30), 100.0, Color(VIOLET, 1.0 - since / 0.25))
			BossFx.glint(c, spot + Vector2(0, -20), 56.0 * (1.0 - since / 0.25), Color(0.9, 0.8, 1.0))
