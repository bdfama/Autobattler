class_name ScreenBackdrop
extends Control
## The still teal sky behind the menu-like screens: a stepped gradient, faint pixel cloud
## bands low on the screen and a few motes. Same colors as BattleBackdrop.

const SCREEN := Vector2(1280, 720)
const HORIZON := Color("1c3b40")
const STEPS := 24
## Cloud position and width.
const CLOUDS: Array[Vector3] = [Vector3(-40, 560, 300), Vector3(220, 648, 220), Vector3(520, 690, 340),
	Vector3(930, 620, 260), Vector3(1110, 540, 220), Vector3(1000, 700, 200), Vector3(40, 676, 180)]
const MOTES := 36


## Adds the sky behind everything else in `parent`.
static func add_to(parent: Control) -> void:
	var sky := ScreenBackdrop.new()
	parent.add_child(sky)
	parent.move_child(sky, 0)


func _ready() -> void:
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var height := SCREEN.y / STEPS
	for i in STEPS:
		draw_rect(Rect2(0, i * height, SCREEN.x, height), BattleBackdrop.TOP.lerp(HORIZON, float(i) / (STEPS - 1)))
	var cloud := Color(HORIZON.lightened(0.35), 0.14)
	for c in CLOUDS:
		draw_rect(Rect2(c.x, c.y, c.z, 10), cloud)
		draw_rect(Rect2(c.x + snappedf(c.z * 0.15, 2.0), c.y - 8, snappedf(c.z * 0.5, 2.0), 8), cloud)
		draw_rect(Rect2(c.x + snappedf(c.z * 0.3, 2.0), c.y + 10, snappedf(c.z * 0.55, 2.0), 8), cloud)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in MOTES:
		var at := Vector2(rng.randf() * SCREEN.x, rng.randf() * SCREEN.y).snapped(Vector2(2, 2))
		var color := Color("5fc4b0") if i % 3 > 0 else UiKit.TRIM_LIGHT
		color.a = rng.randf_range(0.2, 0.55)
		draw_rect(Rect2(at, Vector2(2, 2)), color)
