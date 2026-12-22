class_name PixelFlames
extends Control
## Pixel flames drawn in code: heat rises from the bottom row, drifts and cools.

const PIXEL := 4.0
const STEP_SECONDS := 0.055
## Hottest last.
const PALETTE: Array[Color] = [Color("7a1f14c0"), Color("b4361ae0"), Color("e2621f"), Color("f79a2a"),
	Color("ffd23f"), Color("fff3c4")]

var _columns: int
var _rows: int
var _heat := PackedFloat32Array()
var _wait: float = 0.0


func _init(area: Vector2 = Vector2(120, 72)) -> void:
	size = area
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_columns = int(area.x / PIXEL)
	_rows = int(area.y / PIXEL)
	_heat.resize(_columns * _rows)
	for i in _rows:
		_step()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not is_visible_in_tree():
		return
	_wait = STEP_SECONDS
	_step()
	queue_redraw()


func _step() -> void:
	for y in _rows - 1:
		for x in _columns:
			var from := clampi(x + randi_range(-1, 1), 0, _columns - 1)
			_heat[y * _columns + x] = maxf(_heat[(y + 1) * _columns + from] - randf() * 1.5 / _rows, 0.0)
	for x in _columns:
		# Lower towards the sides, so the fire has tongues and no box shape.
		var side := sin(PI * (x + 0.5) / _columns)
		_heat[(_rows - 1) * _columns + x] = side * randf_range(0.55, 1.25)


func _draw() -> void:
	for y in _rows:
		for x in _columns:
			var heat := _heat[y * _columns + x]
			if heat < 0.16:
				continue
			var index := clampi(int((heat - 0.16) * PALETTE.size()), 0, PALETTE.size() - 1)
			draw_rect(Rect2(x * PIXEL, y * PIXEL, PIXEL, PIXEL), PALETTE[index])
