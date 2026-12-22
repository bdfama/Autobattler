class_name ScreenBackdrop
extends Control
## The still sky behind the menu-like screens: the painted clouds of the current world,
## darkened so text stays readable, and a few motes.

const SCREEN := Vector2(1280, 720)
const SHADE := Color(0.03, 0.07, 0.08, 0.64)
const MOTES := 36

var _sky: Texture2D ## Kept here: a texture only used in _draw would be freed.


## Adds the sky behind everything else in `parent`.
static func add_to(parent: Control) -> void:
	var sky := ScreenBackdrop.new()
	parent.add_child(sky)
	parent.move_child(sky, 0)


## The painted sky of the world you are in; the first world outside a run.
static func sky_texture() -> Texture2D:
	return load(RouteMinimap.ART + "sky_%s.png" % RouteMinimap.world_of(RunState.act if RunState.active else 1))


func _ready() -> void:
	_sky = sky_texture()
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	draw_texture_rect(_sky, Rect2(Vector2.ZERO, SCREEN), false)
	draw_rect(Rect2(Vector2.ZERO, SCREEN), SHADE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in MOTES:
		var at := Vector2(rng.randf() * SCREEN.x, rng.randf() * SCREEN.y).snapped(Vector2(2, 2))
		var color := Color("5fc4b0") if i % 3 > 0 else UiKit.TRIM_LIGHT
		color.a = rng.randf_range(0.2, 0.55)
		draw_rect(Rect2(at, Vector2(2, 2)), color)
