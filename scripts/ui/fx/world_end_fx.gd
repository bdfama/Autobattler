extends Control
## World End hits (DUMMY, drawn in code): the sky turns dark red for a moment and a shockwave runs
## over the whole field. A function of its own clock; it frees itself.

const SECONDS := 1.1
const SKY := Color("5a0610")
const WAVE := Color("ff5a4a")
const SKY_ALPHA := 0.45 ## Gentle: it fades in, no white flash.
const REACH := 760.0 ## Far enough to leave the screen from the middle of the field.

var time := 0.0
var _center := Vector2.ZERO


func _init(center: Vector2 = Vector2.ZERO) -> void:
	name = "WorldEndFx"
	_center = center
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40


func _process(delta: float) -> void:
	time += delta
	if time >= SECONDS:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var share := clampf(time / SECONDS, 0.0, 1.0)
	var alpha := SKY_ALPHA * minf(share / 0.12, 1.0) * (1.0 - share)
	draw_rect(Rect2(-position - Vector2(40, 40), size + Vector2(80, 80)), Color(SKY, alpha))
	# Flat on the floor, in the shape of the isometric cells.
	draw_set_transform(_center, 0.0, Vector2(1.0, 0.5))
	var radius := REACH * (1.0 - pow(1.0 - share, 2.0))
	for i in 3:
		draw_arc(Vector2.ZERO, maxf(radius - i * 34.0, 1.0), 0.0, TAU, 96,
			Color(WAVE, (1.0 - share) * (1.0 - i * 0.3)), 18.0 - i * 5.0)
