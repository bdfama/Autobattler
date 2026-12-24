class_name MergeMorph
extends Control
## The transformation behind the merge popup: the two pieces power up in the side margins, dash
## to the middle, fuse behind the panel and the result steps out on the right. It loops. The whole
## picture is a pure function of one clock (`seek`), drawn at half size in a SubViewport and
## shown slightly blurred and darkened.

const CHARGE_END := 1.8
const DASH_END := 2.2
const FUSION_END := 3.0
const REVEAL_END := 4.2
const HOLD_END := 8.4
const LOOP := 9.0
## The body turns white-hot over the end of the charge.
const HEAT_TIME := 0.6

const SCREEN := Vector2(1280, 720)
const CENTER := Vector2(640, 360)
const LEFT := Vector2(150, 380)
const RIGHT := Vector2(1130, 380)
const SOURCE_HEIGHT := 250.0
const RESULT_HEIGHT := 290.0
const GHOSTS := 5
const HEAT_SHADER: Shader = preload("res://scripts/ui/fx/merge_heat.gdshader")
const BLUR_SHADER: Shader = preload("res://scripts/ui/fx/merge_blur.gdshader")

var time: float = 0.0
## The bodies of the two pieces and of the result, each centered on its own origin.
var source_nodes: Array[Node2D] = []
var result_node: Node2D
var _ghosts: Array[Array] = [[], []]
var _cards: Array[CardInstance] = [null, null]
var _colors: Array[Color] = [Color.WHITE, Color.WHITE]
var _viewport: SubViewport
var _back: Node2D
var _bodies: Node2D
var _front: Node2D
var _flash: ColorRect
var _glow: GradientTexture2D


func _init() -> void:
	name = "MergeMorph"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(SCREEN / 2.0)
	_viewport.size_2d_override = Vector2i(SCREEN)
	_viewport.size_2d_override_stretch = true
	_viewport.transparent_bg = true
	_viewport.gui_disable_input = true
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_viewport)
	_back = _layer(_draw_back, true)
	_bodies = Node2D.new()
	_viewport.add_child(_bodies)
	_front = _layer(_draw_front, true)
	_flash = ColorRect.new()
	_flash.size = SCREEN
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.add_child(_flash)
	var picture := TextureRect.new()
	picture.texture = _viewport.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var blur := ShaderMaterial.new()
	blur.shader = BLUR_SHADER
	picture.material = blur
	add_child(picture)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = gradient
	_glow.width = 64
	_glow.height = 64
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)


func _layer(drawer: Callable, additive: bool) -> Node2D:
	var layer := Node2D.new()
	if additive:
		var blend := CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		layer.material = blend
	layer.draw.connect(drawer)
	_viewport.add_child(layer)
	return layer


## `first` stands left and `second` right. Calling again keeps the clock; only what changed is
## made anew.
func setup(first: CardInstance, second: CardInstance, result: CardInstance) -> void:
	var cards: Array[CardInstance] = [first, second]
	if cards != _cards:
		_cards = cards
		for node in _bodies.get_children():
			_bodies.remove_child(node)
			node.queue_free()
		source_nodes.clear()
		result_node = null
		for i in 2:
			_colors[i] = _energy(cards[i].data.element)
			_ghosts[i] = []
			for g in GHOSTS:
				var ghost := _body(cards[i], SOURCE_HEIGHT, "east" if i == 0 else "west")
				_ghosts[i].append(ghost)
			source_nodes.append(_body(cards[i], SOURCE_HEIGHT, "east" if i == 0 else "west"))
	if result_node != null:
		_bodies.remove_child(result_node)
		result_node.queue_free()
	result_node = _body(result, RESULT_HEIGHT, "south", true)
	seek(time)


## The element color at full brightness, so dark elements still glow.
static func _energy(element: CardData.Element) -> Color:
	var color := UiKit.element_color(element)
	color.v = 1.0
	color.s = minf(color.s * 1.1, 0.85)
	return color


# ---------------------------------------------------------------- the bodies

func _body(card: CardInstance, height: float, facing: String, merged: bool = false) -> Node2D:
	var holder := Node2D.new()
	var data := card.data
	var hero := data.kind == CardData.Kind.HERO
	var art: Texture2D = data.unit.art if hero and data.unit != null else null
	if UnitSprite.has_directions(art):
		var sprite := UnitSprite.new().setup(art, facing)
		sprite.factor = 1.0
		sprite.set_look(card.level, UnitSprite.merged_look(card))
		var still := sprite.picture()
		var used := Rect2(Vector2.ZERO, still.get_size())
		var image := still.get_image()
		if image != null:
			used = Rect2(image.get_used_rect())
		var zoom := minf(height / used.size.y, height * 0.92 / used.size.x)
		sprite.scale = Vector2(zoom, zoom)
		sprite.position = -used.get_center() * zoom
		holder.add_child(sprite)
	elif data.is_castable():
		# A spell is the whole card, so two cards become one.
		var view := CardView.new()
		view.textless = true # Too blurred to read.
		view.setup_instance(card, false)
		view.position = -CardView.FULL_SIZE / 2.0
		var frame := Node2D.new()
		frame.scale = Vector2.ONE * height * 1.1 / CardView.FULL_SIZE.y
		frame.add_child(view)
		holder.add_child(frame)
	else:
		var side := height * (0.8 if hero else 0.7)
		var picture := PieceIcon.make_picture(data, side, UnitSprite.merged_look(card), card.level)
		picture.position = Vector2(-side, -side) / 2.0
		for label: Label in picture.find_children("*", "Label", true, false):
			label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
			label.add_theme_constant_override("outline_size", 14)
		holder.add_child(picture)
		var colors: Array[Color] = [_energy(data.element), _energy(data.element)]
		if merged:
			colors = [_colors[0], _colors[1]]
		var rim := Node2D.new()
		rim.name = "Rim"
		rim.draw.connect(_draw_rim.bind(rim, side / 2.0, colors, hero))
		holder.add_child(rim)
	var heat := ShaderMaterial.new()
	heat.shader = HEAT_SHADER
	holder.material = heat
	for child in holder.find_children("*", "CanvasItem", true, false):
		(child as CanvasItem).use_parent_material = true
	_bodies.add_child(holder)
	return holder


## Around a picture without body art: a double ring with turning arcs, in both colors when merged.
func _draw_rim(rim: Node2D, radius: float, colors: Array[Color], round_shape: bool) -> void:
	if not round_shape:
		radius *= 1.3
	rim.draw_arc(Vector2.ZERO, radius + 3, 0, TAU, 64, Color(colors[0], 0.9), 7.0)
	for i in 6:
		var start := time * 1.3 + i * TAU / 6.0
		rim.draw_arc(Vector2.ZERO, radius + 17, start, start + 0.7, 16, colors[i % 2], 9.0)
	rim.draw_arc(Vector2.ZERO, radius - 9, PI * 0.9, PI * 1.6, 32, Color(colors[1].lightened(0.5), 0.7), 5.0)


func _pose(node: Node2D, at: Vector2, zoom: float, alpha: float, heat: float, tint: Color = Color.WHITE) -> void:
	node.visible = alpha > 0.01
	node.position = at
	node.scale = Vector2(zoom, zoom)
	node.modulate = Color(tint, alpha)
	(node.material as ShaderMaterial).set_shader_parameter("heat", heat)
	var rim := node.get_node_or_null("Rim") as Node2D
	if rim != null:
		rim.queue_redraw()


# ---------------------------------------------------------------- the clock

func _ready() -> void:
	size = get_viewport_rect().size
	_sync_running()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_running()


func _sync_running() -> void:
	var running := is_visible_in_tree()
	set_process(running)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if running else SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	seek(time + delta)


## Shows the picture of this moment.
func seek(at: float) -> void:
	time = at
	if result_node == null:
		return
	var t := fposmod(at, LOOP)
	for i in 2:
		var alpha := _source_alpha(t)
		var charge := _charge(t)
		var shake := Vector2(_noise(i * 7 + 1, t * 30.0) - 0.5, _noise(i * 7 + 2, t * 30.0) - 0.5) * 16.0 * charge * charge
		var heat := _ramp(t, CHARGE_END - HEAT_TIME, CHARGE_END) if t < HOLD_END else 0.0
		_pose(source_nodes[i], _source_at(i, t) + shake, 1.0 + 0.06 * charge, alpha, heat)
		for g in GHOSTS:
			var earlier := t - (g + 1) * 0.04
			var ghost_alpha := 0.0
			if t >= CHARGE_END and t < DASH_END + 0.15 and earlier >= CHARGE_END and earlier < DASH_END:
				ghost_alpha = 0.55 * (1.0 - g / float(GHOSTS))
			_pose(_ghosts[i][g], _source_at(i, earlier), 1.06, ghost_alpha, 0.15, _colors[i])

	var out := _ease_out(_ramp(t, FUSION_END, FUSION_END + 0.6))
	var breath := 1.0 + 0.018 * sin(t * 2.4) * _ramp(t, REVEAL_END, REVEAL_END + 0.8)
	_pose(result_node, CENTER.lerp(RIGHT, out), lerpf(0.45, 1.0, out) * breath, _result_alpha(t),
		1.0 - _ramp(t, FUSION_END + 0.6, REVEAL_END))

	# The only flash of the loop.
	_flash.color = Color(1, 0.98, 0.94, 0.45 * _ramp(t, DASH_END - 0.08, DASH_END + 0.08) * (1.0 - _ramp(t, DASH_END + 0.12, FUSION_END - 0.1)))
	_back.queue_redraw()
	_front.queue_redraw()


func _source_at(i: int, t: float) -> Vector2:
	var from := LEFT if i == 0 else RIGHT
	if t >= HOLD_END:
		return from
	return from.lerp(CENTER + Vector2(0, 20), pow(_ramp(t, CHARGE_END, DASH_END), 1.7))


static func _source_alpha(t: float) -> float:
	if t >= HOLD_END:
		return _ramp(t, HOLD_END, LOOP)
	return 1.0 - _ramp(t, DASH_END - 0.05, DASH_END + 0.08)


static func _result_alpha(t: float) -> float:
	if t >= HOLD_END:
		return 1.0 - _ramp(t, HOLD_END, LOOP)
	return _ramp(t, FUSION_END, FUSION_END + 0.12)


## How far the power-up is, 0 to 1.
static func _charge(t: float) -> float:
	return 0.0 if t >= HOLD_END else clampf(t / CHARGE_END, 0.0, 1.0)


static func _ramp(t: float, from: float, to: float) -> float:
	return clampf((t - from) / (to - from), 0.0, 1.0)


static func _ease_out(p: float) -> float:
	return 1.0 - pow(1.0 - p, 3.0)


## A fixed random number 0-1.
static func _hash(n: float) -> float:
	return fposmod(sin(n * 12.9898 + 4.1) * 43758.5453, 1.0)


static func _noise(seed_value: int, x: float) -> float:
	var step := floorf(x)
	return lerpf(_hash(seed_value * 131.0 + step), _hash(seed_value * 131.0 + step + 1.0), x - step)


# ---------------------------------------------------------------- drawing

func _blob(layer: Node2D, at: Vector2, extent: Vector2, color: Color) -> void:
	layer.draw_texture_rect(_glow, Rect2(at - extent, extent * 2.0), false, color)


func _draw_back() -> void:
	var t := fposmod(time, LOOP)
	_draw_rays(t)
	var sources := _source_alpha(t)
	if sources > 0.01:
		var power := 0.45 + 0.55 * _charge(t)
		for i in 2:
			_draw_aura(i * 40, _source_at(i, t), SOURCE_HEIGHT, _colors[i], _colors[i], power, sources)
	var shown := _result_alpha(t)
	if shown > 0.01:
		var settle := _ramp(t, REVEAL_END - 0.4, REVEAL_END + 1.0)
		_draw_aura(90, result_node.position, RESULT_HEIGHT * result_node.scale.x, _colors[0], _colors[1],
			lerpf(1.0, 0.75, settle), shown)
		_draw_helix(t, _ramp(t, FUSION_END, FUSION_END + 0.8) * (shown if t >= HOLD_END else 1.0))


## The burst behind the panel, and dim rays that stay while the result is shown.
func _draw_rays(t: float) -> void:
	var burst := _ramp(t, DASH_END, DASH_END + 0.15) * (1.0 - _ramp(t, FUSION_END, REVEAL_END))
	var calm := 0.0
	if t > FUSION_END:
		calm = _ramp(t, FUSION_END, REVEAL_END) * (1.0 - _ramp(t, HOLD_END, LOOP))
	var strength := maxf(burst * 0.55, calm * 0.11)
	if strength <= 0.005:
		return
	var turn := t * 0.18 + burst * 0.35
	var reach := 300.0 + 700.0 * maxf(_ease_out(_ramp(t, DASH_END, DASH_END + 0.4)), calm)
	for i in 18:
		var angle := turn + i * TAU / 18.0
		var half := 0.04 + 0.055 * _hash(i + 3)
		var color := _colors[i % 2]
		_back.draw_polygon(
			PackedVector2Array([CENTER, CENTER + Vector2.from_angle(angle - half) * reach, CENTER + Vector2.from_angle(angle + half) * reach]),
			PackedColorArray([Color(color, strength), Color(color, strength * 0.25), Color(color, strength * 0.25)]))
	if burst > 0.0:
		_blob(_back, CENTER, Vector2(620, 480) * (0.6 + 0.4 * burst), Color(1.0, 0.95, 0.85, 0.7 * burst))


## A flame-shaped aura: jagged tongues that lick upward, with soft puffs rising inside.
func _draw_aura(seed_value: int, at: Vector2, height: float, outer: Color, inner: Color, power: float, alpha: float) -> void:
	var t := fposmod(time, LOOP)
	_blob(_back, at + Vector2(0, -height * 0.18), Vector2(height * 0.62, height * 0.68), Color(outer, 0.45 * power * alpha))
	_blob(_back, at + Vector2(0, height * 0.22), Vector2(height * 0.62, height * 0.55), Color(inner, 0.45 * power * alpha))
	var layers: Array = [[1.0, Color(outer, 0.34)], [0.82, Color(inner, 0.3)], [0.62, Color(inner.lightened(0.55), 0.22)]]
	for l in layers.size():
		var scale_by: float = layers[l][0] * (0.75 + 0.25 * power)
		var color: Color = layers[l][1]
		color.a *= alpha * (0.5 + 0.5 * power)
		var points := PackedVector2Array()
		for i in 40:
			var angle := i * TAU / 40.0
			var up := maxf(0.0, -sin(angle))
			var reach := 1.0
			if i % 2 == 1:
				reach += (0.08 + 0.4 * _noise(seed_value + l * 50 + i, t * 11.0)) * (0.25 + power)
			reach += up * up * up * (0.3 + 0.35 * _noise(seed_value + l * 50 + i, t * 7.0)) * power
			points.append(at + Vector2(cos(angle) * height * 0.42, sin(angle) * height * 0.55) * reach * scale_by + Vector2(0, height * 0.03))
		_back.draw_colored_polygon(points, color)
	for i in 22:
		var n := seed_value + i
		var phase := fposmod(t * (0.6 + 0.7 * _hash(n)) * (0.6 + power) + _hash(n + 100), 1.0)
		var x := (_hash(n + 200) - 0.5) * height * 0.8 * (1.0 - phase * 0.5) + sin(t * 6.0 + n) * 8.0
		var pos := at + Vector2(x, height * (0.48 - 1.15 * phase))
		var width := (8.0 + 18.0 * _hash(n + 300)) * (1.0 - phase) * (0.5 + power)
		_blob(_back, pos, Vector2(width, width * 2.6), Color(outer if i % 2 == 0 else inner, sin(phase * PI) * 0.75 * power * alpha))


## Both element colors winding around each other in the left margin.
func _draw_helix(t: float, alpha: float) -> void:
	if alpha <= 0.01:
		return
	_blob(_back, LEFT, Vector2(140, 320), Color(_colors[0].lerp(_colors[1], 0.5), 0.18 * alpha))
	for strand in 2:
		var color := _colors[strand]
		for i in 56:
			var p := i / 55.0
			var angle := p * TAU * 1.6 - t * 2.2 + strand * PI
			var depth := 0.5 + 0.5 * cos(angle)
			var taper := sin(p * PI)
			var pos := Vector2(LEFT.x + sin(angle) * (35.0 + 45.0 * taper), 680.0 - p * 620.0)
			var radius := (7.0 + 13.0 * depth) * (0.35 + 0.65 * taper)
			_blob(_back, pos, Vector2(radius, radius), Color(color, (0.3 + 0.55 * depth) * taper * alpha))
	for i in 24:
		var phase := fposmod(t * 0.22 + _hash(i + 700), 1.0)
		var pos := Vector2(LEFT.x + (_hash(i + 800) - 0.5) * 220.0, 680.0 - phase * 620.0)
		_blob(_back, pos, Vector2(5, 9), Color(_colors[i % 2].lightened(0.4), sin(phase * PI) * alpha))


func _draw_front() -> void:
	var t := fposmod(time, LOOP)
	var sources := _source_alpha(t)
	if t < CHARGE_END or t >= HOLD_END:
		for i in 2:
			_draw_sparks(i, t, sources)
			_draw_lightning(i, t)
	if t >= CHARGE_END and t < DASH_END + 0.2:
		_draw_speed_lines(t)
	if t >= DASH_END and t < REVEAL_END:
		for ring in 2:
			var p := _ramp(t, DASH_END + ring * 0.22, DASH_END + 0.75 + ring * 0.3)
			if p > 0.0 and p < 1.0:
				var radius := 180.0 + 620.0 * _ease_out(p)
				var color := _colors[ring]
				_front.draw_arc(CENTER, radius, 0, TAU, 96, Color(color, 0.45 * (1.0 - p)), 60.0 * (1.0 - p) + 8.0)
				_front.draw_arc(CENTER, radius, 0, TAU, 96, Color(color.lightened(0.7), 0.9 * (1.0 - p)), 12.0 * (1.0 - p) + 3.0)


## Sparks sucked into the body while it charges.
func _draw_sparks(i: int, t: float, alpha: float) -> void:
	var charge := _charge(t)
	var at := _source_at(i, t)
	for n in 34:
		var k := i * 100 + n
		var phase := fposmod(t * (1.1 + _hash(k)) + _hash(k + 40), 1.0)
		var dir := Vector2.from_angle(_hash(k + 80) * TAU)
		var far := 210.0 * (1.0 - phase * phase) + 30.0
		var color := _colors[i].lightened(0.45)
		color.a = phase * (0.35 + 0.65 * charge) * alpha
		_front.draw_line(at + dir * far, at + dir * (far + 10.0 + 34.0 * phase), color, 4.0)


## Small arcs jumping over the body near the end of the charge.
func _draw_lightning(i: int, t: float) -> void:
	var strength := _ramp(t, 0.9, CHARGE_END) if t < CHARGE_END else 0.0
	if strength <= 0.0:
		return
	var at := _source_at(i, t)
	var tick := floorf(t * 14.0)
	for bolt in 1 + int(strength * 3.0):
		var k := i * 1000.0 + bolt * 100.0 + tick * 7.0
		var pos := at + Vector2((_hash(k) - 0.5) * 170.0, (_hash(k + 1) - 0.5) * 220.0)
		var dir := Vector2.from_angle(_hash(k + 2) * TAU)
		var points := PackedVector2Array([pos])
		for s in 5:
			pos += dir.rotated((_hash(k + 3 + s) - 0.5) * 2.4) * 22.0
			points.append(pos)
		_front.draw_polyline(points, Color(_colors[i], 0.55 * strength), 11.0)
		_front.draw_polyline(points, Color(1, 1, 1, 0.95 * strength), 3.5)


func _draw_speed_lines(t: float) -> void:
	var alpha := _ramp(t, CHARGE_END, CHARGE_END + 0.08) * (1.0 - _ramp(t, DASH_END, DASH_END + 0.2))
	for i in 2:
		var toward := 1.0 if i == 0 else -1.0
		var head := _source_at(i, t).x
		for n in 22:
			var k := i * 50 + n
			var y := 380.0 + (_hash(k + 11) - 0.5) * 420.0
			var x := head - toward * (30.0 + 220.0 * _hash(k + 12))
			var length := 90.0 + 260.0 * _hash(k + 13)
			var color := _colors[i].lightened(0.1 + 0.5 * _hash(k + 14))
			_front.draw_line(Vector2(x, y), Vector2(x - toward * length, y), Color(color, 0.75 * alpha), 2.0 + 5.0 * _hash(k + 15))
