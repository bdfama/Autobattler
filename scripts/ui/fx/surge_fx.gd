extends Control
## An element surge (DUMMY, drawn in code): the name in the element's color and one small drawing on
## every target. Looks only, nothing waits for it; it frees itself.

const SECONDS := 1.3
const FADE := 0.4

var time := 0.0
var speed := 1.0
var element: int = CardData.Element.FIRE
var spots: Array[Vector2] = [] ## Middle of each target.
var _color := Color.WHITE


## `row` puts the banner of a second surge at the same moment under the first.
func _init(event: Dictionary = {}, targets: Array[Vector2] = [], row: int = 0) -> void:
	name = "SurgeFx"
	element = event.get("element", CardData.Element.FIRE)
	spots = targets
	_color = UiKit.element_color(element).lightened(0.25)
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 45
	var banner := UiKit.title(event.get("name", ""))
	banner.name = "Banner"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.position = Vector2(0, 118 + row * 74)
	banner.size = Vector2(1280, 80)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 66)
	banner.add_theme_color_override("font_color", _color)
	banner.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	banner.add_theme_constant_override("outline_size", 16)
	add_child(banner)


func _process(delta: float) -> void:
	advance(delta * speed)


func advance(delta: float) -> void:
	time += delta
	modulate.a = clampf((SECONDS - time) / FADE, 0.0, 1.0)
	if time >= SECONDS:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var grow := clampf(time / 0.35, 0.0, 1.0)
	for spot in spots:
		match element:
			CardData.Element.FIRE:
				_flames(spot, grow)
			CardData.Element.EARTH:
				_thorns(spot, grow)
			CardData.Element.WATER:
				_ice(spot, grow)
			CardData.Element.LIGHT:
				_sun(spot, grow)
			CardData.Element.DARK:
				_souls(spot, grow)
			CardData.Element.LIGHTNING:
				_bolt(spot, grow)


func _flames(at: Vector2, grow: float) -> void:
	for i in 5:
		var foot := at + Vector2((i - 2) * 17.0, 34.0)
		var tall := (52.0 + 30.0 * (2 - absi(i - 2)) + 10.0 * sin(time * 18.0 + i * 2.0)) * grow
		for layer: Array in [[1.0, _color], [0.55, Color("ffd36b")]]:
			var wide: float = 13.0 * layer[0]
			draw_colored_polygon(PackedVector2Array([foot + Vector2(-wide, 0), foot + Vector2(wide, 0),
				foot + Vector2(sin(time * 11.0 + i) * 7.0, -tall * layer[0] - 1.0)]), layer[1])


func _thorns(at: Vector2, grow: float) -> void:
	for i in 6:
		var foot := at + Vector2((i - 2.5) * 16.0, 36.0 + (i % 2) * 6.0)
		var tip := foot + Vector2((i - 2.5) * 9.0, -(46.0 + (i % 3) * 16.0) * grow - 1.0)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-8, 0), foot + Vector2(8, 0), tip]), _color)
		draw_line(foot, tip, Color("9ccf6a"), 2.0)


func _ice(at: Vector2, grow: float) -> void:
	var reach := 44.0 * grow + 1.0
	for i in 6:
		var way := Vector2.from_angle(TAU * i / 6.0)
		draw_line(at, at + way * reach, _color, 5.0)
		for side: float in [-0.7, 0.7]:
			var from := at + way * reach * 0.6
			draw_line(from, from + way.rotated(side) * reach * 0.35, Color("e8f8ff"), 3.0)
	draw_circle(at, reach, Color(_color, 0.25))


func _sun(at: Vector2, grow: float) -> void:
	draw_circle(at, 30.0 * grow, Color(_color, 0.35))
	for i in 10:
		var way := Vector2.from_angle(TAU * i / 10.0 + time)
		draw_line(at + way * 34.0 * grow, at + way * (52.0 + (i % 2) * 14.0) * grow, _color, 4.0)


func _souls(at: Vector2, grow: float) -> void:
	for i in 6:
		var turn := TAU * i / 6.0 + time * 5.0
		var spot := at + Vector2(cos(turn), sin(turn) * 0.5) * 40.0 + Vector2(0, 26.0 - 54.0 * grow)
		draw_circle(spot, 9.0, _color)
		draw_line(spot, spot + Vector2(0, 16.0), Color(_color, 0.6), 4.0)
	draw_arc(at, 46.0 * (1.2 - grow * 0.4), 0.0, TAU, 32, Color(_color, 0.8), 3.0)


func _bolt(at: Vector2, grow: float) -> void:
	var top := at + Vector2(0, -190.0)
	var points := PackedVector2Array([top])
	for i in range(1, 6):
		points.append(top.lerp(at, i / 6.0) + Vector2(18.0 if i % 2 == 0 else -18.0, 0))
	points.append(at)
	draw_polyline(points, _color, 9.0 * grow + 1.0)
	draw_polyline(points, Color.WHITE, 3.0)
	draw_circle(at, 26.0 * grow, Color(_color, 0.4))
