class_name OwnSkillMarks
extends Node
## What your own skills leave on the field, read from the sim every frame (sync()): the Dragon Banner with its
## 3x3, the Mirror Moon around You while it waits, the halo of Sun or Moon Form, the lines of Come at Me, the
## ring under who can't die, and the HP an Abyssal Oath would cost. `returned()` is the flash of a mirrored skill.
## DUMMY drawings, on their own clock.

const SUN := &"lone_wolf_light"
const MOON := &"lone_wolf_dark"
const SILVER := Color("cfe6ff")
const RED := Color("ff5a3c")
const BEAM_SECONDS := 0.55

var sim: BattleSim
var banner_cell := BattleSim.NOWHERE
var banner_cells: Array[Vector2i] = []
var mirror: bool = false
## The card of the form You are in, &"" for none.
var form: StringName = &""
var taunting: bool = false
## Who can't die now (unit ids).
var undying: Array[String] = []
## HP of the Player the aimed or hovered Abyssal Oath costs.
var pay: int = 0
var _board: BoardView
var _figure: PlayerPortrait
var _tokens: Dictionary
var _floor := Node2D.new() ## Under the units.
var _back := Node2D.new() ## Behind your figure.
var _top := Node2D.new()
var _pay_note: Label
var _time: float = 0.0
var _beams: Array[Dictionary] = [] ## {"to", "t"}
var _since: Dictionary = {} ## What began when, for the entrance: name -> time.


func setup(board: BoardView, figure: PlayerPortrait, tokens: Dictionary) -> OwnSkillMarks:
	name = "OwnSkillMarks"
	_board = board
	_figure = figure
	_tokens = tokens
	_floor.name = "OwnSkillFloor"
	board.add_floor(_floor)
	_back.name = "OwnSkillBack"
	figure.add_sibling(_back)
	figure.get_parent().move_child(_back, figure.get_index())
	_top.name = "OwnSkillTop"
	_top.z_index = 4
	figure.get_parent().add_child(_top)
	for node: Node2D in [_floor, _back, _top]:
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.draw.connect(_draw_floor)
	_back.draw.connect(_draw_back)
	_top.draw.connect(_draw_top)
	_pay_note = UiKit.heading("", 24, Color("ff8a94"))
	_pay_note.name = "PayNote"
	_pay_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pay_note.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_pay_note.add_theme_constant_override("outline_size", 8)
	_pay_note.visible = false
	_top.add_child(_pay_note)
	return self


## Takes over what holds in the fight now.
func sync() -> void:
	if sim == null:
		return
	var over := sim.finished
	var rules := sim.skill_rules
	if banner_cell != rules.banner_cell:
		_since["banner"] = _time
	banner_cell = rules.banner_cell
	banner_cells = rules.banner_cells
	if rules.is_mirror_up() and not mirror:
		_since["mirror"] = _time
	mirror = rules.is_mirror_up() and not over
	taunting = rules.taunting and not over
	form = &""
	undying.clear()
	if over:
		return
	for card: StringName in [SUN, MOON]:
		if sim.commander.mods.any(func(m: Dictionary) -> bool: return m.get("card", "") == String(card)):
			form = card
	for unit in sim.living(BattleSim.Team.PLAYER) + [sim.commander]:
		if sim.ultimates.undying(sim, unit):
			undying.append(unit.id)


## A mirrored skill goes back to `caster`.
func returned(caster: String) -> void:
	if _tokens.has(caster):
		_beams.append({"to": caster, "t": 0.0})


func show_pay(hp: int) -> void:
	pay = hp
	_pay_note.visible = hp > 0
	if hp > 0:
		_pay_note.text = "Pay %s HP" % UiKit.number(hp)
		_pay_note.reset_size()
		_pay_note.position = Vector2(8, _figure.chest().y - 118.0)


func advance(delta: float) -> void:
	_time += delta
	for beam in _beams:
		beam["t"] += delta
	_beams = _beams.filter(func(b: Dictionary) -> bool: return b["t"] < BEAM_SECONDS)
	if pay > 0:
		_pay_note.modulate.a = 0.86 + 0.14 * sin(_time * 7.0)
	for node: Node2D in [_floor, _back, _top]:
		node.queue_redraw()


## 0..1 since `what` began.
func _entrance(what: String, seconds: float) -> float:
	return clampf((_time - float(_since.get(what, -9.0))) / seconds, 0.0, 1.0)


# ---------------------------------------------------------------- on the floor

func _draw_floor() -> void:
	if banner_cell != BattleSim.NOWHERE:
		_draw_banner()
	if taunting:
		_draw_taunt()
	for id in undying:
		var token: UnitToken = _tokens.get(id)
		if token == null:
			continue
		var at := token.position + token.foot()
		var beat := 0.75 + 0.25 * sin(_time * 5.0)
		_floor.draw_set_transform(at, 0.0, Vector2(1.0, 0.45))
		_floor.draw_circle(Vector2.ZERO, 40.0 * BoardView.CAMERA, Color(UiKit.GOLD, 0.22 * beat))
		_floor.draw_arc(Vector2.ZERO, 40.0 * BoardView.CAMERA, 0.0, TAU, 32, Color("ffe9a0", beat), 4.0)
		_floor.draw_set_transform(Vector2.ZERO)


func _draw_banner() -> void:
	var light := UiKit.element_color(CardData.Element.LIGHT)
	var beat := 0.8 + 0.2 * sin(_time * 2.2)
	var down := _entrance("banner", 0.25)
	draw_cells(_floor, banner_cells, light, 0.2 * beat * down)
	# It stands beside a hero on its cell, and the cloth flies over the heads around it.
	# Drawn around the middle of its cell, at the size of the units.
	var center := BoardView.cell_center(banner_cell)
	var ground := Vector2(-34, -4)
	ground.y -= 220.0 * (1.0 - ease(down, 2.6))
	var top := ground + Vector2(0, -178)
	_floor.draw_set_transform(center + Vector2(-34, -2) * BoardView.CAMERA, 0.0, Vector2(1, 0.45) * BoardView.CAMERA)
	_floor.draw_circle(Vector2.ZERO, 17.0, Color(0, 0, 0, 0.4))
	_floor.draw_set_transform(center, 0.0, Vector2.ONE * BoardView.CAMERA)
	_floor.draw_rect(Rect2(top.x - 4, top.y - 6, 8, 184), UiKit.OUTLINE)
	_floor.draw_rect(Rect2(top.x - 2, top.y - 4, 4, 180), PlateArt.BRASS)
	_floor.draw_circle(top + Vector2(0, -8), 7.0, UiKit.OUTLINE)
	_floor.draw_circle(top + Vector2(0, -8), 4.5, PlateArt.BRASS_LIGHT)
	# The cloth waves in columns of 4 pixels, to the side with the fewest units; a swallowtail with a dragon eye.
	var side := _free_side(center + top * BoardView.CAMERA)
	for column in 15:
		var x := column * 4.0
		var wave := roundf(sin(_time * 4.0 - column * 0.45) * (0.8 + column * 0.22))
		var tall := 58.0 - (maxf(column - 9.0, 0.0) * 4.5 if column > 9 else 0.0)
		var at := top + Vector2(4.0 + x if side > 0 else -8.0 - x, 2.0 + wave)
		var shade := Color("c8352b").lightened(0.12 * sin(_time * 4.0 - column * 0.45))
		_floor.draw_rect(Rect2(at - Vector2(0, 2), Vector2(4, tall + 4)), UiKit.OUTLINE)
		_floor.draw_rect(Rect2(at, Vector2(4, tall)), shade)
		_floor.draw_rect(Rect2(at + Vector2(0, 3), Vector2(4, 3)), Color("ffcf5c"))
		var off := absf(column - 6.0)
		if off <= 4.0:
			_floor.draw_rect(Rect2(at + Vector2(0, 28.0 - (4.0 - off) * 2.6), Vector2(4, 4.0 + (4.0 - off) * 5.2)), Color("ffcf5c"))
			if off <= 0.5:
				_floor.draw_rect(Rect2(at + Vector2(0, 20), Vector2(4, 20)), Color("3a0f12"))
	_floor.draw_set_transform(Vector2.ZERO)


## 1 = right of the pole top, -1 = left: where the cloth hides behind the fewest units.
func _free_side(top: Vector2) -> int:
	var count := {1: 0, -1: 0}
	for token: Variant in _tokens.values():
		if not is_instance_valid(token) or token.modulate.a < 0.5:
			continue
		var body := Rect2(token.position + token.foot() + Vector2(-32, -112) * BoardView.CAMERA, Vector2(64, 112) * BoardView.CAMERA)
		for side: int in count:
			if body.intersects(Rect2(top - Vector2(64.0 if side < 0 else 0.0, 0) * BoardView.CAMERA, Vector2(64, 60) * BoardView.CAMERA)):
				count[side] += 1
	return -1 if count[-1] < count[1] else 1


## These cells of the board, softly filled, with a rim around the whole.
static func draw_cells(on: CanvasItem, cells: Array[Vector2i], color: Color, fill: float) -> void:
	var half := BoardView.CELL_SIZE / 2.0
	var corners: Array[Vector2] = [Vector2(0, -half.y), Vector2(half.x, 0), Vector2(0, half.y), Vector2(-half.x, 0)]
	# The neighbour behind each side of the diamond, from its top corner clockwise.
	var sides: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for cell in cells:
		var center := BoardView.cell_center(cell)
		var diamond := PackedVector2Array()
		for corner in corners:
			diamond.append(center + corner)
		on.draw_colored_polygon(diamond, Color(color, fill))
		for i in 4:
			if not cells.has(cell + sides[i]):
				on.draw_line(diamond[i], diamond[(i + 1) % 4], Color(0, 0, 0, fill * 1.6), 7.0)
				on.draw_line(diamond[i], diamond[(i + 1) % 4], Color(color.lightened(0.3), minf(fill * 3.6, 1.0)), 3.5)


## Chevrons that run from every enemy to You.
func _draw_taunt() -> void:
	var home := _floor.get_global_transform().affine_inverse() * (_figure.get_global_transform() * _figure.feet())
	for unit in sim.living(BattleSim.Team.ENEMY):
		var token: UnitToken = _tokens.get(unit.id)
		if token == null or not sim.skill_rules.draws(unit):
			continue
		var from := token.position + token.foot()
		var way := (home - from).normalized()
		var side := way.orthogonal()
		var length := from.distance_to(home)
		var count := int(length / 34.0)
		for i in count:
			var along := fposmod(i * 34.0 + _time * 70.0, count * 34.0)
			var at := from + way * along
			var alpha := 0.75 * sin(clampf(along / length, 0.0, 1.0) * PI)
			for layer: Array in [[8.0, Color(0, 0, 0, alpha * 0.6)], [4.0, Color(RED, alpha)]]:
				_floor.draw_polyline(PackedVector2Array([at - way * 8.0 + side * 9.0, at + way * 3.0, at - way * 8.0 - side * 9.0]), layer[1], layer[0])


# ---------------------------------------------------------------- around You

func _draw_back() -> void:
	var chest := _back.get_global_transform().affine_inverse() * _figure.chest()
	if undying.has("player"):
		BossFx.glow(_back, chest, 84.0, Color(UiKit.GOLD, 0.5 + 0.12 * sin(_time * 5.0)))
	if form == SUN:
		var gold := UiKit.element_color(CardData.Element.LIGHT)
		BossFx.glow(_back, chest, 118.0, Color(gold, 0.55))
		for i in 12: # Turning rays.
			var way := Vector2.from_angle(TAU * i / 12.0 + _time * 0.35)
			var side := way.orthogonal() * (6.0 if i % 2 == 0 else 4.0)
			var reach := 84.0 if i % 2 == 0 else 70.0
			_back.draw_colored_polygon(PackedVector2Array([chest + way * 44.0 + side, chest + way * reach, chest + way * 44.0 - side]), Color(gold.lightened(0.25), 0.9))
		_back.draw_arc(chest, 42.0, 0.0, TAU, 40, Color(gold.lightened(0.5), 0.95), 5.0)
		_back.draw_circle(chest, 40.0, Color(gold, 0.3))
	elif form == MOON:
		var purple := UiKit.element_color(CardData.Element.DARK)
		BossFx.glow(_back, chest, 124.0, Color(purple, 0.75))
		_back.draw_circle(chest, 56.0, Color("120a22"))
		_back.draw_arc(chest, 56.0, 0.0, TAU, 44, Color(purple.lightened(0.35), 0.95), 5.0)
		crescent_moon(_back, chest, 48.0, Color(purple.lightened(0.55), 0.55))
		for i in 10: # Shadow that drips up.
			var rise := fposmod(_time * 0.5 + BossFx.pick(i, 1), 1.0)
			BossFx.block(_back, chest + Vector2((BossFx.pick(i, 2) - 0.5) * 120.0, 60.0 - rise * 150.0), 6.0, Color(purple, 0.9 * (1.0 - rise)))
	if form != &"" or not mirror:
		return
	BossFx.glow(_back, chest, 100.0, Color(SILVER, 0.35))


func _draw_top() -> void:
	var chest := _top.get_global_transform().affine_inverse() * _figure.chest()
	if mirror:
		var grown := ease(_entrance("mirror", 0.35), 0.4)
		var r := 66.0 * grown
		_top.draw_circle(chest, r, Color(SILVER, 0.12))
		_top.draw_arc(chest, r, 0.0, TAU, 48, Color(UiKit.OUTLINE, 0.6), 7.0)
		_top.draw_arc(chest, r, 0.0, TAU, 48, Color(SILVER, 0.85), 3.0)
		for i in 2: # Light that slides over the glass.
			var a := _time * 1.3 + PI * i
			_top.draw_arc(chest, r - 7.0, a, a + 0.9, 12, Color(1, 1, 1, 0.75), 4.0)
		crescent_moon(_top, chest + Vector2(0, -r - 6.0 + 3.0 * sin(_time * 2.0)), 17.0, Color("f2f7ff"))
	for beam in _beams:
		var token: UnitToken = _tokens.get(beam["to"])
		if token == null:
			continue
		var to := _top.get_global_transform().affine_inverse() * (token.get_global_transform() * (token.size / 2.0))
		var share: float = beam["t"] / BEAM_SECONDS
		var head := chest.lerp(to, clampf(share * 3.0, 0.0, 1.0))
		var alpha := 1.0 - smoothstep(0.35, 1.0, share)
		for layer: Array in [[26.0, 0.3], [12.0, 0.6], [4.0, 1.0]]:
			_top.draw_line(chest, head, Color(SILVER if layer[0] > 5.0 else Color.WHITE, layer[1] * alpha), layer[0])
		BossFx.glow(_top, chest, 110.0, Color(SILVER, alpha))
		if share > 0.33:
			BossFx.glow(_top, to, 120.0, Color(SILVER, alpha))
			crescent_moon(_top, to, 40.0 + 50.0 * share, Color(1, 1, 1, alpha))


## A sickle moon, open to the right.
static func crescent_moon(c: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	if radius < 2.0 or color.a <= 0.0:
		return
	var shape := PackedVector2Array()
	for i in 21: # The outer edge, around the left.
		shape.append(at + Vector2.from_angle(deg_to_rad(lerpf(55.0, 305.0, i / 20.0))) * radius)
	var from := (shape[20] - at)
	var middle := Vector2(radius * 0.42, 0)
	var start := (from - middle).angle()
	var reach := (from - middle).length()
	for i in range(1, 16): # Back along the bite.
		shape.append(at + middle + Vector2.from_angle(lerpf(start, -start - TAU, i / 16.0)) * reach)
	c.draw_colored_polygon(shape, color)
