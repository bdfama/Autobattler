class_name ChainView
extends Control
## The chain counter of a fight: "x5" near the top of the field, from two links on. It pops
## at every link, grows and gets warmer with the count, and a thin bar shows the time left.
## Time comes from sim ticks, so it stands still with the fight.

const SHOWN_FROM := 2
const FONT_MIN := 40
const FONT_MAX := 74
## Count at which the number has its full size.
const FULL_SIZE_AT := 30
const BAR_SIZE := Vector2(96, 6)
const FADE_SECONDS := 0.35
## [count, color]; in between the colors blend.
const HEAT := [[2, Color("f5eedd")], [6, Color("ffd23f")], [14, Color("ff9a3c")], [28, Color("ff5340")]]

var counter: ChainCounter

var _number := Label.new()
var _left: float = 0.0
var _tween: Tween


## `is_player_unit`: func(unit_id: String) -> bool.
func setup(is_player_unit: Callable) -> ChainView:
	counter = ChainCounter.new(is_player_unit)
	return self


func _init() -> void:
	size = Vector2(180, 92)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_number.size = Vector2(size.x, 78)
	_number.pivot_offset = _number.size / 2.0
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number.add_theme_font_override("font", UiKit.title_font())
	_number.add_theme_color_override("font_outline_color", UiKit.OUTLINE)
	_number.add_theme_constant_override("outline_size", 10)
	add_child(_number)


func feed(event: Dictionary) -> void:
	if not counter.feed(event):
		return
	if counter.count < SHOWN_FROM:
		_fade() # The window of the chain before this one had passed.
		return
	_show_link(counter.count)
	Sfx.play_chain(counter.count)


func advance(tick: int) -> void:
	if counter.advance(tick):
		_fade()
	elif counter.count >= SHOWN_FROM:
		_left = counter.time_left(tick)
		queue_redraw()


## Longest chain of the fight.
func best() -> int:
	return counter.best


static func heat_color(count: int) -> Color:
	for i in range(1, HEAT.size()):
		if count <= HEAT[i][0]:
			var share := inverse_lerp(HEAT[i - 1][0], HEAT[i][0], count)
			return (HEAT[i - 1][1] as Color).lerp(HEAT[i][1], clampf(share, 0.0, 1.0))
	return HEAT.back()[1]


static func font_size_for(count: int) -> int:
	return roundi(remap(clampi(count, SHOWN_FROM, FULL_SIZE_AT), SHOWN_FROM, FULL_SIZE_AT, FONT_MIN, FONT_MAX))


func _show_link(count: int) -> void:
	if _tween != null:
		_tween.kill()
	visible = true
	modulate.a = 1.0
	_left = 1.0
	_number.text = "x%d" % count
	_number.add_theme_font_size_override("font_size", font_size_for(count))
	_number.add_theme_color_override("font_color", heat_color(count))
	_number.scale = Vector2.ONE * 1.45
	_tween = create_tween()
	_tween.tween_property(_number, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func _fade() -> void:
	if not visible:
		return
	if _tween != null:
		_tween.kill()
	_left = 0.0
	queue_redraw()
	_number.scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(hide)


func _draw() -> void:
	# Right under the digits, which grow with the count.
	var under := _number.size.y / 2.0 + font_size_for(counter.count if counter != null else 0) * 0.42
	var bar := Rect2(Vector2((size.x - BAR_SIZE.x) / 2.0, under), BAR_SIZE)
	draw_rect(bar.grow(2.0), UiKit.OUTLINE)
	draw_rect(Rect2(bar.position, Vector2(BAR_SIZE.x * _left, BAR_SIZE.y)), heat_color(counter.count if counter != null else 0))
