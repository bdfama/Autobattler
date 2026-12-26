class_name EnergyMeter
extends Control
## Your energy as a row of crystals with "2/3" in front. Spent ones flash and drain one after
## another, new ones fill one by one, the ones a card or skill would use blink, and the row
## shakes red when it costs more than you have. Looks only, on its own clock (advance).

const SIZE := Vector2(190, 24)
const MAX_CRYSTALS := 10
const HEIGHT := 23.0
## The crystals stand from here, ICON wide.
const LEFT := 40.0
const ICON := 32.0
const WIDEST := 36.0
const BLUE := Color("2f9dff")
## Energy above what a hand brings.
const EXTRA := Color("35d6b0")
const SHORT := Color("ff5a4d")
const CHANGE_SECONDS := 0.32
const STAGGER := 0.12
const SHAKE_SECONDS := 0.45

var energy: int = 0
## What a new hand brings.
var full: int = 0
var _preview: int = 0
var _since: PackedFloat32Array = [] ## Per crystal: seconds since it changed, below 0 = waiting.
var _shake: float = 0.0
var _clock: float = 0.0
var _shown: bool = false
## Kept in members: a picture loaded while drawing turns white.
var _full: Texture2D = UiKit.icon_texture("mana", 32)
var _empty: Texture2D = UiKit.icon_texture("mana_empty", 32)


func _init() -> void:
	name = "Energy"
	position = PlateArt.ENERGY_AT
	size = SIZE
	tooltip_text = "Energy: cards and some skills cost it. A new hand fills it up."
	_since.resize(MAX_CRYSTALS)
	_since.fill(CHANGE_SECONDS)
	set_process(false)


## The first call shows it at once.
func set_energy(value: int, p_full: int) -> void:
	var before := energy
	energy = clampi(value, 0, MAX_CRYSTALS)
	full = clampi(p_full, 0, MAX_CRYSTALS)
	if _shown:
		for i in range(mini(before, energy), maxi(before, energy)):
			var turn := i - before if energy > before else before - 1 - i
			_since[i] = -turn * STAGGER
	_shown = true
	_sync()


func slots() -> int:
	return maxi(full, energy)


## `cost` of what is hovered or aimed, 0 = nothing. Too expensive shakes the row once.
func preview(cost: int) -> void:
	if cost == _preview:
		return
	_preview = cost
	if cost > energy:
		deny()
	_sync()


func deny() -> void:
	_shake = SHAKE_SECONDS
	_sync()


func denying() -> bool:
	return _shake > 0.0


## The crystals that blink: the ones the previewed cost would use.
func blinking() -> Array[int]:
	var list: Array[int] = []
	if _preview > 0 and _preview <= energy:
		list.assign(range(energy - _preview, energy))
	return list


## True while crystal `index` is still draining or filling.
func changing(index: int) -> bool:
	return _since[index] < CHANGE_SECONDS - 0.001 # 32-bit floats.


func advance(delta: float) -> void:
	_clock += delta
	_shake = maxf(_shake - delta, 0.0)
	for i in MAX_CRYSTALS:
		_since[i] = minf(_since[i] + delta, CHANGE_SECONDS)
	_sync()


func _process(delta: float) -> void:
	advance(delta)


func _sync() -> void:
	var moving := _shake > 0.0 or not blinking().is_empty()
	for i in MAX_CRYSTALS:
		moving = moving or changing(i)
	set_process(moving)
	queue_redraw()


func _draw() -> void:
	var shake := sin(_clock * 70.0) * 5.0 * (_shake / SHAKE_SECONDS)
	draw_set_transform(Vector2(shake, 0))
	var font := UiKit.heading_font()
	var text := "%d/%d" % [energy, full]
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var at := Vector2(18 - width / 2.0, 19)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, UiKit.OUTLINE)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, SHORT if denying() else UiKit.INK)
	var marked := blinking()
	for i in slots():
		_draw_crystal(i, marked.has(i))


## From crystal to crystal: few stand apart, ten overlap a little.
func _step() -> float:
	return minf(WIDEST, floorf((SIZE.x - LEFT - ICON) / maxi(slots() - 1, 1)))


func _draw_crystal(index: int, marked: bool) -> void:
	var center := Vector2(LEFT + index * _step() + ICON / 2.0, SIZE.y / 2.0)
	var lit := index < energy
	var part := clampf(_since[index] / CHANGE_SECONDS, 0.0, 1.0)
	var waiting := _since[index] < 0.0
	var fill := 1.0 if lit else 0.0
	if waiting:
		fill = 1.0 - fill
	elif part < 1.0:
		fill = part if lit else 1.0 - part
	var area := Rect2(center - Vector2.ONE * ICON / 2.0, Vector2.ONE * ICON)
	var tint := SHORT if denying() else (EXTRA if index >= full else Color.WHITE)
	if marked:
		var beat := 0.5 + 0.5 * sin(_clock * 9.0)
		tint = tint.lerp(Color(2.0, 2.0, 2.0), beat)
		draw_circle(center, ICON * 0.4, Color(1, 1, 1, 0.3 * beat))
	draw_texture_rect(_empty, area, false, SHORT if denying() else Color.WHITE)
	if fill > 0.02: # Filled from below.
		draw_texture_rect_region(_full, Rect2(area.position + Vector2(0, ICON * (1.0 - fill)), Vector2(ICON, ICON * fill)),
			Rect2(0, _full.get_height() * (1.0 - fill), _full.get_width(), _full.get_height() * fill), tint)
	if part < 1.0 and not waiting: # The flash and, when spent, the shards.
		draw_circle(center, HEIGHT * (0.3 + part * 0.5), Color(0.8, 0.95, 1.0, 0.85 * (1.0 - part)))
		if not lit:
			for way: Vector2 in [Vector2(-1, -0.6), Vector2(1, -0.4), Vector2(-0.6, 1), Vector2(0.8, 0.9)]:
				draw_rect(Rect2(center + way * (5.0 + part * 12.0), Vector2(3, 3)), Color(0.75, 0.9, 1.0, 1.0 - part))
