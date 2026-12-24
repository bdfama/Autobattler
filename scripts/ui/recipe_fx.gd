class_name RecipeFx
extends Control
## The picture of a recipe over the board. The patterns are drawn at 320x180 and blown up, so
## they stay pixel art; a recipe without one of its own (a dummy) plays a combo sheet on every
## target. play() frees itself after `finished`; `hit` is when the damage should show.

signal hit
signal finished

const HIT_AT := 0.85
const LENGTH := 2.1
const SMALL := Vector2i(320, 180)
const PATTERNS: Array[StringName] = [&"sun", &"pillar", &"wave", &"spikes", &"ice", &"ring", &"storm", &"beam", &"hole", &"four"]
const SHEETS := "res://art/fx/%s.tres"
## Sheet per SkillComboData.Fx that has its own.
const COMBO_SHEETS: Array[String] = ["magma_eruption", "steam_blast", "bloom_tide", "hellfire", "abyssal_drown", "plague_spores"]
const ELEMENT_SHEETS := {
	CardData.Element.FIRE: "fire_explosion", CardData.Element.WATER: "water_splash",
	CardData.Element.EARTH: "magma_eruption", CardData.Element.LIGHTNING: "steam_blast",
	CardData.Element.LIGHT: "fire_explosion", CardData.Element.DARK: "abyssal_drown",
}
## Where a beam of another element than Light starts: at the figure of You.
const CASTER := Vector2(120, 440)

## Battle speed of the fight; above 1 it all goes faster.
var speed := 1.0
var time := 0.0
var _recipe: RecipeData
var _elements: Array = []
var _colors: Array[Color] = []
var _targets: Array[Vector2] = []
var _middle := Vector2.ZERO
var _canvas: Control
var _shade: ColorRect
var _title: Label
var _hit_done := false
var _over := false


func play(recipe: RecipeData, elements: Array, target_points: Array[Vector2], named: bool = true) -> void:
	_recipe = recipe
	_elements = elements.duplicate() if not elements.is_empty() else recipe.order.duplicate()
	for i in 4:
		_colors.append(UiKit.element_color(_elements[i % _elements.size()]))
	_targets = target_points.duplicate()
	for point in _targets:
		_middle += point / _targets.size()
	if _targets.is_empty():
		_middle = _floor(3.0, 2.0)
	name = "RecipeFx"
	z_index = 50
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280, 720)
	_shade = ColorRect.new()
	_shade.size = size
	_shade.color = Color(0.02, 0.03, 0.07, 0)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	if PATTERNS.has(recipe.fx):
		var view := SubViewport.new()
		view.size = SMALL
		view.transparent_bg = true
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		_canvas = Control.new()
		_canvas.size = Vector2(SMALL)
		_canvas.draw.connect(_draw_pattern)
		view.add_child(_canvas)
		var picture := TextureRect.new()
		picture.name = "Pattern"
		picture.texture = view.get_texture()
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.size = size
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)
	_title = RecipeKit.big_label(recipe.display_name + "!", 66, RulesText.readable(_colors[0]))
	_title.name = "Title"
	_title.position = Vector2(0, 90)
	_title.size = Vector2(1280, 70)
	_title.z_index = 1
	_title.visible = named
	add_child(_title)


func advance(delta: float) -> void:
	if _over or _recipe == null:
		return
	time += delta * maxf(1.0, speed * 0.75)
	var fade := clampf(1.0 - (time - 1.3) / 0.8, 0.0, 1.0)
	_shade.color.a = 0.5 * fade * minf(1.0, time / 0.8)
	_title.modulate.a = fade
	if _canvas != null:
		_canvas.modulate.a = fade
		_canvas.queue_redraw()
	if time >= HIT_AT and not _hit_done:
		_hit_done = true
		Sfx.play("recipe_boom")
		if _canvas == null:
			_play_sheets()
		hit.emit()
	if time >= LENGTH:
		_over = true
		finished.emit()
		queue_free()


func _process(delta: float) -> void:
	advance(minf(delta, 0.05))


## A dummy: its combo's sheet (or one per element) on every target, one element after the other.
func _play_sheets() -> void:
	var sheet := ""
	if _recipe.combo != null and _recipe.combo.fx < COMBO_SHEETS.size():
		sheet = COMBO_SHEETS[_recipe.combo.fx]
	var points: Array[Vector2] = _targets if not _targets.is_empty() else ([_middle] as Array[Vector2])
	for point in points:
		for j in _elements.size():
			var sprite := AnimatedSprite2D.new()
			sprite.sprite_frames = load(SHEETS % (sheet if sheet != "" else ELEMENT_SHEETS[_elements[j]]))
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.position = point + Vector2((j - 1.5) * 22.0, -44.0)
			sprite.scale = Vector2.ONE * (4.0 if not _recipe.hits_all else 2.8)
			sprite.visible = false
			add_child(sprite)
			var tween := sprite.create_tween()
			tween.tween_interval(0.01 + j * 0.12)
			tween.tween_callback(func() -> void:
				sprite.visible = true
				sprite.play(sprite.sprite_frames.get_animation_names()[0]))
			sprite.animation_finished.connect(sprite.hide)


## A point of the board floor, also between cells.
func _floor(x: float, y: float) -> Vector2:
	var zero := BoardView.cell_center(Vector2i.ZERO)
	return zero + (BoardView.cell_center(Vector2i(1, 0)) - zero) * x + (BoardView.cell_center(Vector2i(0, 1)) - zero) * y


func _oval(at: Vector2, a: float, b: float, color: Color) -> void:
	if a < 0.5 or b < 0.5:
		return
	var points := PackedVector2Array()
	for i in 24:
		points.append(at + Vector2(cos(i * TAU / 24.0) * a, sin(i * TAU / 24.0) * b))
	_canvas.draw_colored_polygon(points, color)


func _ring_line(at: Vector2, radius: float, color: Color, width: float) -> void:
	if radius < 1.0:
		return
	var points := PackedVector2Array()
	for i in 33:
		points.append(at + Vector2(cos(i * TAU / 32.0) * radius, sin(i * TAU / 32.0) * radius * 0.5))
	_canvas.draw_polyline(points, color, width)


func _triangle(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	if absf((b - a).cross(c - a)) > 0.5:
		_canvas.draw_colored_polygon(PackedVector2Array([a, b, c]), color)


static func _random(i: int) -> float:
	var v := sin(i * 127.1 + 11.7) * 43758.5
	return v - floorf(v)


func _draw_pattern() -> void:
	var t := time
	var at := _middle / 4.0
	var up := minf(1.0, t / 0.8)
	var colors := _colors
	var white := Color.WHITE
	match _recipe.fx:
		&"sun":
			var sun := Vector2(at.x, at.y - 78.0 + 58.0 * clampf((t - 0.45) / 0.4, 0.0, 1.0))
			var s := 8.0 + 26.0 * up
			for i in 14:
				var a := i / 14.0 * TAU + t
				var length := s * (1.5 + 0.3 * sin(t * 9.0 + i))
				_triangle(sun + Vector2.from_angle(a) * length, sun + Vector2.from_angle(a + 0.2) * s,
						sun + Vector2.from_angle(a - 0.2) * s, colors[i % 4])
			_oval(sun, s, s, colors[0])
			_oval(sun, s * 0.78, s * 0.78, Color("ffb04a") if colors[1] == colors[0] else colors[1])
			_oval(sun, s * 0.5, s * 0.5, Color("fff3c4"))
		&"pillar":
			var w := 16.0 * up
			for i in 26:
				var h := fmod(i * 9 + t * 150.0, 190.0)
				_oval(Vector2(at.x + sin(i * 2.1 + t * 8.0) * w * 0.5, at.y - h), w * (0.75 + _random(i) * 0.4), 8, colors[i % 4])
			_oval(at, w * 1.9, w * 0.8, colors[0])
			_canvas.draw_rect(Rect2(at.x - w * 0.25, 0, w * 0.5, at.y), white)
		&"wave":
			for k in 4:
				var row := 9.5 - maxf(0.0, (t - k * 0.09) / 0.95) * 10.5
				if row < -1.0:
					continue
				for i in 45:
					var p := _floor(i / 44.0 * 7.0 - 0.5, row) / 4.0
					var h := (26.0 - k * 3) * (0.75 + 0.35 * sin(i * 0.5 + t * 7.0 + k))
					_canvas.draw_rect(Rect2(floorf(p.x), p.y - h, 3, h), colors[k])
					_canvas.draw_rect(Rect2(floorf(p.x), p.y - h, 3, 2), white)
		&"spikes", &"ice":
			for i in 22:
				var s := minf(1.0, maxf(0.0, t - 0.25 - _random(i) * 0.5) * 7.0)
				if s <= 0.0:
					continue
				var p := _floor(_random(i + 9) * 6.0, _random(i + 40) * 4.4) / 4.0
				var h := (16.0 + _random(i + 70) * 24.0) * s
				var w := 4.0 + _random(i + 5) * 4.0
				_triangle(p + Vector2(-w - 1, 1), p + Vector2(0, -h - 2), p + Vector2(w + 1, 1), UiKit.OUTLINE)
				_triangle(p + Vector2(-w, 0), p + Vector2(0, -h), p + Vector2(w, 0), colors[i % 4])
				_triangle(p + Vector2(-w, 0), p + Vector2(0, -h), p + Vector2(-w * 0.3, 0),
						Color("e9fbff") if _recipe.fx == &"ice" else Color(1, 1, 1, 0.4))
		&"ring":
			for k in 5:
				var s := (t - k * 0.16) * 95.0
				if s <= 0.0:
					continue
				_ring_line(at, s, colors[k % 4], 5.0)
				for i in 16:
					var a := i / 16.0 * TAU + k
					_canvas.draw_rect(Rect2(at.x + cos(a) * s, at.y + sin(a) * s / 2.0 - 10.0 * absf(sin(t * 5.0 + i)), 4, 4),
							colors[(i + k) % 4])
		&"storm":
			for i in 16:
				_oval(Vector2(_random(i) * 230.0 + 60.0, 14.0 + _random(i + 3) * 18.0), 26, 10,
						Color("151b2c") if i % 2 == 1 else Color("232c44"))
			var flicker := int(t * 11.0)
			for k in 4:
				var foe: Vector2 = _targets[(flicker + k) % _targets.size()] if not _targets.is_empty() else _middle
				var goal := foe / 4.0
				var from := Vector2(goal.x + _random(flicker * 3 + k) * 50.0 - 25.0, 18.0)
				var bolt := PackedVector2Array([from])
				for i in range(1, 8):
					from.y += (goal.y - 18.0) / 7.0
					from.x += (goal.x - from.x) * i / 7.0 + (_random(flicker * 7 + k * 5 + i) * 14.0 - 7.0 if i < 7 else 0.0)
					bolt.append(from)
				_canvas.draw_polyline(bolt, colors[k], 3.0)
				_canvas.draw_polyline(bolt, white, 1.0)
		&"beam":
			var w := 2.0 + t * 4.0 if t < 0.8 else 17.0 + sin(t * 40.0) * 3.0
			w *= clampf(1.0 - (t - 1.3) / 0.8, 0.0, 1.0)
			var sky: bool = _elements[0] == CardData.Element.LIGHT
			var from := Vector2(at.x, -10) if sky else CASTER / 4.0
			var to := at - Vector2(0, 0 if sky else 10)
			if w > 0.5:
				_canvas.draw_line(from, to, colors[0], w * 2.0)
				_canvas.draw_line(from, to, Color("ffe9a0") if colors[1] == colors[0] else colors[1], w * 1.4)
				_canvas.draw_line(from, to, white, w * 0.7)
				_oval(to, w * 1.8, w, white)
		&"hole":
			var s := 36.0 * up * (1.0 + 0.06 * sin(t * 20.0))
			var center := at - Vector2(0, 30)
			for i in 90:
				var far := 1.0 - fmod(_random(i) + t * 0.9, 1.0)
				var a := i * 2.4 + t * 5.0 + far * 4.0
				var d := s * 0.7 + far * 90.0
				_canvas.draw_rect(Rect2(center + Vector2(cos(a) * d, sin(a) * d * 0.5), Vector2(3, 3)), colors[i % 4])
			_oval(center, s * 1.25, s * 0.72, colors[1])
			_oval(center, s * 1.12, s * 0.62, Color("e6d2ff") if colors[0] == colors[1] else colors[0])
			_oval(center, s, s * 0.54, Color("08040f"))
		&"four":
			var d := 95.0 * maxf(0.0, 1.0 - t / HIT_AT)
			var center := at - Vector2(0, 24)
			for k in 4:
				var a := k * PI / 2.0 + t * 4.0
				for j in range(4, -1, -1):
					var trail := a - j * 0.16
					_oval(center + Vector2(cos(trail) * d, sin(trail) * d * 0.5), 10.0 - j * 1.6, 10.0 - j * 1.6, colors[k])
				if t > HIT_AT:
					_ring_line(at - Vector2(0, 8), (t - HIT_AT) * 120.0 + k * 9.0, colors[k], 7.0)
			if t < 0.95:
				_oval(center, 12.0 * up, 12.0 * up, white)
