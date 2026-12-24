class_name ChargeBlocks
extends Control
## A charge bar cut into chunky blue blocks, one per turn (over units and on the YouBar).
## A block fills smoothly, pops when it gets full, and a shine runs over a full bar.
## Looks only, on its own clock (advance); it stops processing when nothing moves.

const HEIGHT := 10.0
const GAP := 2.0
const FILL := Color("2f9dff")
const FILL_LIGHT := Color("a6e4ff")
const FILL_DARK := Color("1762c4")
const CURSE_FILL := Color("b861f0")
const EMPTY := Color("16222e")
const EMPTY_LIGHT := Color("2b3d50")
const EDGE := Color("05080c")
const BLOCKS_PER_SECOND := 4.0
const FLASH_SECONDS := 0.35
const SHINE_SECONDS := 1.5
## Part of a shine round in which the streak crosses the bar.
const SHINE_SWEEP := 0.6

var count: int = 0
## What the bar goes to and what it shows now, both 0..1.
var charge: float = 0.0
var shown: float = 0.0
var fill: Color = FILL
var _flash: PackedFloat32Array = []
var _clock: float = 0.0
var _shine_at: int = -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(48, HEIGHT)
	set_process(false)


func _ready() -> void:
	set_process(moving())


## A new bar and a falling charge show at once; a rising one fills up.
func set_charge(p_count: int, p_charge: float, p_fill: Color = FILL) -> void:
	var value := clampf(p_charge, 0.0, 1.0)
	var fresh := p_count != count
	if not fresh and is_equal_approx(value, charge) and p_fill == fill:
		return
	count = p_count
	fill = p_fill
	charge = value
	if fresh:
		_flash.resize(count)
		_flash.fill(0.0)
		shown = value
	elif value < shown:
		shown = value
		_flash.fill(0.0)
	set_process(moving())
	queue_redraw()


## How full block `index` shows, 0..1.
func block_fill(index: int) -> float:
	return clampf(shown * count - index, 0.0, 1.0)


func is_full() -> bool:
	return count > 0 and shown >= 0.999


func flashing(index: int) -> bool:
	return index < _flash.size() and _flash[index] > 0.0


func moving() -> bool:
	if shown != charge or is_full():
		return true
	for value in _flash:
		if value > 0.0:
			return true
	return false


func advance(delta: float) -> void:
	var dirty := false
	for i in _flash.size():
		if _flash[i] > 0.0:
			_flash[i] = maxf(_flash[i] - delta / FLASH_SECONDS, 0.0)
			dirty = true
	if shown < charge:
		var before := shown
		shown = minf(shown + delta * BLOCKS_PER_SECOND / maxi(count, 1), charge)
		for i in count:
			if before * count < i + 0.999 and shown * count >= i + 0.999:
				_flash[i] = 1.0
		dirty = true
	if is_full():
		_clock += delta
		var at := _shine_x()
		if at != _shine_at: # Only when the streak moved a pixel.
			_shine_at = at
			dirty = true
	if dirty:
		queue_redraw()
	set_process(moving())


func _process(delta: float) -> void:
	advance(delta)


## Left edge of the shine in pixels, -1 between two rounds.
func _shine_x() -> int:
	var part := fmod(_clock, SHINE_SECONDS) / SHINE_SECONDS / SHINE_SWEEP
	return int(part * (size.x + HEIGHT)) - int(HEIGHT) if part < 1.0 else -100


func _draw() -> void:
	if count <= 0:
		return
	var width := (size.x - GAP * (count - 1)) / count
	for i in count:
		var left := roundf(i * (width + GAP))
		var box := Rect2(left, 0, roundf(i * (width + GAP) + width) - left, size.y)
		var pop := _flash[i] if i < _flash.size() else 0.0
		if pop > 0.0:
			box = box.grow(roundf(2.0 * pop))
		draw_rect(box, EDGE)
		var inner := box.grow(-1.0)
		draw_rect(inner, EMPTY)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, 2)), EMPTY_LIGHT)
		var part := block_fill(i)
		if part > 0.0:
			var full := Rect2(inner.position, Vector2(maxf(roundf(inner.size.x * part), 1.0), inner.size.y))
			draw_rect(full, fill if part >= 0.999 else fill.darkened(0.2))
			draw_rect(Rect2(full.position, Vector2(full.size.x, 2)), FILL_LIGHT if fill == FILL else fill.lightened(0.5))
			draw_rect(Rect2(full.position.x, full.end.y - 2, full.size.x, 2), FILL_DARK if fill == FILL else fill.darkened(0.35))
		if pop > 0.0:
			draw_rect(inner, Color(1, 1, 1, pop * 0.85))
	if is_full():
		_draw_shine()


## A slanted streak, stepped per two pixel rows.
func _draw_shine() -> void:
	var at := _shine_x()
	for row in range(1, int(size.y) - 1, 2):
		var from := clampf(at + (size.y - row) * 0.6, 1.0, size.x - 1.0)
		var to := clampf(at + (size.y - row) * 0.6 + 5.0, 1.0, size.x - 1.0)
		if to > from:
			draw_rect(Rect2(from, row, to - from, 2), Color(1, 1, 1, 0.75))
