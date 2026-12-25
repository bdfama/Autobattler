extends Control
## WISPHALO (code name: world end; DUMMY, drawn in code around the HaloWisp sheets): HaloWisp
## flies in, casts, and his halo grows over the whole field. `land` runs once, when the halo
## covers it: the screen holds the damage and heal events until then. It frees itself.

const HIT := 1.9 ## Seconds until the halo covers the field.
const SECONDS := 3.0
const FLY_IN := 0.8
const CAST := 0.7
const HOVER := Vector2(0, -145) ## Where he casts, from the middle of the field.
const ENTRY := Vector2(700, -330)
const EXIT := Vector2(-700, -330)
const WALK_SHEET := "res://art/units/halowisp/walk.png"
const CAST_SHEET := "res://art/units/halowisp/cast.png"
const CELL := 92.0 ## One frame of a sheet; rows are UnitSprite.DIRECTIONS.
const SCALE := 3.0
const HEAD := Vector2(0, -66) ## His own halo, from the middle of a drawn frame.
const REACH := 560.0 ## Radius at the hit: the whole field.
const DUSK := Color("241233")
const GOLD := Color("ffd36b")
const PALE := Color("fff1c4")
const MEND := Color("7fd69c")

var time := 0.0
var speed := 1.0
var _center := Vector2.ZERO
var _blessed := false
var _healed: Array[Vector2] = []
var _land: Callable
var _walk: Texture2D ## Kept here: a texture only used in _draw would be freed.
var _cast: Texture2D


func _init(center: Vector2 = Vector2.ZERO, event: Dictionary = {}, land: Callable = Callable(),
		healed: Array[Vector2] = []) -> void:
	name = "WorldEndFx"
	_center = center
	_blessed = event.get("blessed", false)
	_healed = healed
	_land = land
	_walk = load(WALK_SHEET)
	_cast = load(CAST_SHEET)
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 40
	_add_banner(event)


static func log_line(event: Dictionary) -> String:
	return "[color=#ffd36b]WISPHALO: %s.[/color]" % words(event)


static func words(event: Dictionary) -> String:
	var percent: int = event.get("percent", 0)
	if event.get("blessed", false):
		return "Your side heals %d%%, every enemy loses %d%% of max HP" % [percent, percent]
	return "%s loses %d%% of max HP" % ["Every enemy" if event.get("spared", false) else "Everyone", percent]


func _process(delta: float) -> void:
	advance(delta * speed)


func advance(delta: float) -> void:
	time += delta
	if time >= HIT and _land.is_valid():
		var land := _land
		_land = Callable()
		land.call()
	var banner := get_node_or_null("Banner") as Control
	if banner != null:
		banner.modulate.a = clampf((SECONDS - time) / 0.5, 0.0, 1.0)
	if time >= SECONDS:
		queue_free()
	queue_redraw()


func _add_banner(event: Dictionary) -> void:
	var banner := _words(UiKit.title("WISPHALO"), "Banner", 66, GOLD, Vector2(0, 62), 80)
	banner.z_index = 30
	add_child(banner)
	banner.add_child(_words(UiKit.heading(words(event), 24, UiKit.INK), "Line", 24, UiKit.INK,
		Vector2(0, 80), 32))


func _words(label: Label, id: String, font_size: int, color: Color, at: Vector2, height: float) -> Label:
	label.name = id
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = at
	label.size = Vector2(1280, height)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	label.add_theme_constant_override("outline_size", 10)
	return label


func _draw() -> void:
	var dusk := 0.45 * clampf(time / 0.5, 0.0, 1.0) * clampf((SECONDS - time) / 0.7, 0.0, 1.0)
	draw_rect(Rect2(-position - Vector2(40, 40), size + Vector2(80, 80)), Color(DUSK, dusk))
	_draw_halo()
	_draw_wisp()
	if time >= HIT:
		_draw_mending()


## It leaves his head, settles on the floor and opens up, in the shape of the isometric cells.
func _draw_halo() -> void:
	var start := FLY_IN + CAST * 0.5
	if time < start:
		return
	var grow := clampf((time - start) / (HIT - start), 0.0, 1.0)
	var after := clampf((time - HIT) / (SECONDS - HIT), 0.0, 1.0)
	var alpha := 1.0 - after
	var at := (_center + HOVER + HEAD).lerp(_center, minf(grow * 1.6, 1.0))
	var radius := lerpf(30.0, REACH, grow * grow) + 260.0 * after
	draw_set_transform(at, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius, Color(GOLD, 0.2 * alpha))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, Color(GOLD, 0.35 * alpha), 46.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, Color(GOLD, alpha), 20.0)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, Color(PALE, alpha), 6.0)
	if _blessed:
		draw_arc(Vector2.ZERO, maxf(radius - 40.0, 1.0), 0.0, TAU, 128, Color(MEND, alpha), 12.0)
	draw_set_transform(Vector2.ZERO)


func _draw_wisp() -> void:
	var at := _center + HOVER
	var sheet := _walk
	var row := 0 # South: he looks at you.
	var frame := int(time * 10.0) % 8
	var leave := HIT + 0.3
	if time < FLY_IN:
		var near := 1.0 - time / FLY_IN
		at += ENTRY * near * near
		row = 7 # South-west.
	elif time < leave:
		if time < FLY_IN + CAST * 2.0:
			sheet = _cast
			frame = mini(int((time - FLY_IN) / (CAST * 2.0) * 8.0), 7)
	else:
		var gone := clampf((time - leave) / (SECONDS - leave), 0.0, 1.0)
		at += EXIT * gone * gone
		row = 7
	at.y += sin(time * 5.0) * 6.0
	var glow := clampf((time - FLY_IN) / CAST, 0.0, 1.0) * clampf((leave - time) / 0.3, 0.0, 1.0)
	for i in 3:
		draw_circle(at, 70.0 + i * 24.0, Color(GOLD, 0.14 * glow))
	var drawn := Vector2.ONE * CELL * SCALE
	draw_texture_rect_region(sheet, Rect2(at - drawn * 0.5, drawn),
		Rect2(frame * CELL, row * CELL, CELL, CELL))


## Wisp's Blessing: green crosses rise from everyone it heals.
func _draw_mending() -> void:
	var share := clampf((time - HIT) / (SECONDS - HIT), 0.0, 1.0)
	for spot in _healed:
		for i in 3:
			var at := spot + Vector2((i - 1) * 24.0, -share * 60.0 - (i % 2) * 18.0)
			var color := Color(MEND, 1.0 - share)
			draw_rect(Rect2(at - Vector2(8, 3), Vector2(16, 6)), color)
			draw_rect(Rect2(at - Vector2(3, 8), Vector2(6, 16)), color)
