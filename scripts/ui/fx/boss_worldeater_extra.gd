class_name BossWorldeaterExtra
extends BossExtraAct
## The Worldeater: Tear Out a Page (a page of your book flies into his jaws), Magma Breath (a wide
## stream of fire) and Molten Shell (his crust cracks, chunks fly to everyone).

const PAGE := Vector2(92, 116)
const CRUST := Color("3a1a14")

var page_from: Vector2 = Vector2(640, 640) ## The recipe slot.
var _elements: Array[int] = []
var _mouth: Vector2


func ready_up() -> void:
	# Toward the heroes: his head hangs on that side.
	_mouth = boss + Vector2(signf(middle.x - boss.x) * 34.0, -14.0)
	for recipe in RunState.recipes():
		if recipe.id == event.get("recipe", &""):
			_elements.assign(recipe.order)


func step(_delta: float) -> void:
	match kind:
		&"molten_shell":
			if passed(impact - 0.001):
				for at in marks:
					fx.burst(at, 8, 250.0, 0.4, FIRE, 6.0)
		&"magma_breath":
			if t > 0.45 and t < impact + 0.2:
				var goal := mark_feet[fx.rng.randi() % mark_feet.size()]
				fx.emit(goal + Vector2(fx.rng.randf_range(-40, 40), 0), Vector2(0, fx.rng.randf_range(-150, -60)), 0.4,
					FIRE[fx.rng.randi() % 3], 8.0)


func hit() -> void:
	fx.shake(15.0, 0.4)
	if kind == &"eat_recipe":
		if nothing:
			for at in marks:
				fx.burst(at, 9, 240.0, 0.45, FIRE, 6.0)
		else:
			fx.burst(_mouth, 30, 300.0, 0.5, [Color("f3e6c4"), Color("d9c493"), Color("ffab45")], 8.0, 500.0)


func draw(layer: StringName, c: CanvasItem) -> void:
	super(layer, c)
	match kind:
		&"eat_recipe":
			_draw_page(layer, c)
		&"magma_breath":
			_draw_breath(layer, c)
		&"molten_shell":
			_draw_shell(layer, c)


func _draw_page(layer: StringName, c: CanvasItem) -> void:
	if nothing:
		if layer == &"front":
			for at in marks:
				_draw_jaws(c, at, 130.0)
		return
	var go := part(0.3, impact - 0.03)
	var control := page_from.lerp(_mouth, 0.45) + Vector2(0, -330)
	control.y = maxf(control.y, 120.0)
	var lift := page_from + Vector2(0, -60.0 * part(0.05, 0.3))
	var eased := go * go
	var at := lift.lerp(control, eased).lerp(control.lerp(_mouth, eased), eased)
	var size := part(0.05, 0.3) * (1.35 - 0.75 * eased)
	match layer:
		&"glow":
			if t < impact:
				BossFx.glow(c, at, 110.0 * size, Color(1.0, 0.8, 0.4, 0.7))
				for n in 6:
					var u := maxf(eased - n * 0.04, 0.0)
					BossFx.block(c, lift.lerp(control, u).lerp(control.lerp(_mouth, u), u), 14.0 - n * 2.0,
						Color(1.0, 0.75, 0.3, part(0.3, 0.45) * (1.0 - n * 0.15)))
		&"top":
			if t < impact and size > 0.0:
				_draw_leaf(c, at, size, 0.22 * sin(t * 9.0) + eased * 1.4)
		&"front":
			_draw_jaws(c, _mouth, 250.0)


## A torn page with the four elements of the recipe.
func _draw_leaf(c: CanvasItem, at: Vector2, size: float, turn: float) -> void:
	c.draw_set_transform(at, turn, Vector2.ONE * size)
	var half := PAGE / 2.0
	c.draw_rect(Rect2(-half - Vector2(5, 5), PAGE + Vector2(10, 10)), Color("2a1c14"))
	c.draw_rect(Rect2(-half, PAGE), Color("f3e6c4"))
	for i in 8: # The torn edge.
		c.draw_rect(Rect2(Vector2(-half.x + (i * 12) - 2.0, half.y - (i % 3) * 6.0), Vector2(12, 12)), Color("2a1c14"))
	c.draw_rect(Rect2(-half + Vector2(10, 9), Vector2(PAGE.x - 20, 6)), Color("9a7f58"))
	for i in _elements.size():
		var texture := element_texture(_elements[i])
		var spot := Vector2((i % 2) * 40 - 36, (i / 2) * 40 - 34)
		c.draw_texture_rect(texture, Rect2(spot, Vector2(34, 34)), false)
	c.draw_set_transform(Vector2.ZERO)


func _draw_jaws(c: CanvasItem, mouth: Vector2, wide: float) -> void:
	var born := part(0.45, 0.62)
	var left := fade()
	if born <= 0.0 or left <= 0.0:
		return
	var snap := part(impact - 0.1, impact)
	var gap := lerpf(wide * 0.3, -wide * 0.07, snap * snap)
	for upper: bool in [true, false]:
		var texture := fx.art("jaws_top" if upper else "jaws_bottom")
		BossFx.sprite(c, texture, mouth + Vector2(0, -gap if upper else gap), Vector2.ONE * wide / texture.get_width(), 0.0,
			Color(1, 1, 1, born * left), Vector2(0.5, 1.0 if upper else 0.0))


func _draw_breath(layer: StringName, c: CanvasItem) -> void:
	var reach := part(0.45, impact)
	var stop := part(impact + 0.1, impact + 0.35)
	var front := Vector2.ZERO
	for at in marks:
		front += at
	front /= marks.size()
	match layer:
		&"glow":
			# It draws breath first.
			var charge := part(0.1, 0.45) * (1.0 - part(impact, impact + 0.3))
			BossFx.glow(c, _mouth, 70.0 * charge + 20.0 * sin(t * 30.0) * charge, Color(1.0, 0.6, 0.1, charge))
			BossFx.glow(c, front, 190.0, Color(1.0, 0.4, 0.05, 0.55 * reach * fade()))
		&"front":
			if reach > 0.0 and stop < 1.0:
				# Three passes: a red mantle, orange in it, and a white-hot core near the mouth.
				for pass_at in 3:
					for n in 110:
						var u := fposmod(t * 2.4 + BossFx.pick(n, 1), 1.0)
						if u > reach or u < stop or (pass_at == 2 and u > 0.6):
							continue
						var goal := marks[n % marks.size()] + Vector2((BossFx.pick(n, 2) - 0.5) * 110.0, (BossFx.pick(n, 3) - 0.5) * 60.0)
						var at := _mouth.lerp(goal, u) + Vector2(0, sin(u * 11.0 + n) * 16.0 * u)
						var side: float = (10.0 + 28.0 * u * (0.5 + 0.8 * BossFx.pick(n, 4))) * [1.0, 0.66, 0.34][pass_at]
						var tone: Color = [FIRE[2], FIRE[1], FIRE[0]][pass_at]
						# A plus of two blocks, so it reads as a tongue and not as a tile.
						var spot := at.snapped(Vector2(4, 4))
						var wide := snappedf(side, 4.0) + 4.0
						c.draw_rect(Rect2(spot - Vector2(wide, wide * 0.5) / 2.0, Vector2(wide, wide * 0.5)), tone)
						c.draw_rect(Rect2(spot - Vector2(wide * 0.5, wide) / 2.0, Vector2(wide * 0.5, wide)), tone)
			if t >= impact:
				for i in mark_feet.size():
					for k in 3:
						flame(c, mark_feet[i] + Vector2((k - 1) * 24.0, 8.0 - absf(k - 1) * 6.0), 30.0, 74.0 - 22.0 * absf(k - 1), FIRE, i * 3 + k, fade())


func _draw_shell(layer: StringName, c: CanvasItem) -> void:
	var crack := part(0.1, 0.6)
	var go := part(0.62, impact)
	match layer:
		&"front":
			if t < impact:
				var shiver := Vector2(4.0 * sin(t * 80.0) * crack, 0)
				for i in 7:
					var turn := TAU * i / 7.0 + 0.35
					var at := boss + shiver
					for k in 7:
						if k / 7.0 > crack:
							break
						var bend := turn + (BossFx.pick(i * 9 + k, 2) - 0.5) * 1.5
						at += Vector2(cos(bend), sin(bend) * 0.8) * 12.0
						BossFx.block(c, at, 14.0 - k, CRUST)
						BossFx.block(c, at, 8.0 - k * 0.7, FIRE[0] if k < 3 else FIRE[1])
				for i in marks.size():
					if go > 0.0:
						_draw_chunk(c, boss.lerp(marks[i], go) + Vector2(0, -150.0 * sin(go * PI)), 34.0, i)
				for i in 8: # Loose pieces that fly past.
					if go > 0.0:
						var way := Vector2.from_angle(TAU * i / 8.0)
						_draw_chunk(c, boss + way * 260.0 * go + Vector2(0, -60.0 * sin(go * PI)), 18.0, i + 3)
		&"glow":
			BossFx.glow(c, boss, 90.0 + 60.0 * crack, Color(1.0, 0.45, 0.05, crack * (1.0 - part(impact, impact + 0.35))))
			for i in marks.size():
				if t >= impact:
					BossFx.glow(c, marks[i], 70.0, Color(1.0, 0.5, 0.1, fade()))
		&"top":
			for at in marks:
				BossFx.explosion_frame(c, at + Vector2(0, -10), t - impact, 1.7)


func _draw_chunk(c: CanvasItem, at: Vector2, side: float, salt: int) -> void:
	BossFx.block(c, at, side, CRUST)
	BossFx.block(c, at + Vector2(side * 0.3, -side * 0.3), side * 0.55, CRUST)
	BossFx.block(c, at, side * 0.55, FIRE[1])
	BossFx.block(c, at + Vector2(-2, 2) * (1 + salt % 2), side * 0.25, FIRE[0])
