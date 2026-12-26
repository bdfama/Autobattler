class_name BlockShields
extends Control
## Everything Block looks like. While Block is an amount (`block_is_hits` false): a shield icon
## with the number, and a strip on the HP bar. While it is the number of skills stopped: one
## small pixel shield each (above MAX_SHOWN one shield "x7"). A used shield flashes and falls,
## a new one pops in. Looks only, on its own clock (advance).

## Block is the number of skills stopped; false is the old drawing of an amount.
const BLOCK_IS_HITS := true
const MAX_SHOWN := 5
const BREAK_SECONDS := 0.5
const POP_SECONDS := 0.25
const STRIP := Color("e8f1ff")
const EDGE := Color("06101a")
const SHADES := {"H": Color("eaf6ff"), "L": Color("7fb6ee"), "S": Color("3f6fae")}
## One shield in art pixels.
const SHAPE: Array[String] = [
	"OOOOOOO",
	"OHHLLSO",
	"OHLLLSO",
	"OHLLSSO",
	"OLLLSSO",
	".OLSSO.",
	"..OSO..",
	"...O...",
]

## What is drawn; tests set it, the game keeps BLOCK_IS_HITS.
static var block_is_hits: bool = BLOCK_IS_HITS

var count: int = 0
## Above this many, one shield and "x7".
var limit: int = MAX_SHOWN
## Screen pixels per art pixel.
var pixel: int = 2
var _breaking: Array[Vector2] = [] ## (place in the row, seconds gone)
var _popping: Dictionary = {} ## place in the row -> seconds gone


func _init(p_pixel: int = 2) -> void:
	name = "Shields"
	pixel = p_pixel
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


## Shields drawn for `block`.
static func shields_for(block: int) -> int:
	return block if block <= MAX_SHOWN else 1


## The icon beside the number while Block is an amount.
static func amount_icon(side: int) -> Texture2D:
	return UiKit.icon_texture("block", side)


## Width of the strip over an HP bar of `bar` wide; none while Block counts attacks.
static func strip_width(block: int, max_hp: int, bar: float) -> float:
	return 0.0 if block_is_hits else bar * clampf(float(block) / maxf(max_hp, 1), 0.0, 1.0)


## Your Block as shown: an amount is in HP like your HP, a count of attacks is not.
static func yours(block: int) -> int:
	return block if block_is_hits else PlayerHp.to_hp(block)


static func tip(block: int) -> String:
	if not block_is_hits:
		return "Block %d" % block
	return "Block: stops the next %s" % ("skill" if block == 1 else "%d skills" % block)


func _shown(block: int) -> int:
	return block if block <= limit else 1


func set_count(block: int) -> void:
	block = maxi(block, 0)
	if block == count:
		return
	var before := _shown(count)
	var after := _shown(block)
	if block < count: # One "x7" that becomes five breaks too.
		for i in range(mini(after, before - 1), before):
			_breaking.append(Vector2(i, 0.0))
	for i in range(after):
		if block > count and (i >= before or count > limit or block > limit):
			_popping[i] = 0.0
	count = block
	tooltip_text = tip(count) if count > 0 else ""
	custom_minimum_size = row_size()
	size = custom_minimum_size
	_sync()


func row_size() -> Vector2:
	var one := _shield_size()
	var shown := _shown(count)
	if count > limit:
		return Vector2(one.x + _font_size() * 1.4, one.y)
	return Vector2(maxf(shown * one.x + maxi(shown - 1, 0) * _gap(), 0.0), one.y)


## Shields that are falling apart right now.
func breaking() -> int:
	return _breaking.size()


func advance(delta: float) -> void:
	for i in range(_breaking.size() - 1, -1, -1):
		_breaking[i].y += delta
		if _breaking[i].y >= BREAK_SECONDS:
			_breaking.remove_at(i)
	for place: int in _popping.keys():
		_popping[place] += delta
		if _popping[place] >= POP_SECONDS:
			_popping.erase(place)
	_sync()


func _process(delta: float) -> void:
	advance(delta)


func _sync() -> void:
	visible = count > 0 or not _breaking.is_empty()
	set_process(not _breaking.is_empty() or not _popping.is_empty())
	queue_redraw()


func _shield_size() -> Vector2:
	return Vector2(SHAPE[0].length(), SHAPE.size()) * pixel


## The shields lean on each other a little.
func _gap() -> float:
	return -float(pixel)


func _font_size() -> int:
	return pixel * 8


func _draw() -> void:
	var one := _shield_size()
	for i in _shown(count):
		var grown: float = _popping.get(i, POP_SECONDS) / POP_SECONDS
		var factor := 1.0 + 0.6 * sin(grown * PI) if grown < 1.0 else 1.0
		_draw_shield(Vector2(i * (one.x + _gap()), 0) + one / 2.0, factor, Color.WHITE)
	if count > limit:
		var font := UiKit.heading_font()
		var at := Vector2(one.x + pixel, one.y / 2.0 + _font_size() * 0.36)
		draw_string_outline(font, at, "x%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(), 5, EDGE)
		draw_string(font, at, "x%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(), STRIP)
	for broken in _breaking:
		var part := broken.y / BREAK_SECONDS
		var center := Vector2(broken.x * (one.x + _gap()), 0) + one / 2.0
		var flash := Color(3, 3, 3) if part < 0.25 else Color(1, 1, 1, 1.0 - part)
		var fall := Vector2(0, maxf(part - 0.25, 0.0) * one.y * 1.6)
		var apart := maxf(part - 0.25, 0.0) * one.x
		_draw_shield(center + fall - Vector2(apart, 0), 1.0, flash, 0, 4)
		_draw_shield(center + fall + Vector2(apart, apart * 0.5), 1.0, flash, 4, 7)


## Columns `from` to `to` of one shield, centered on `center`.
func _draw_shield(center: Vector2, factor: float, tint: Color, from: int = 0, to: int = 7) -> void:
	var side := pixel * factor
	var origin := center - Vector2(SHAPE[0].length(), SHAPE.size()) * side / 2.0
	for y in SHAPE.size():
		for x in range(from, to):
			var key := SHAPE[y][x]
			if key != ".":
				var color: Color = EDGE if key == "O" else SHADES[key]
				draw_rect(Rect2(origin + Vector2(x, y) * side, Vector2(side, side)), color * tint)
